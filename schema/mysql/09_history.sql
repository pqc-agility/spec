-- =============================================================================
-- PQC Agility — Reference MySQL Schema (Blueprint v8.2)
-- 09: Current-state history tables (generated from 01-03; do not edit by hand)
-- =============================================================================
-- Current-state tables are updated in place and keep stable row identifiers (e.g., mek_id),
-- so foreign keys and business keys stay valid. Every INSERT, UPDATE, and DELETE writes a
-- full snapshot of the row to <table>_history through AFTER triggers, so history is complete
-- even for changes made outside the library. History tables are append-only.
--
-- To link a change to its audit event, the provisioning layer sets the session variable
-- @pqca_audit_event_id before the change and clears it afterwards.
--
-- Key metadata rows are never deleted (keys are retired through is_active_status), so DELETE
-- is rejected on the three key tables.
--
-- security_subject_keys.data_subject_keys deliberately has NO history table: copies of wrapped
-- subject keys would defeat erasure (Blueprint Section 9.8).
-- =============================================================================
USE `security_keys`;


-- -----------------------------------------------------------------------------
-- message_encryption_keys_history
-- -----------------------------------------------------------------------------
CREATE TABLE `message_encryption_keys_history` (
  `history_seq`            bigint UNSIGNED NOT NULL AUTO_INCREMENT,
  `change_type`            enum('insert','update','delete') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `history_datetime`       datetime(6) NOT NULL COMMENT 'UTC',
  `history_datetime_epoch` bigint NOT NULL,
  `audit_event_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'From @pqca_audit_event_id when set',
  `mek_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `key_label` varchar(200) NOT NULL,
  `key_version` int UNSIGNED NOT NULL,
  `metadata_schema_version` smallint UNSIGNED NOT NULL DEFAULT 2,
  `key_owner` enum('self','counterparty') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'self',
  `counterparty_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `encryption_algorithm` varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `kem_algorithm` varchar(64) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `output_encoding` enum('BASE64','HEX') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'BASE64',
  `secret_store_provider` varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `secret_store_hosting` enum('self_hosted','third_party_managed','third_party_hosted_self_managed_keys') CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `secret_key_ref` varchar(2048) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `public_key_ref` varchar(2048) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `public_key_fingerprint` char(64) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `certificate_ref` varchar(2048) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `algorithm_metadata_json` json DEFAULT NULL,
  `valid_from_date_time` datetime(6) NOT NULL,
  `valid_to_date_time` datetime(6) DEFAULT NULL,
  `created_datetime` datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL,
  `created_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime` datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL,
  `last_updated_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `is_active_status` enum('active','verify_decrypt_only','compromised_revoked','disabled','destroyed') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'active',
  PRIMARY KEY (`history_seq`),
  KEY `idx_message_encryption_keys_history_entity` (`mek_id`, `history_seq`)
) ENGINE=InnoDB COMMENT='Append-only snapshots of message_encryption_keys';

DELIMITER //
CREATE TRIGGER `trg_message_encryption_keys_h_ins` AFTER INSERT ON `message_encryption_keys` FOR EACH ROW
BEGIN
  INSERT INTO `message_encryption_keys_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `mek_id`, `org_id`, `key_label`, `key_version`, `metadata_schema_version`, `key_owner`, `counterparty_id`, `encryption_algorithm`, `kem_algorithm`, `output_encoding`, `secret_store_provider`, `secret_store_hosting`, `secret_key_ref`, `public_key_ref`, `public_key_fingerprint`, `certificate_ref`, `algorithm_metadata_json`, `valid_from_date_time`, `valid_to_date_time`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`, `is_active_status`)
  VALUES ('insert', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, NEW.`mek_id`, NEW.`org_id`, NEW.`key_label`, NEW.`key_version`, NEW.`metadata_schema_version`, NEW.`key_owner`, NEW.`counterparty_id`, NEW.`encryption_algorithm`, NEW.`kem_algorithm`, NEW.`output_encoding`, NEW.`secret_store_provider`, NEW.`secret_store_hosting`, NEW.`secret_key_ref`, NEW.`public_key_ref`, NEW.`public_key_fingerprint`, NEW.`certificate_ref`, NEW.`algorithm_metadata_json`, NEW.`valid_from_date_time`, NEW.`valid_to_date_time`, NEW.`created_datetime`, NEW.`created_datetime_epoch`, NEW.`created_by_sm_memb_id`, NEW.`last_updated_datetime`, NEW.`last_updated_datetime_epoch`, NEW.`last_updated_by_sm_memb_id`, NEW.`is_active_status`);
END//
CREATE TRIGGER `trg_message_encryption_keys_h_upd` AFTER UPDATE ON `message_encryption_keys` FOR EACH ROW
BEGIN
  INSERT INTO `message_encryption_keys_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `mek_id`, `org_id`, `key_label`, `key_version`, `metadata_schema_version`, `key_owner`, `counterparty_id`, `encryption_algorithm`, `kem_algorithm`, `output_encoding`, `secret_store_provider`, `secret_store_hosting`, `secret_key_ref`, `public_key_ref`, `public_key_fingerprint`, `certificate_ref`, `algorithm_metadata_json`, `valid_from_date_time`, `valid_to_date_time`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`, `is_active_status`)
  VALUES ('update', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, NEW.`mek_id`, NEW.`org_id`, NEW.`key_label`, NEW.`key_version`, NEW.`metadata_schema_version`, NEW.`key_owner`, NEW.`counterparty_id`, NEW.`encryption_algorithm`, NEW.`kem_algorithm`, NEW.`output_encoding`, NEW.`secret_store_provider`, NEW.`secret_store_hosting`, NEW.`secret_key_ref`, NEW.`public_key_ref`, NEW.`public_key_fingerprint`, NEW.`certificate_ref`, NEW.`algorithm_metadata_json`, NEW.`valid_from_date_time`, NEW.`valid_to_date_time`, NEW.`created_datetime`, NEW.`created_datetime_epoch`, NEW.`created_by_sm_memb_id`, NEW.`last_updated_datetime`, NEW.`last_updated_datetime_epoch`, NEW.`last_updated_by_sm_memb_id`, NEW.`is_active_status`);
