-- Upgrade 2027-01: signed checkpoints of the erasure event chain (AUDIT_CHECKPOINT:v1).
-- For a database created before this table existed; a new database gets it from 04_erasure.sql
-- and 09_roles_and_grants.sql. Run as the schema owner. Safe to repeat. Needed before the erasure
-- part of 0.1.0-beta.15 writes checkpoints; verification without checkpoints works without it.
USE `security_keys`;

-- -----------------------------------------------------------------------------
-- Signed checkpoints of the erasure event chain (AUDIT_CHECKPOINT:v1 with chain_name
-- data_subject_erasure_events, as for the audit chain). Each row records the chain at one point,
-- signed with a key the database cannot use, so a rebuilt or shortened chain fails against an
-- earlier checkpoint. Written by the erasure operator; append-only (INSERT only). Also copy each
-- checkpoint outside the database, so a deleted row is caught by the copy.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS `data_subject_erasure_checkpoints` (
  `checkpoint_id`          char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'UUIDv7; signed into the checkpoint',
  `chain_name`             varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'data_subject_erasure_events',
  `event_count`            bigint NOT NULL COMMENT 'Chained events up to and including last_erasure_event_id',
  `last_row_hash`          char(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_erasure_event_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'NULL for an empty chain; signed as last_audit_event_id',
  `created_epoch_ms`       bigint NOT NULL,
  `signature_algorithm`    varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'ML-DSA-65',
  `signer_key_id`          varchar(512) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'KMS key ARN, Transit key name and version, or key file fingerprint',
  `signature`              varchar(8192) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Base64',
  `created_datetime`       datetime(6) NOT NULL,
  PRIMARY KEY (`checkpoint_id`),
  KEY `idx_dsecp_chain` (`chain_name`, `event_count`),
  CONSTRAINT `chk_dsecp_ids` CHECK (REGEXP_LIKE(`checkpoint_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c')),
  CONSTRAINT `chk_dsecp_count` CHECK (`event_count` >= 0 AND `created_epoch_ms` >= 0),
  CONSTRAINT `chk_dsecp_hash` CHECK (REGEXP_LIKE(`last_row_hash`, '^[0-9a-f]{64}$', 'c')),
  CONSTRAINT `chk_dsecp_id` CHECK (`last_erasure_event_id` IS NULL OR REGEXP_LIKE(`last_erasure_event_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='Signed checkpoints of the erasure event chain (AUDIT_CHECKPOINT:v1); INSERT only';

GRANT SELECT, INSERT ON `security_keys`.`data_subject_erasure_checkpoints` TO 'pqca_erasure_operator';
