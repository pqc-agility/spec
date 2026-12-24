-- Upgrade 2026-12: signed audit checkpoints (AUDIT_CHECKPOINT:v1).
-- For a database created before this table existed; a new database gets it from
-- 01_security_keys_core.sql and 09_roles_and_grants.sql. Run as the schema owner. Safe to repeat.
USE `security_keys`;

-- -----------------------------------------------------------------------------
-- Signed audit checkpoints (AUDIT_CHECKPOINT:v1, Blueprint Section 9.6). Each row records the
-- chain at one point (event count, last row_hash, last event) signed with a key the database
-- cannot use: an ML-DSA key in a KMS (AWS KMS, OpenBao Transit) or a key file kept outside
-- the database. Someone who can write to the database can rebuild the hash chain, but cannot
-- sign a checkpoint for the rebuilt chain: the rebuilt chain fails against an earlier
-- checkpoint. Append-only (INSERT only); also copy each checkpoint outside the database, so a
-- deleted checkpoint row is caught by the copy.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS `audit_checkpoints` (
  `checkpoint_id`          char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'UUIDv7; signed into the checkpoint',
  `chain_name`             varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'key_lifecycle_audit_log',
  `event_count`            bigint NOT NULL COMMENT 'Events in the chain up to and including last_audit_event_id',
  `last_row_hash`          char(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_audit_event_id`    char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'NULL for an empty chain',
  `created_epoch_ms`       bigint NOT NULL,
  `signature_algorithm`    varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'ML-DSA-65',
  `signer_key_id`          varchar(512) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'KMS key ARN, Transit key name and version, or key file fingerprint',
  `signature`              varchar(8192) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Base64',
  `created_datetime`       datetime(6) NOT NULL,
  PRIMARY KEY (`checkpoint_id`),
  KEY `idx_acp_chain` (`chain_name`, `event_count`),
  CONSTRAINT `chk_acp_ids` CHECK (REGEXP_LIKE(`checkpoint_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c')),
  CONSTRAINT `chk_acp_count` CHECK (`event_count` >= 0 AND `created_epoch_ms` >= 0),
  CONSTRAINT `chk_acp_hash` CHECK (REGEXP_LIKE(`last_row_hash`, '^[0-9a-f]{64}$', 'c')),
  CONSTRAINT `chk_acp_id` CHECK (`last_audit_event_id` IS NULL OR REGEXP_LIKE(`last_audit_event_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='Signed checkpoints of the audit chain; INSERT only';

GRANT INSERT ON `security_keys`.`audit_checkpoints` TO 'pqca_policy_admin';