END//
CREATE TRIGGER `trg_message_encryption_keys_h_del` AFTER DELETE ON `message_encryption_keys` FOR EACH ROW
BEGIN
  INSERT INTO `message_encryption_keys_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `mek_id`, `org_id`, `key_label`, `key_version`, `metadata_schema_version`, `key_owner`, `counterparty_id`, `encryption_algorithm`, `kem_algorithm`, `output_encoding`, `secret_store_provider`, `secret_store_hosting`, `secret_key_ref`, `public_key_ref`, `public_key_fingerprint`, `certificate_ref`, `algorithm_metadata_json`, `valid_from_date_time`, `valid_to_date_time`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`, `is_active_status`)
  VALUES ('delete', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, OLD.`mek_id`, OLD.`org_id`, OLD.`key_label`, OLD.`key_version`, OLD.`metadata_schema_version`, OLD.`key_owner`, OLD.`counterparty_id`, OLD.`encryption_algorithm`, OLD.`kem_algorithm`, OLD.`output_encoding`, OLD.`secret_store_provider`, OLD.`secret_store_hosting`, OLD.`secret_key_ref`, OLD.`public_key_ref`, OLD.`public_key_fingerprint`, OLD.`certificate_ref`, OLD.`algorithm_metadata_json`, OLD.`valid_from_date_time`, OLD.`valid_to_date_time`, OLD.`created_datetime`, OLD.`created_datetime_epoch`, OLD.`created_by_sm_memb_id`, OLD.`last_updated_datetime`, OLD.`last_updated_datetime_epoch`, OLD.`last_updated_by_sm_memb_id`, OLD.`is_active_status`);
END//
CREATE TRIGGER `trg_message_encryption_keys_no_del` BEFORE DELETE ON `message_encryption_keys` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'message_encryption_keys: key metadata is never deleted; retire keys through is_active_status'; END//
CREATE TRIGGER `trg_message_encryption_keys_history_no_upd` BEFORE UPDATE ON `message_encryption_keys_history` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'message_encryption_keys_history is append-only'; END//
CREATE TRIGGER `trg_message_encryption_keys_history_no_del` BEFORE DELETE ON `message_encryption_keys_history` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'message_encryption_keys_history is append-only'; END//
DELIMITER ;


-- -----------------------------------------------------------------------------
-- message_digital_signature_keys_history
-- -----------------------------------------------------------------------------
CREATE TABLE `message_digital_signature_keys_history` (
  `history_seq`            bigint UNSIGNED NOT NULL AUTO_INCREMENT,
  `change_type`            enum('insert','update','delete') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `history_datetime`       datetime(6) NOT NULL COMMENT 'UTC',
  `history_datetime_epoch` bigint NOT NULL,
  `audit_event_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'From @pqca_audit_event_id when set',
  `mdsk_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `key_label` varchar(200) NOT NULL,
  `key_version` int UNSIGNED NOT NULL,
  `metadata_schema_version` smallint UNSIGNED NOT NULL DEFAULT 2,
  `key_owner` enum('self','counterparty') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'self',
  `counterparty_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `ds_algorithm` varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `ds_output_encoding` enum('BASE64','HEX') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'BASE64',
  `secret_store_provider` varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `secret_store_hosting` enum('self_hosted','third_party_managed','third_party_hosted_self_managed_keys') CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `signing_key_ref` varchar(2048) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `verification_key_ref` varchar(2048) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `public_key_fingerprint` char(64) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `certificate_ref` varchar(2048) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `algorithm_metadata_json` json DEFAULT NULL,
  `valid_from_date_time` datetime(6) NOT NULL,
  `valid_to_date_time` datetime(6) DEFAULT NULL,
  `created_datetime` datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL,
  `created_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime` datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL,
  `last_updated_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `is_active_status` enum('active','verify_decrypt_only','compromised_revoked','disabled','destroyed') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'active',
  PRIMARY KEY (`history_seq`),
  KEY `idx_message_digital_signature_keys_history_entity` (`mdsk_id`, `history_seq`)
) ENGINE=InnoDB COMMENT='Append-only snapshots of message_digital_signature_keys';

DELIMITER //
CREATE TRIGGER `trg_message_digital_signature_keys_h_ins` AFTER INSERT ON `message_digital_signature_keys` FOR EACH ROW
BEGIN
  INSERT INTO `message_digital_signature_keys_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `mdsk_id`, `org_id`, `key_label`, `key_version`, `metadata_schema_version`, `key_owner`, `counterparty_id`, `ds_algorithm`, `ds_output_encoding`, `secret_store_provider`, `secret_store_hosting`, `signing_key_ref`, `verification_key_ref`, `public_key_fingerprint`, `certificate_ref`, `algorithm_metadata_json`, `valid_from_date_time`, `valid_to_date_time`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`, `is_active_status`)
  VALUES ('insert', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, NEW.`mdsk_id`, NEW.`org_id`, NEW.`key_label`, NEW.`key_version`, NEW.`metadata_schema_version`, NEW.`key_owner`, NEW.`counterparty_id`, NEW.`ds_algorithm`, NEW.`ds_output_encoding`, NEW.`secret_store_provider`, NEW.`secret_store_hosting`, NEW.`signing_key_ref`, NEW.`verification_key_ref`, NEW.`public_key_fingerprint`, NEW.`certificate_ref`, NEW.`algorithm_metadata_json`, NEW.`valid_from_date_time`, NEW.`valid_to_date_time`, NEW.`created_datetime`, NEW.`created_datetime_epoch`, NEW.`created_by_sm_memb_id`, NEW.`last_updated_datetime`, NEW.`last_updated_datetime_epoch`, NEW.`last_updated_by_sm_memb_id`, NEW.`is_active_status`);
END//
CREATE TRIGGER `trg_message_digital_signature_keys_h_upd` AFTER UPDATE ON `message_digital_signature_keys` FOR EACH ROW
BEGIN
  INSERT INTO `message_digital_signature_keys_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `mdsk_id`, `org_id`, `key_label`, `key_version`, `metadata_schema_version`, `key_owner`, `counterparty_id`, `ds_algorithm`, `ds_output_encoding`, `secret_store_provider`, `secret_store_hosting`, `signing_key_ref`, `verification_key_ref`, `public_key_fingerprint`, `certificate_ref`, `algorithm_metadata_json`, `valid_from_date_time`, `valid_to_date_time`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`, `is_active_status`)
  VALUES ('update', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, NEW.`mdsk_id`, NEW.`org_id`, NEW.`key_label`, NEW.`key_version`, NEW.`metadata_schema_version`, NEW.`key_owner`, NEW.`counterparty_id`, NEW.`ds_algorithm`, NEW.`ds_output_encoding`, NEW.`secret_store_provider`, NEW.`secret_store_hosting`, NEW.`signing_key_ref`, NEW.`verification_key_ref`, NEW.`public_key_fingerprint`, NEW.`certificate_ref`, NEW.`algorithm_metadata_json`, NEW.`valid_from_date_time`, NEW.`valid_to_date_time`, NEW.`created_datetime`, NEW.`created_datetime_epoch`, NEW.`created_by_sm_memb_id`, NEW.`last_updated_datetime`, NEW.`last_updated_datetime_epoch`, NEW.`last_updated_by_sm_memb_id`, NEW.`is_active_status`);
