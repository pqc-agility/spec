-- =============================================================================
-- PQC Agility — Reference MySQL Schema (Blueprint v8.2)
-- 04: Right to erasure — per-data-subject keys (Mode C) and erasure events (Section 9.2, 9.8)
-- =============================================================================
-- data_subject_keys lives in its OWN database so that it can have its own, short backup
-- retention aligned with the organization's erasure response time. Erasure events live in
-- security_keys (separate backups) so they can be replayed after any restore of
-- security_subject_keys.
-- =============================================================================

CREATE DATABASE IF NOT EXISTS `security_subject_keys`
  DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci;
USE `security_subject_keys`;

CREATE TABLE `data_subject_keys` (
  `subject_key_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id`                 char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `data_subject_id`        char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Surrogate identifier (e.g., UUIDv7), never a natural identifier',
  `key_label`              varchar(200) NOT NULL COMMENT 'Purpose key that wraps this subject key',
  `wrapping_key_version`   int UNSIGNED NOT NULL COMMENT 'Updated when the purpose key rotates (re-wrap only)',
  `wrap_algorithm`         varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'AES-256-KW',
  `wrapped_key`            varchar(100) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Base64 of the AES Key Wrap output (40 bytes for a 256-bit key)',
  `legal_hold`             boolean NOT NULL DEFAULT 0,
  `legal_hold_reason`      varchar(500) DEFAULT NULL COMMENT 'e.g., KYC / AML record retention; never personal data',
  `status`                 enum('active','erasure_deferred') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'active',
  `created_datetime`       datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL,
  `created_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime`  datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL,
  `last_updated_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  PRIMARY KEY (`subject_key_id`),
  UNIQUE KEY `uk_dsk_subject_label` (`org_id`, `data_subject_id`, `key_label`),
  KEY `idx_dsk_rewrap` (`key_label`, `wrapping_key_version`),
  CONSTRAINT `chk_dsk_hold` CHECK (`legal_hold` = 0 OR `legal_hold_reason` IS NOT NULL)
) ENGINE=InnoDB COMMENT='Erasure = DELETE of the row; separate, short backup retention';

USE `security_keys`;

CREATE TABLE `data_subject_erasure_events` (
  `erasure_seq`            bigint UNSIGNED NOT NULL AUTO_INCREMENT,
  `erasure_event_id`       char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id`                 char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `data_subject_id`        char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `key_label`              varchar(200) DEFAULT NULL COMMENT 'NULL = all subject keys of this data subject',
  `outcome`                enum('executed','deferred_legal_hold','hold_released') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `request_ref`            varchar(200) NOT NULL COMMENT 'Authorizing request reference; no personal data',
  `actor_sm_memb_id`       char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `event_datetime`         datetime(6) NOT NULL,
  `event_datetime_epoch`   bigint NOT NULL,
  PRIMARY KEY (`erasure_seq`),
  UNIQUE KEY `uk_dsee_event` (`erasure_event_id`),
  KEY `idx_dsee_subject` (`data_subject_id`),
  KEY `idx_dsee_time` (`event_datetime`)
) ENGINE=InnoDB COMMENT='Append-only; replayed after any restore of security_subject_keys';

DELIMITER //
CREATE TRIGGER `trg_dsee_no_update` BEFORE UPDATE ON `data_subject_erasure_events` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'data_subject_erasure_events is append-only'; END//
CREATE TRIGGER `trg_dsee_no_delete` BEFORE DELETE ON `data_subject_erasure_events` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'data_subject_erasure_events is append-only'; END//
DELIMITER ;
