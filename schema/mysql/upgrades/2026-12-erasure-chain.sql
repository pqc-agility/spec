-- Upgrade 2026-12 (fifth): the erasure event hash chain (ERASURE_EVENT:v1). Adds prev_row_hash
-- and row_hash to data_subject_erasure_events, and data_subject_erasure_chain_head. For a database
-- created before these existed; a new database gets them from 04_erasure.sql and
-- 09_roles_and_grants.sql. Run as the schema owner, in any order with the other upgrades. Safe to repeat.
-- The erasure part from 0.1.0-beta.14 on appends to the chain; run this before updating. Events
-- written before it stay outside the chain: verification counts them and does not check them.
USE `security_keys`;

SET @pqca_upgrade = IF(
  (SELECT COUNT(*) FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'security_keys' AND TABLE_NAME = 'data_subject_erasure_events'
      AND COLUMN_NAME = 'row_hash') = 0,
  'ALTER TABLE `data_subject_erasure_events` ADD COLUMN `prev_row_hash` char(64) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT ''ERASURE_EVENT:v1 chain: row_hash of the previous event (64 zeros for the first); NULL only for events written before 0.1.0-beta.14'' AFTER `event_datetime_epoch`, ADD COLUMN `row_hash` char(64) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT ''SHA-256(prev_row_hash || ERASURE_EVENT:v1 canonical encoding of the event)'' AFTER `prev_row_hash`, ADD UNIQUE KEY `uk_dsee_prev` (`prev_row_hash`), ADD CONSTRAINT `chk_dsee_chain` CHECK ((`prev_row_hash` IS NULL) = (`row_hash` IS NULL)), COMMENT ''Append-only (grants), hash-chained (ERASURE_EVENT:v1); replayed in event-time order after any restore of security_subject_keys''',
  'DO 0');
PREPARE pqca_upgrade_stmt FROM @pqca_upgrade;
EXECUTE pqca_upgrade_stmt;
DEALLOCATE PREPARE pqca_upgrade_stmt;
SET @pqca_upgrade = NULL;

-- -----------------------------------------------------------------------------
-- Erasure event chain head (ERASURE_EVENT:v1). Each event's row_hash = SHA-256(prev_row_hash ||
-- canonical event); UNIQUE (prev_row_hash) keeps the chain linear, and the library appends under
-- a lock on this row. Changing or deleting an event, or inserting one outside the library, breaks
-- the chain. Events written before 0.1.0-beta.14 have no hashes and stay outside the chain.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS `data_subject_erasure_chain_head` (
  `data_subject_erasure_chain_head_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Surrogate key; the library finds the row by chain_name',
  `chain_name`             varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'data_subject_erasure_events',
  `last_erasure_event_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `last_row_hash`          char(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `updated_datetime`       datetime(6) NOT NULL,
  `unchained_event_count`  bigint NOT NULL DEFAULT 0 COMMENT 'Events without hashes (written before the chain began) when the library created this row; verification requires the same count',
  `unchained_until_epoch`  bigint NOT NULL DEFAULT 0 COMMENT 'Newest event_datetime_epoch among those events (0: none); verification refuses an unchained event dated later',
  PRIMARY KEY (`data_subject_erasure_chain_head_id`),
  UNIQUE KEY `uk_dsech_name` (`chain_name`),
  CONSTRAINT `chk_dsech_id` CHECK (REGEXP_LIKE(`data_subject_erasure_chain_head_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='One row, created by the library at the first erasure event (no row: the chain is empty); locked with SELECT ... FOR UPDATE while appending';

-- A chain head created before these two columns existed (development databases only).
SET @pqca_upgrade = IF(
  (SELECT COUNT(*) FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'security_keys' AND TABLE_NAME = 'data_subject_erasure_chain_head'
      AND COLUMN_NAME = 'unchained_event_count') = 0,
  'ALTER TABLE `data_subject_erasure_chain_head` ADD COLUMN `unchained_event_count` bigint NOT NULL DEFAULT 0 COMMENT ''Events without hashes (written before the chain began) when the library created this row; verification requires the same count'' AFTER `updated_datetime`, ADD COLUMN `unchained_until_epoch` bigint NOT NULL DEFAULT 0 COMMENT ''Newest event_datetime_epoch among those events (0: none); verification refuses an unchained event dated later'' AFTER `unchained_event_count`',
  'DO 0');
PREPARE pqca_upgrade_stmt FROM @pqca_upgrade;
EXECUTE pqca_upgrade_stmt;
DEALLOCATE PREPARE pqca_upgrade_stmt;
SET @pqca_upgrade = NULL;

-- UPDATE only on the columns the library changes. A database that ran an earlier draft of this
-- upgrade holds UPDATE on the whole table: granting it and revoking it again works whether or not
-- it is held (REVOKE of a privilege not held fails on MySQL), then the columns are granted.
GRANT SELECT, INSERT, UPDATE ON `security_keys`.`data_subject_erasure_chain_head` TO 'pqca_erasure_operator';
REVOKE UPDATE ON `security_keys`.`data_subject_erasure_chain_head` FROM 'pqca_erasure_operator';
GRANT UPDATE (`last_erasure_event_id`, `last_row_hash`, `updated_datetime`) ON `security_keys`.`data_subject_erasure_chain_head` TO 'pqca_erasure_operator';