END//
CREATE TRIGGER `trg_message_digital_signature_keys_h_del` AFTER DELETE ON `message_digital_signature_keys` FOR EACH ROW
BEGIN
  INSERT INTO `message_digital_signature_keys_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `mdsk_id`, `org_id`, `key_label`, `key_version`, `metadata_schema_version`, `key_owner`, `counterparty_id`, `ds_algorithm`, `ds_output_encoding`, `secret_store_provider`, `secret_store_hosting`, `signing_key_ref`, `verification_key_ref`, `public_key_fingerprint`, `certificate_ref`, `algorithm_metadata_json`, `valid_from_date_time`, `valid_to_date_time`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`, `is_active_status`)
  VALUES ('delete', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, OLD.`mdsk_id`, OLD.`org_id`, OLD.`key_label`, OLD.`key_version`, OLD.`metadata_schema_version`, OLD.`key_owner`, OLD.`counterparty_id`, OLD.`ds_algorithm`, OLD.`ds_output_encoding`, OLD.`secret_store_provider`, OLD.`secret_store_hosting`, OLD.`signing_key_ref`, OLD.`verification_key_ref`, OLD.`public_key_fingerprint`, OLD.`certificate_ref`, OLD.`algorithm_metadata_json`, OLD.`valid_from_date_time`, OLD.`valid_to_date_time`, OLD.`created_datetime`, OLD.`created_datetime_epoch`, OLD.`created_by_sm_memb_id`, OLD.`last_updated_datetime`, OLD.`last_updated_datetime_epoch`, OLD.`last_updated_by_sm_memb_id`, OLD.`is_active_status`);
END//
CREATE TRIGGER `trg_message_digital_signature_keys_no_del` BEFORE DELETE ON `message_digital_signature_keys` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'message_digital_signature_keys: key metadata is never deleted; retire keys through is_active_status'; END//
CREATE TRIGGER `trg_message_digital_signature_keys_history_no_upd` BEFORE UPDATE ON `message_digital_signature_keys_history` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'message_digital_signature_keys_history is append-only'; END//
CREATE TRIGGER `trg_message_digital_signature_keys_history_no_del` BEFORE DELETE ON `message_digital_signature_keys_history` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'message_digital_signature_keys_history is append-only'; END//
DELIMITER ;


-- -----------------------------------------------------------------------------
-- message_blind_index_keys_history
-- -----------------------------------------------------------------------------
CREATE TABLE `message_blind_index_keys_history` (
  `history_seq`            bigint UNSIGNED NOT NULL AUTO_INCREMENT,
  `change_type`            enum('insert','update','delete') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `history_datetime`       datetime(6) NOT NULL COMMENT 'UTC',
  `history_datetime_epoch` bigint NOT NULL,
  `audit_event_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'From @pqca_audit_event_id when set',
  `mbik_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `key_label` varchar(200) NOT NULL,
  `key_version` int UNSIGNED NOT NULL,
  `metadata_schema_version` smallint UNSIGNED NOT NULL DEFAULT 2,
  `blind_index_algorithm` varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `bi_output_encoding` enum('BASE64','HEX') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'BASE64',
  `secret_store_provider` varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `secret_store_hosting` enum('self_hosted','third_party_managed','third_party_hosted_self_managed_keys') CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `bi_key_ref` varchar(2048) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `algorithm_metadata_json` json DEFAULT NULL,
  `valid_from_date_time` datetime(6) NOT NULL,
  `valid_to_date_time` datetime(6) DEFAULT NULL,
  `created_datetime` datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL,
  `created_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime` datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL,
  `last_updated_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `is_active_status` enum('active','verify_decrypt_only','compromised_revoked','disabled','destroyed') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'active',
  PRIMARY KEY (`history_seq`),
  KEY `idx_message_blind_index_keys_history_entity` (`mbik_id`, `history_seq`)
) ENGINE=InnoDB COMMENT='Append-only snapshots of message_blind_index_keys';

DELIMITER //
CREATE TRIGGER `trg_message_blind_index_keys_h_ins` AFTER INSERT ON `message_blind_index_keys` FOR EACH ROW
BEGIN
  INSERT INTO `message_blind_index_keys_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `mbik_id`, `org_id`, `key_label`, `key_version`, `metadata_schema_version`, `blind_index_algorithm`, `bi_output_encoding`, `secret_store_provider`, `secret_store_hosting`, `bi_key_ref`, `algorithm_metadata_json`, `valid_from_date_time`, `valid_to_date_time`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`, `is_active_status`)
  VALUES ('insert', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, NEW.`mbik_id`, NEW.`org_id`, NEW.`key_label`, NEW.`key_version`, NEW.`metadata_schema_version`, NEW.`blind_index_algorithm`, NEW.`bi_output_encoding`, NEW.`secret_store_provider`, NEW.`secret_store_hosting`, NEW.`bi_key_ref`, NEW.`algorithm_metadata_json`, NEW.`valid_from_date_time`, NEW.`valid_to_date_time`, NEW.`created_datetime`, NEW.`created_datetime_epoch`, NEW.`created_by_sm_memb_id`, NEW.`last_updated_datetime`, NEW.`last_updated_datetime_epoch`, NEW.`last_updated_by_sm_memb_id`, NEW.`is_active_status`);
END//
CREATE TRIGGER `trg_message_blind_index_keys_h_upd` AFTER UPDATE ON `message_blind_index_keys` FOR EACH ROW
BEGIN
  INSERT INTO `message_blind_index_keys_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `mbik_id`, `org_id`, `key_label`, `key_version`, `metadata_schema_version`, `blind_index_algorithm`, `bi_output_encoding`, `secret_store_provider`, `secret_store_hosting`, `bi_key_ref`, `algorithm_metadata_json`, `valid_from_date_time`, `valid_to_date_time`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`, `is_active_status`)
  VALUES ('update', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, NEW.`mbik_id`, NEW.`org_id`, NEW.`key_label`, NEW.`key_version`, NEW.`metadata_schema_version`, NEW.`blind_index_algorithm`, NEW.`bi_output_encoding`, NEW.`secret_store_provider`, NEW.`secret_store_hosting`, NEW.`bi_key_ref`, NEW.`algorithm_metadata_json`, NEW.`valid_from_date_time`, NEW.`valid_to_date_time`, NEW.`created_datetime`, NEW.`created_datetime_epoch`, NEW.`created_by_sm_memb_id`, NEW.`last_updated_datetime`, NEW.`last_updated_datetime_epoch`, NEW.`last_updated_by_sm_memb_id`, NEW.`is_active_status`);
END//
CREATE TRIGGER `trg_message_blind_index_keys_h_del` AFTER DELETE ON `message_blind_index_keys` FOR EACH ROW
BEGIN
  INSERT INTO `message_blind_index_keys_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `mbik_id`, `org_id`, `key_label`, `key_version`, `metadata_schema_version`, `blind_index_algorithm`, `bi_output_encoding`, `secret_store_provider`, `secret_store_hosting`, `bi_key_ref`, `algorithm_metadata_json`, `valid_from_date_time`, `valid_to_date_time`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`, `is_active_status`)
  VALUES ('delete', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, OLD.`mbik_id`, OLD.`org_id`, OLD.`key_label`, OLD.`key_version`, OLD.`metadata_schema_version`, OLD.`blind_index_algorithm`, OLD.`bi_output_encoding`, OLD.`secret_store_provider`, OLD.`secret_store_hosting`, OLD.`bi_key_ref`, OLD.`algorithm_metadata_json`, OLD.`valid_from_date_time`, OLD.`valid_to_date_time`, OLD.`created_datetime`, OLD.`created_datetime_epoch`, OLD.`created_by_sm_memb_id`, OLD.`last_updated_datetime`, OLD.`last_updated_datetime_epoch`, OLD.`last_updated_by_sm_memb_id`, OLD.`is_active_status`);
END//
CREATE TRIGGER `trg_message_blind_index_keys_no_del` BEFORE DELETE ON `message_blind_index_keys` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'message_blind_index_keys: key metadata is never deleted; retire keys through is_active_status'; END//
CREATE TRIGGER `trg_message_blind_index_keys_history_no_upd` BEFORE UPDATE ON `message_blind_index_keys_history` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'message_blind_index_keys_history is append-only'; END//
CREATE TRIGGER `trg_message_blind_index_keys_history_no_del` BEFORE DELETE ON `message_blind_index_keys_history` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'message_blind_index_keys_history is append-only'; END//
DELIMITER ;


-- -----------------------------------------------------------------------------
-- counterparties_history
-- -----------------------------------------------------------------------------
CREATE TABLE `counterparties_history` (
  `history_seq`            bigint UNSIGNED NOT NULL AUTO_INCREMENT,
  `change_type`            enum('insert','update','delete') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `history_datetime`       datetime(6) NOT NULL COMMENT 'UTC',
  `history_datetime_epoch` bigint NOT NULL,
  `audit_event_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'From @pqca_audit_event_id when set',
  `counterparty_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `display_name` varchar(300) NOT NULL,
  `external_ref` varchar(200) DEFAULT NULL,
  `status` enum('active','suspended','offboarded') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'active',
  `created_datetime` datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL,
  `created_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime` datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL,
  `last_updated_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  PRIMARY KEY (`history_seq`),
  KEY `idx_counterparties_history_entity` (`counterparty_id`, `history_seq`)
) ENGINE=InnoDB COMMENT='Append-only snapshots of counterparties';

