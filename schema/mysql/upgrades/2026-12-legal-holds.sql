-- Upgrade 2026-12 (seventh): legal hold records. Adds data_subject_legal_holds (one row per hold,
-- with its own identifier) and legal_hold_id to data_subject_erasure_events (the hold an event
-- of hold_placed or hold_released names). For a database created before; a new database gets
-- them from 04_erasure.sql and 09_roles_and_grants.sql. Run as the schema owner. Safe to repeat.
-- The erasure part from 0.1.0-beta.14 on records every hold here; run this before updating.
-- Holds placed before have no record: releasing all holds of the subject releases them.
USE `security_keys`;

SET @pqca_upgrade = IF(
  (SELECT COUNT(*) FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'security_keys' AND TABLE_NAME = 'data_subject_erasure_events'
      AND COLUMN_NAME = 'legal_hold_id') = 0,
  'ALTER TABLE `data_subject_erasure_events` ADD COLUMN `legal_hold_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT ''For hold_placed and hold_released: the hold (data_subject_legal_holds); NULL for a release of keys held with no hold record'' AFTER `key_label`',
  'DO 0');
PREPARE pqca_upgrade_stmt FROM @pqca_upgrade;
EXECUTE pqca_upgrade_stmt;
DEALLOCATE PREPARE pqca_upgrade_stmt;
SET @pqca_upgrade = NULL;

-- Verification looks up each hold's hold_placed and hold_released events by legal_hold_id.
SET @pqca_upgrade = IF(
  (SELECT COUNT(*) FROM information_schema.STATISTICS
    WHERE TABLE_SCHEMA = 'security_keys' AND TABLE_NAME = 'data_subject_erasure_events'
      AND INDEX_NAME = 'idx_dsee_legal_hold') = 0,
  'ALTER TABLE `data_subject_erasure_events` ADD KEY `idx_dsee_legal_hold` (`legal_hold_id`, `outcome`)',
  'DO 0');
PREPARE pqca_upgrade_stmt FROM @pqca_upgrade;
EXECUTE pqca_upgrade_stmt;
DEALLOCATE PREPARE pqca_upgrade_stmt;
SET @pqca_upgrade = NULL;

-- -----------------------------------------------------------------------------
-- Legal holds (from 0.1.0-beta.14): one row per hold placed through the erasure service, with
-- its own identifier. A subject's keys carry legal_hold while at least one of its holds is open
-- (released_datetime NULL), with the reason of the latest. Releasing a hold fills its released_*
-- columns; rows are never deleted (grants). Replay after a restore of security_subject_keys sets
-- the hold flags again from the open rows. References only; no personal data.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS `data_subject_legal_holds` (
  `legal_hold_id`          char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id`                 char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `data_subject_id`        char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `hold_reason`            varchar(200) NOT NULL COMMENT 'Reference of the hold (e.g., a matter number); no personal data',
  `placed_datetime`        datetime(6) NOT NULL,
  `placed_datetime_epoch`  bigint NOT NULL,
  `placed_by_sm_memb_id`   char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `released_datetime`      datetime(6) DEFAULT NULL COMMENT 'NULL while the hold is open',
  `released_datetime_epoch` bigint DEFAULT NULL,
  `released_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `release_ref`            varchar(200) DEFAULT NULL COMMENT 'Authorizing reference of the release; no personal data',
  PRIMARY KEY (`legal_hold_id`),
  KEY `idx_dslh_subject` (`org_id`, `data_subject_id`, `released_datetime`),
  CONSTRAINT `chk_dslh_ids` CHECK (REGEXP_LIKE(`legal_hold_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c') AND REGEXP_LIKE(`data_subject_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c')
    AND (`org_id` IS NULL OR REGEXP_LIKE(`org_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c'))),
  CONSTRAINT `chk_dslh_release` CHECK ((`released_datetime` IS NULL) = (`released_datetime_epoch` IS NULL)
    AND (`released_datetime` IS NULL) = (`released_by_sm_memb_id` IS NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='One row per legal hold; released holds stay (no DELETE by grants)';

-- UPDATE only on the release columns, so who placed a hold, when and why stay as written. A
-- database that ran an earlier draft of this upgrade holds UPDATE on the whole table: granting it
-- and revoking it again works whether or not it is held, then the columns are granted.
GRANT SELECT, INSERT, UPDATE ON `security_keys`.`data_subject_legal_holds` TO 'pqca_erasure_operator';
REVOKE UPDATE ON `security_keys`.`data_subject_legal_holds` FROM 'pqca_erasure_operator';
GRANT UPDATE (`released_datetime`, `released_datetime_epoch`, `released_by_sm_memb_id`, `release_ref`) ON `security_keys`.`data_subject_legal_holds` TO 'pqca_erasure_operator';