DELIMITER //
CREATE TRIGGER `trg_counterparties_h_ins` AFTER INSERT ON `counterparties` FOR EACH ROW
BEGIN
  INSERT INTO `counterparties_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `counterparty_id`, `org_id`, `display_name`, `external_ref`, `status`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)
  VALUES ('insert', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, NEW.`counterparty_id`, NEW.`org_id`, NEW.`display_name`, NEW.`external_ref`, NEW.`status`, NEW.`created_datetime`, NEW.`created_datetime_epoch`, NEW.`created_by_sm_memb_id`, NEW.`last_updated_datetime`, NEW.`last_updated_datetime_epoch`, NEW.`last_updated_by_sm_memb_id`);
END//
CREATE TRIGGER `trg_counterparties_h_upd` AFTER UPDATE ON `counterparties` FOR EACH ROW
BEGIN
  INSERT INTO `counterparties_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `counterparty_id`, `org_id`, `display_name`, `external_ref`, `status`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)
  VALUES ('update', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, NEW.`counterparty_id`, NEW.`org_id`, NEW.`display_name`, NEW.`external_ref`, NEW.`status`, NEW.`created_datetime`, NEW.`created_datetime_epoch`, NEW.`created_by_sm_memb_id`, NEW.`last_updated_datetime`, NEW.`last_updated_datetime_epoch`, NEW.`last_updated_by_sm_memb_id`);
END//
CREATE TRIGGER `trg_counterparties_h_del` AFTER DELETE ON `counterparties` FOR EACH ROW
BEGIN
  INSERT INTO `counterparties_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `counterparty_id`, `org_id`, `display_name`, `external_ref`, `status`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)
  VALUES ('delete', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, OLD.`counterparty_id`, OLD.`org_id`, OLD.`display_name`, OLD.`external_ref`, OLD.`status`, OLD.`created_datetime`, OLD.`created_datetime_epoch`, OLD.`created_by_sm_memb_id`, OLD.`last_updated_datetime`, OLD.`last_updated_datetime_epoch`, OLD.`last_updated_by_sm_memb_id`);
END//
CREATE TRIGGER `trg_counterparties_history_no_upd` BEFORE UPDATE ON `counterparties_history` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'counterparties_history is append-only'; END//
CREATE TRIGGER `trg_counterparties_history_no_del` BEFORE DELETE ON `counterparties_history` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'counterparties_history is append-only'; END//
DELIMITER ;


-- -----------------------------------------------------------------------------
-- crypto_policy_profiles_history
-- -----------------------------------------------------------------------------
CREATE TABLE `crypto_policy_profiles_history` (
  `history_seq`            bigint UNSIGNED NOT NULL AUTO_INCREMENT,
  `change_type`            enum('insert','update','delete') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `history_datetime`       datetime(6) NOT NULL COMMENT 'UTC',
  `history_datetime_epoch` bigint NOT NULL,
  `audit_event_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'From @pqca_audit_event_id when set',
  `profile_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `profile_name` varchar(100) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `description` varchar(1000) DEFAULT NULL,
  `planning_lead_time_months` smallint UNSIGNED NOT NULL DEFAULT 18,
  `require_validated_module` boolean NOT NULL DEFAULT 0,
  `is_preloaded` boolean NOT NULL DEFAULT 0,
  `data_pack_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `status` enum('active','retired') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'active',
  `created_datetime` datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL,
  `created_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime` datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL,
  `last_updated_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  PRIMARY KEY (`history_seq`),
  KEY `idx_crypto_policy_profiles_history_entity` (`profile_id`, `history_seq`)
) ENGINE=InnoDB COMMENT='Append-only snapshots of crypto_policy_profiles';

DELIMITER //
CREATE TRIGGER `trg_crypto_policy_profiles_h_ins` AFTER INSERT ON `crypto_policy_profiles` FOR EACH ROW
BEGIN
  INSERT INTO `crypto_policy_profiles_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `profile_id`, `profile_name`, `description`, `planning_lead_time_months`, `require_validated_module`, `is_preloaded`, `data_pack_id`, `status`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)
  VALUES ('insert', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, NEW.`profile_id`, NEW.`profile_name`, NEW.`description`, NEW.`planning_lead_time_months`, NEW.`require_validated_module`, NEW.`is_preloaded`, NEW.`data_pack_id`, NEW.`status`, NEW.`created_datetime`, NEW.`created_datetime_epoch`, NEW.`created_by_sm_memb_id`, NEW.`last_updated_datetime`, NEW.`last_updated_datetime_epoch`, NEW.`last_updated_by_sm_memb_id`);
END//
CREATE TRIGGER `trg_crypto_policy_profiles_h_upd` AFTER UPDATE ON `crypto_policy_profiles` FOR EACH ROW
BEGIN
  INSERT INTO `crypto_policy_profiles_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `profile_id`, `profile_name`, `description`, `planning_lead_time_months`, `require_validated_module`, `is_preloaded`, `data_pack_id`, `status`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)
  VALUES ('update', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, NEW.`profile_id`, NEW.`profile_name`, NEW.`description`, NEW.`planning_lead_time_months`, NEW.`require_validated_module`, NEW.`is_preloaded`, NEW.`data_pack_id`, NEW.`status`, NEW.`created_datetime`, NEW.`created_datetime_epoch`, NEW.`created_by_sm_memb_id`, NEW.`last_updated_datetime`, NEW.`last_updated_datetime_epoch`, NEW.`last_updated_by_sm_memb_id`);
END//
CREATE TRIGGER `trg_crypto_policy_profiles_h_del` AFTER DELETE ON `crypto_policy_profiles` FOR EACH ROW
BEGIN
  INSERT INTO `crypto_policy_profiles_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `profile_id`, `profile_name`, `description`, `planning_lead_time_months`, `require_validated_module`, `is_preloaded`, `data_pack_id`, `status`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)
  VALUES ('delete', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, OLD.`profile_id`, OLD.`profile_name`, OLD.`description`, OLD.`planning_lead_time_months`, OLD.`require_validated_module`, OLD.`is_preloaded`, OLD.`data_pack_id`, OLD.`status`, OLD.`created_datetime`, OLD.`created_datetime_epoch`, OLD.`created_by_sm_memb_id`, OLD.`last_updated_datetime`, OLD.`last_updated_datetime_epoch`, OLD.`last_updated_by_sm_memb_id`);
END//
CREATE TRIGGER `trg_crypto_policy_profiles_history_no_upd` BEFORE UPDATE ON `crypto_policy_profiles_history` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'crypto_policy_profiles_history is append-only'; END//
CREATE TRIGGER `trg_crypto_policy_profiles_history_no_del` BEFORE DELETE ON `crypto_policy_profiles_history` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'crypto_policy_profiles_history is append-only'; END//
DELIMITER ;


-- -----------------------------------------------------------------------------
-- crypto_policy_profile_algorithm_settings_history
-- -----------------------------------------------------------------------------
CREATE TABLE `crypto_policy_profile_algorithm_settings_history` (
  `history_seq`            bigint UNSIGNED NOT NULL AUTO_INCREMENT,
  `change_type`            enum('insert','update','delete') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `history_datetime`       datetime(6) NOT NULL COMMENT 'UTC',
  `history_datetime_epoch` bigint NOT NULL,
  `audit_event_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'From @pqca_audit_event_id when set',
  `profile_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `algorithm_id` varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `enabled` boolean NOT NULL,
  `reason` varchar(500) DEFAULT NULL,
  `last_updated_datetime` datetime(6) NOT NULL,
  `last_updated_datetime_epoch` bigint NOT NULL,
  `last_updated_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  PRIMARY KEY (`history_seq`),
  KEY `idx_crypto_policy_profile_algorithm_settings_entity` (`profile_id`, `algorithm_id`, `history_seq`)
) ENGINE=InnoDB COMMENT='Append-only snapshots of crypto_policy_profile_algorithm_settings';

DELIMITER //
CREATE TRIGGER `trg_crypto_policy_profile_algorithm_settings_h_ins` AFTER INSERT ON `crypto_policy_profile_algorithm_settings` FOR EACH ROW
BEGIN
  INSERT INTO `crypto_policy_profile_algorithm_settings_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `profile_id`, `algorithm_id`, `enabled`, `reason`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)
  VALUES ('insert', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, NEW.`profile_id`, NEW.`algorithm_id`, NEW.`enabled`, NEW.`reason`, NEW.`last_updated_datetime`, NEW.`last_updated_datetime_epoch`, NEW.`last_updated_by_sm_memb_id`);
END//
CREATE TRIGGER `trg_crypto_policy_profile_algorithm_settings_h_upd` AFTER UPDATE ON `crypto_policy_profile_algorithm_settings` FOR EACH ROW
BEGIN
  INSERT INTO `crypto_policy_profile_algorithm_settings_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `profile_id`, `algorithm_id`, `enabled`, `reason`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)
  VALUES ('update', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, NEW.`profile_id`, NEW.`algorithm_id`, NEW.`enabled`, NEW.`reason`, NEW.`last_updated_datetime`, NEW.`last_updated_datetime_epoch`, NEW.`last_updated_by_sm_memb_id`);
END//
CREATE TRIGGER `trg_crypto_policy_profile_algorithm_settings_h_del` AFTER DELETE ON `crypto_policy_profile_algorithm_settings` FOR EACH ROW
BEGIN
  INSERT INTO `crypto_policy_profile_algorithm_settings_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `profile_id`, `algorithm_id`, `enabled`, `reason`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)
  VALUES ('delete', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, OLD.`profile_id`, OLD.`algorithm_id`, OLD.`enabled`, OLD.`reason`, OLD.`last_updated_datetime`, OLD.`last_updated_datetime_epoch`, OLD.`last_updated_by_sm_memb_id`);
END//
CREATE TRIGGER `trg_crypto_policy_profile_algorithm_settings_no_upd` BEFORE UPDATE ON `crypto_policy_profile_algorithm_settings_history` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'crypto_policy_profile_algorithm_settings_history is append-only'; END//
CREATE TRIGGER `trg_crypto_policy_profile_algorithm_settings_no_del` BEFORE DELETE ON `crypto_policy_profile_algorithm_settings_history` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'crypto_policy_profile_algorithm_settings_history is append-only'; END//
DELIMITER ;


-- -----------------------------------------------------------------------------
-- crypto_transition_actions_history
-- -----------------------------------------------------------------------------
CREATE TABLE `crypto_transition_actions_history` (
  `history_seq`            bigint UNSIGNED NOT NULL AUTO_INCREMENT,
  `change_type`            enum('insert','update','delete') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `history_datetime`       datetime(6) NOT NULL COMMENT 'UTC',
  `history_datetime_epoch` bigint NOT NULL,
  `audit_event_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'From @pqca_audit_event_id when set',
  `action_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `profile_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `key_label` varchar(200) DEFAULT NULL,
  `key_version` int UNSIGNED DEFAULT NULL,
  `finding_type` enum('algorithm_not_permitted','hybrid_required','milestone_due','requirement_due','non_endorsed_algorithm_enabled','validated_module_required','other') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `severity` enum('violation','non_conformance','advisory','watch') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `publication_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `rule_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `milestone_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `requirement_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `description` varchar(2000) NOT NULL,
  `proposed_change` varchar(2000) DEFAULT NULL,
  `external_due_date` date DEFAULT NULL,
  `internal_due_date` date DEFAULT NULL,
  `state` enum('proposed','approved','in_progress','done','dismissed') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'proposed',
  `state_reason` varchar(1000) DEFAULT NULL,
  `created_datetime` datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL,
  `created_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime` datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL,
  `last_updated_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  PRIMARY KEY (`history_seq`),
  KEY `idx_crypto_transition_actions_history_entity` (`action_id`, `history_seq`)
) ENGINE=InnoDB COMMENT='Append-only snapshots of crypto_transition_actions';

DELIMITER //
CREATE TRIGGER `trg_crypto_transition_actions_h_ins` AFTER INSERT ON `crypto_transition_actions` FOR EACH ROW
BEGIN
  INSERT INTO `crypto_transition_actions_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `action_id`, `profile_id`, `org_id`, `key_label`, `key_version`, `finding_type`, `severity`, `publication_id`, `rule_id`, `milestone_id`, `requirement_id`, `description`, `proposed_change`, `external_due_date`, `internal_due_date`, `state`, `state_reason`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)
  VALUES ('insert', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, NEW.`action_id`, NEW.`profile_id`, NEW.`org_id`, NEW.`key_label`, NEW.`key_version`, NEW.`finding_type`, NEW.`severity`, NEW.`publication_id`, NEW.`rule_id`, NEW.`milestone_id`, NEW.`requirement_id`, NEW.`description`, NEW.`proposed_change`, NEW.`external_due_date`, NEW.`internal_due_date`, NEW.`state`, NEW.`state_reason`, NEW.`created_datetime`, NEW.`created_datetime_epoch`, NEW.`created_by_sm_memb_id`, NEW.`last_updated_datetime`, NEW.`last_updated_datetime_epoch`, NEW.`last_updated_by_sm_memb_id`);
END//
CREATE TRIGGER `trg_crypto_transition_actions_h_upd` AFTER UPDATE ON `crypto_transition_actions` FOR EACH ROW
BEGIN
  INSERT INTO `crypto_transition_actions_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `action_id`, `profile_id`, `org_id`, `key_label`, `key_version`, `finding_type`, `severity`, `publication_id`, `rule_id`, `milestone_id`, `requirement_id`, `description`, `proposed_change`, `external_due_date`, `internal_due_date`, `state`, `state_reason`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)
  VALUES ('update', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, NEW.`action_id`, NEW.`profile_id`, NEW.`org_id`, NEW.`key_label`, NEW.`key_version`, NEW.`finding_type`, NEW.`severity`, NEW.`publication_id`, NEW.`rule_id`, NEW.`milestone_id`, NEW.`requirement_id`, NEW.`description`, NEW.`proposed_change`, NEW.`external_due_date`, NEW.`internal_due_date`, NEW.`state`, NEW.`state_reason`, NEW.`created_datetime`, NEW.`created_datetime_epoch`, NEW.`created_by_sm_memb_id`, NEW.`last_updated_datetime`, NEW.`last_updated_datetime_epoch`, NEW.`last_updated_by_sm_memb_id`);
END//
CREATE TRIGGER `trg_crypto_transition_actions_h_del` AFTER DELETE ON `crypto_transition_actions` FOR EACH ROW
BEGIN
  INSERT INTO `crypto_transition_actions_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `action_id`, `profile_id`, `org_id`, `key_label`, `key_version`, `finding_type`, `severity`, `publication_id`, `rule_id`, `milestone_id`, `requirement_id`, `description`, `proposed_change`, `external_due_date`, `internal_due_date`, `state`, `state_reason`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)
  VALUES ('delete', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, OLD.`action_id`, OLD.`profile_id`, OLD.`org_id`, OLD.`key_label`, OLD.`key_version`, OLD.`finding_type`, OLD.`severity`, OLD.`publication_id`, OLD.`rule_id`, OLD.`milestone_id`, OLD.`requirement_id`, OLD.`description`, OLD.`proposed_change`, OLD.`external_due_date`, OLD.`internal_due_date`, OLD.`state`, OLD.`state_reason`, OLD.`created_datetime`, OLD.`created_datetime_epoch`, OLD.`created_by_sm_memb_id`, OLD.`last_updated_datetime`, OLD.`last_updated_datetime_epoch`, OLD.`last_updated_by_sm_memb_id`);
END//
CREATE TRIGGER `trg_crypto_transition_actions_history_no_upd` BEFORE UPDATE ON `crypto_transition_actions_history` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'crypto_transition_actions_history is append-only'; END//
CREATE TRIGGER `trg_crypto_transition_actions_history_no_del` BEFORE DELETE ON `crypto_transition_actions_history` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'crypto_transition_actions_history is append-only'; END//
DELIMITER ;


-- -----------------------------------------------------------------------------
-- field_crypto_policies_history
-- -----------------------------------------------------------------------------
CREATE TABLE `field_crypto_policies_history` (
  `history_seq`            bigint UNSIGNED NOT NULL AUTO_INCREMENT,
  `change_type`            enum('insert','update','delete') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `history_datetime`       datetime(6) NOT NULL COMMENT 'UTC',
  `history_datetime_epoch` bigint NOT NULL,
  `audit_event_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'From @pqca_audit_event_id when set',
  `field_policy_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `service_name` varchar(100) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `table_name` varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `column_name` varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `classification` enum('not_sensitive','sensitive','sensitive_searchable','sensitive_low_cardinality') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `key_label` varchar(200) DEFAULT NULL,
  `key_scope` enum('purpose','data_subject') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'purpose',
  `blind_index_mode` enum('none','standalone','compound') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'none',
  `compound_bi_columns_json` json DEFAULT NULL,
  `normalization_rule` varchar(64) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `storage_binding` enum('inline','sidecar') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'inline',
  `status` enum('active','retired') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'active',
  `created_datetime` datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL,
  `created_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime` datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL,
  `last_updated_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  PRIMARY KEY (`history_seq`),
  KEY `idx_field_crypto_policies_history_entity` (`field_policy_id`, `history_seq`)
) ENGINE=InnoDB COMMENT='Append-only snapshots of field_crypto_policies';

DELIMITER //
CREATE TRIGGER `trg_field_crypto_policies_h_ins` AFTER INSERT ON `field_crypto_policies` FOR EACH ROW
BEGIN
  INSERT INTO `field_crypto_policies_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `field_policy_id`, `service_name`, `table_name`, `column_name`, `classification`, `key_label`, `key_scope`, `blind_index_mode`, `compound_bi_columns_json`, `normalization_rule`, `storage_binding`, `status`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)
  VALUES ('insert', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, NEW.`field_policy_id`, NEW.`service_name`, NEW.`table_name`, NEW.`column_name`, NEW.`classification`, NEW.`key_label`, NEW.`key_scope`, NEW.`blind_index_mode`, NEW.`compound_bi_columns_json`, NEW.`normalization_rule`, NEW.`storage_binding`, NEW.`status`, NEW.`created_datetime`, NEW.`created_datetime_epoch`, NEW.`created_by_sm_memb_id`, NEW.`last_updated_datetime`, NEW.`last_updated_datetime_epoch`, NEW.`last_updated_by_sm_memb_id`);
END//
CREATE TRIGGER `trg_field_crypto_policies_h_upd` AFTER UPDATE ON `field_crypto_policies` FOR EACH ROW
BEGIN
  INSERT INTO `field_crypto_policies_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `field_policy_id`, `service_name`, `table_name`, `column_name`, `classification`, `key_label`, `key_scope`, `blind_index_mode`, `compound_bi_columns_json`, `normalization_rule`, `storage_binding`, `status`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)
  VALUES ('update', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, NEW.`field_policy_id`, NEW.`service_name`, NEW.`table_name`, NEW.`column_name`, NEW.`classification`, NEW.`key_label`, NEW.`key_scope`, NEW.`blind_index_mode`, NEW.`compound_bi_columns_json`, NEW.`normalization_rule`, NEW.`storage_binding`, NEW.`status`, NEW.`created_datetime`, NEW.`created_datetime_epoch`, NEW.`created_by_sm_memb_id`, NEW.`last_updated_datetime`, NEW.`last_updated_datetime_epoch`, NEW.`last_updated_by_sm_memb_id`);
END//
CREATE TRIGGER `trg_field_crypto_policies_h_del` AFTER DELETE ON `field_crypto_policies` FOR EACH ROW
BEGIN
  INSERT INTO `field_crypto_policies_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `field_policy_id`, `service_name`, `table_name`, `column_name`, `classification`, `key_label`, `key_scope`, `blind_index_mode`, `compound_bi_columns_json`, `normalization_rule`, `storage_binding`, `status`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)
  VALUES ('delete', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, OLD.`field_policy_id`, OLD.`service_name`, OLD.`table_name`, OLD.`column_name`, OLD.`classification`, OLD.`key_label`, OLD.`key_scope`, OLD.`blind_index_mode`, OLD.`compound_bi_columns_json`, OLD.`normalization_rule`, OLD.`storage_binding`, OLD.`status`, OLD.`created_datetime`, OLD.`created_datetime_epoch`, OLD.`created_by_sm_memb_id`, OLD.`last_updated_datetime`, OLD.`last_updated_datetime_epoch`, OLD.`last_updated_by_sm_memb_id`);
END//
CREATE TRIGGER `trg_field_crypto_policies_history_no_upd` BEFORE UPDATE ON `field_crypto_policies_history` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'field_crypto_policies_history is append-only'; END//
CREATE TRIGGER `trg_field_crypto_policies_history_no_del` BEFORE DELETE ON `field_crypto_policies_history` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'field_crypto_policies_history is append-only'; END//
DELIMITER ;


-- -----------------------------------------------------------------------------
-- wire_channel_policies_history
-- -----------------------------------------------------------------------------
CREATE TABLE `wire_channel_policies_history` (
  `history_seq`            bigint UNSIGNED NOT NULL AUTO_INCREMENT,
  `change_type`            enum('insert','update','delete') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `history_datetime`       datetime(6) NOT NULL COMMENT 'UTC',
  `history_datetime_epoch` bigint NOT NULL,
  `audit_event_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'From @pqca_audit_event_id when set',
  `wire_policy_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `counterparty_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `channel` enum('b2b','ws','wt','webhook') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `direction` enum('inbound','outbound','both') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `envelope_required` boolean NOT NULL DEFAULT 1,
  `signer_key_label` varchar(200) NOT NULL,
  `recipient_key_label` varchar(200) NOT NULL,
  `replay_window_seconds` int UNSIGNED NOT NULL DEFAULT 300,
  `enabled` boolean NOT NULL DEFAULT 1,
  `created_datetime` datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL,
  `created_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime` datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL,
  `last_updated_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  PRIMARY KEY (`history_seq`),
  KEY `idx_wire_channel_policies_history_entity` (`wire_policy_id`, `history_seq`)
) ENGINE=InnoDB COMMENT='Append-only snapshots of wire_channel_policies';

DELIMITER //
CREATE TRIGGER `trg_wire_channel_policies_h_ins` AFTER INSERT ON `wire_channel_policies` FOR EACH ROW
BEGIN
  INSERT INTO `wire_channel_policies_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `wire_policy_id`, `org_id`, `counterparty_id`, `channel`, `direction`, `envelope_required`, `signer_key_label`, `recipient_key_label`, `replay_window_seconds`, `enabled`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)
  VALUES ('insert', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, NEW.`wire_policy_id`, NEW.`org_id`, NEW.`counterparty_id`, NEW.`channel`, NEW.`direction`, NEW.`envelope_required`, NEW.`signer_key_label`, NEW.`recipient_key_label`, NEW.`replay_window_seconds`, NEW.`enabled`, NEW.`created_datetime`, NEW.`created_datetime_epoch`, NEW.`created_by_sm_memb_id`, NEW.`last_updated_datetime`, NEW.`last_updated_datetime_epoch`, NEW.`last_updated_by_sm_memb_id`);
END//
CREATE TRIGGER `trg_wire_channel_policies_h_upd` AFTER UPDATE ON `wire_channel_policies` FOR EACH ROW
BEGIN
  INSERT INTO `wire_channel_policies_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `wire_policy_id`, `org_id`, `counterparty_id`, `channel`, `direction`, `envelope_required`, `signer_key_label`, `recipient_key_label`, `replay_window_seconds`, `enabled`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)
  VALUES ('update', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, NEW.`wire_policy_id`, NEW.`org_id`, NEW.`counterparty_id`, NEW.`channel`, NEW.`direction`, NEW.`envelope_required`, NEW.`signer_key_label`, NEW.`recipient_key_label`, NEW.`replay_window_seconds`, NEW.`enabled`, NEW.`created_datetime`, NEW.`created_datetime_epoch`, NEW.`created_by_sm_memb_id`, NEW.`last_updated_datetime`, NEW.`last_updated_datetime_epoch`, NEW.`last_updated_by_sm_memb_id`);
END//
CREATE TRIGGER `trg_wire_channel_policies_h_del` AFTER DELETE ON `wire_channel_policies` FOR EACH ROW
BEGIN
  INSERT INTO `wire_channel_policies_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `wire_policy_id`, `org_id`, `counterparty_id`, `channel`, `direction`, `envelope_required`, `signer_key_label`, `recipient_key_label`, `replay_window_seconds`, `enabled`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)
  VALUES ('delete', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, OLD.`wire_policy_id`, OLD.`org_id`, OLD.`counterparty_id`, OLD.`channel`, OLD.`direction`, OLD.`envelope_required`, OLD.`signer_key_label`, OLD.`recipient_key_label`, OLD.`replay_window_seconds`, OLD.`enabled`, OLD.`created_datetime`, OLD.`created_datetime_epoch`, OLD.`created_by_sm_memb_id`, OLD.`last_updated_datetime`, OLD.`last_updated_datetime_epoch`, OLD.`last_updated_by_sm_memb_id`);
END//
CREATE TRIGGER `trg_wire_channel_policies_history_no_upd` BEFORE UPDATE ON `wire_channel_policies_history` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'wire_channel_policies_history is append-only'; END//
CREATE TRIGGER `trg_wire_channel_policies_history_no_del` BEFORE DELETE ON `wire_channel_policies_history` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'wire_channel_policies_history is append-only'; END//
DELIMITER ;


-- -----------------------------------------------------------------------------
-- rotation_jobs_history
-- -----------------------------------------------------------------------------
CREATE TABLE `rotation_jobs_history` (
  `history_seq`            bigint UNSIGNED NOT NULL AUTO_INCREMENT,
  `change_type`            enum('insert','update','delete') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `history_datetime`       datetime(6) NOT NULL COMMENT 'UTC',
  `history_datetime_epoch` bigint NOT NULL,
  `audit_event_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'From @pqca_audit_event_id when set',
  `rotation_job_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `key_label` varchar(200) NOT NULL,
  `from_key_version` int UNSIGNED NOT NULL,
  `to_key_version` int UNSIGNED NOT NULL,
  `state` enum('planned','approved','running','validating','ready_for_cutover','cut_over','failed','cancelled') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'planned',
  `source_replica_ref` varchar(500) NOT NULL,
  `target_database_ref` varchar(500) NOT NULL,
  `transition_action_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `cutover_window_start` datetime(6) DEFAULT NULL,
  `cutover_window_end` datetime(6) DEFAULT NULL,
  `triggered_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `approved_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `started_datetime` datetime(6) DEFAULT NULL,
  `finished_datetime` datetime(6) DEFAULT NULL,
  `notes` varchar(2000) DEFAULT NULL,
  `created_datetime` datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL,
  `last_updated_datetime` datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL,
  PRIMARY KEY (`history_seq`),
  KEY `idx_rotation_jobs_history_entity` (`rotation_job_id`, `history_seq`)
) ENGINE=InnoDB COMMENT='Append-only snapshots of rotation_jobs';

DELIMITER //
CREATE TRIGGER `trg_rotation_jobs_h_ins` AFTER INSERT ON `rotation_jobs` FOR EACH ROW
BEGIN
  INSERT INTO `rotation_jobs_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `rotation_job_id`, `org_id`, `key_label`, `from_key_version`, `to_key_version`, `state`, `source_replica_ref`, `target_database_ref`, `transition_action_id`, `cutover_window_start`, `cutover_window_end`, `triggered_by_sm_memb_id`, `approved_by_sm_memb_id`, `started_datetime`, `finished_datetime`, `notes`, `created_datetime`, `created_datetime_epoch`, `last_updated_datetime`, `last_updated_datetime_epoch`)
  VALUES ('insert', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, NEW.`rotation_job_id`, NEW.`org_id`, NEW.`key_label`, NEW.`from_key_version`, NEW.`to_key_version`, NEW.`state`, NEW.`source_replica_ref`, NEW.`target_database_ref`, NEW.`transition_action_id`, NEW.`cutover_window_start`, NEW.`cutover_window_end`, NEW.`triggered_by_sm_memb_id`, NEW.`approved_by_sm_memb_id`, NEW.`started_datetime`, NEW.`finished_datetime`, NEW.`notes`, NEW.`created_datetime`, NEW.`created_datetime_epoch`, NEW.`last_updated_datetime`, NEW.`last_updated_datetime_epoch`);
END//
CREATE TRIGGER `trg_rotation_jobs_h_upd` AFTER UPDATE ON `rotation_jobs` FOR EACH ROW
BEGIN
  INSERT INTO `rotation_jobs_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `rotation_job_id`, `org_id`, `key_label`, `from_key_version`, `to_key_version`, `state`, `source_replica_ref`, `target_database_ref`, `transition_action_id`, `cutover_window_start`, `cutover_window_end`, `triggered_by_sm_memb_id`, `approved_by_sm_memb_id`, `started_datetime`, `finished_datetime`, `notes`, `created_datetime`, `created_datetime_epoch`, `last_updated_datetime`, `last_updated_datetime_epoch`)
  VALUES ('update', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, NEW.`rotation_job_id`, NEW.`org_id`, NEW.`key_label`, NEW.`from_key_version`, NEW.`to_key_version`, NEW.`state`, NEW.`source_replica_ref`, NEW.`target_database_ref`, NEW.`transition_action_id`, NEW.`cutover_window_start`, NEW.`cutover_window_end`, NEW.`triggered_by_sm_memb_id`, NEW.`approved_by_sm_memb_id`, NEW.`started_datetime`, NEW.`finished_datetime`, NEW.`notes`, NEW.`created_datetime`, NEW.`created_datetime_epoch`, NEW.`last_updated_datetime`, NEW.`last_updated_datetime_epoch`);
END//
CREATE TRIGGER `trg_rotation_jobs_h_del` AFTER DELETE ON `rotation_jobs` FOR EACH ROW
BEGIN
  INSERT INTO `rotation_jobs_history` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, `rotation_job_id`, `org_id`, `key_label`, `from_key_version`, `to_key_version`, `state`, `source_replica_ref`, `target_database_ref`, `transition_action_id`, `cutover_window_start`, `cutover_window_end`, `triggered_by_sm_memb_id`, `approved_by_sm_memb_id`, `started_datetime`, `finished_datetime`, `notes`, `created_datetime`, `created_datetime_epoch`, `last_updated_datetime`, `last_updated_datetime_epoch`)
  VALUES ('delete', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, OLD.`rotation_job_id`, OLD.`org_id`, OLD.`key_label`, OLD.`from_key_version`, OLD.`to_key_version`, OLD.`state`, OLD.`source_replica_ref`, OLD.`target_database_ref`, OLD.`transition_action_id`, OLD.`cutover_window_start`, OLD.`cutover_window_end`, OLD.`triggered_by_sm_memb_id`, OLD.`approved_by_sm_memb_id`, OLD.`started_datetime`, OLD.`finished_datetime`, OLD.`notes`, OLD.`created_datetime`, OLD.`created_datetime_epoch`, OLD.`last_updated_datetime`, OLD.`last_updated_datetime_epoch`);
END//
CREATE TRIGGER `trg_rotation_jobs_history_no_upd` BEFORE UPDATE ON `rotation_jobs_history` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'rotation_jobs_history is append-only'; END//
CREATE TRIGGER `trg_rotation_jobs_history_no_del` BEFORE DELETE ON `rotation_jobs_history` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'rotation_jobs_history is append-only'; END//
DELIMITER ;
