-- =============================================================================
-- PQC Agility — Reference MySQL Schema (Blueprint v8.2)
-- 01: Cryptographic metadata store core
--     algorithm registry, counterparties, three key metadata tables (encryption/KEM,
--     signature/MAC, blind index), key lifecycle audit log
-- Target: MySQL 8.4 LTS (minimum 8.0.16 for CHECK constraints)
-- =============================================================================
-- Conventions
--   * Identifiers are UUIDv7/UUIDv8 generated in the application, stored as lowercase CHAR(36).
--   * Audit columns: *_datetime (DATETIME(6), UTC) + *_datetime_epoch (milliseconds) + *_by_sm_memb_id.
--   * Algorithm columns reference crypto_algorithm_registry(algorithm_id); values outside the
--     registry are rejected by foreign keys.
--   * Production tables hold NO secret key material. Key material lives in a secrets store
--     (AWS Secrets Manager, HashiCorp Vault, or another ISecretKeyStore adapter); rows hold
--     only references and public-key fingerprints. Dev/test key material: see 06_dev_only.sql.
--   * org_id IS NULL denotes a shared application-scope key. Because MySQL treats NULLs as
--     distinct in UNIQUE indexes, the provisioning layer validates (key_label, key_version)
--     uniqueness for org_id IS NULL in application logic.
-- =============================================================================

CREATE DATABASE IF NOT EXISTS `security_keys`
  DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci;
USE `security_keys`;

-- -----------------------------------------------------------------------------
-- 1. Algorithm registry (Blueprint Section 7.2, 7.3)
--    Authority-neutral list of every algorithm and hybrid combination the library
--    supports. Shipped as library data (see 05_seed_algorithm_registry.sql).
-- -----------------------------------------------------------------------------
CREATE TABLE `crypto_algorithm_registry` (
  `algorithm_id`            varchar(64)  CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'e.g., AES-256-CTR, ML-KEM-768, MLDSA65-Ed25519-SHA512',
  `algorithm_type`          enum('cipher','kem','signature','mac','kdf','hash','key_wrap') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `pqc_mode`                enum('symmetric','classical','pure_pqc','hybrid') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `display_name`            varchar(200) NOT NULL,
  `standard_reference`      varchar(200) NOT NULL COMMENT 'e.g., FIPS 203; RFC 10073; SP 800-38A',
  `nist_security_category`  tinyint UNSIGNED DEFAULT NULL COMMENT '1-5 per NIST PQC categories; NULL for classical-only',
  `key_bytes`               smallint UNSIGNED DEFAULT NULL COMMENT 'Symmetric key length',
  `public_key_bytes`        smallint UNSIGNED DEFAULT NULL,
  `ciphertext_bytes`        smallint UNSIGNED DEFAULT NULL COMMENT 'KEM ciphertext length',
  `shared_secret_bytes`     smallint UNSIGNED DEFAULT NULL,
  `signature_bytes`         smallint UNSIGNED DEFAULT NULL COMMENT 'Fixed signature length; NULL if variable',
  `signature_max_bytes`     smallint UNSIGNED DEFAULT NULL COMMENT 'Upper bound when variable (e.g., ECDSA DER)',
  `iv_bytes`                tinyint UNSIGNED DEFAULT NULL,
  `output_bytes`            smallint UNSIGNED DEFAULT NULL COMMENT 'MAC / hash / KDF output length',
  `components_json`         json DEFAULT NULL COMMENT 'Hybrid/composite components in their fixed order',
  `combiner`                varchar(200) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'e.g., KEM_DEK:v1 (HKDF-SHA-256); RFC 10073',
  `composite_label`         varchar(100) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'RFC 10073 Label, e.g., COMPSIG-MLDSA65-Ed25519-SHA512',
  `required_capability`     varchar(200) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Capability token checked at startup',
  `selectable_standalone`   boolean NOT NULL DEFAULT 1 COMMENT '0 = only usable as a component of a hybrid/composite (e.g., X25519, Ed448)',
  `legacy_verify_only`      boolean NOT NULL DEFAULT 0 COMMENT '1 = classical algorithm kept only to verify/decrypt data created before migration',
  `registry_status`         enum('supported','candidate','withdrawn') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'supported',
  `added_in_library_version` varchar(20) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `notes`                   varchar(1000) DEFAULT NULL,
  PRIMARY KEY (`algorithm_id`),
  KEY `idx_car_type_mode` (`algorithm_type`, `pqc_mode`),
  CONSTRAINT `chk_car_category` CHECK (`nist_security_category` IS NULL OR `nist_security_category` BETWEEN 1 AND 5)
) ENGINE=InnoDB COMMENT='Authority-neutral algorithm registry (library data)';

-- -----------------------------------------------------------------------------
-- 2. Counterparties (partners) for B2B and wire channels (Section 8.2, 9.5)
-- -----------------------------------------------------------------------------
CREATE TABLE `counterparties` (
  `counterparty_id`             char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id`                      char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'Tenant that holds this relationship; NULL = application scope',
  `display_name`                varchar(300) NOT NULL,
  `external_ref`                varchar(200) DEFAULT NULL COMMENT 'Partner identifier in external systems',
  `status`                      enum('active','suspended','offboarded') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'active',
  `created_datetime`            datetime(6) NOT NULL,
  `created_datetime_epoch`      bigint NOT NULL,
  `created_by_sm_memb_id`       char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime`       datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL,
  `last_updated_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  PRIMARY KEY (`counterparty_id`),
  KEY `idx_cp_org` (`org_id`, `status`)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- Key tables hold CURRENT STATE and are updated in place; full history is kept in the
-- <table>_history tables (09_history.sql). valid_to_date_time is NULL while a key version is
-- usable (active, verify_decrypt_only) and is set when it is retired (compromised_revoked,
-- disabled, destroyed).
-- -----------------------------------------------------------------------------
-- 3. Encryption & key-encapsulation key metadata (Section 8.2, 9.2)
--    Mode A: kem_algorithm IS NULL  -> secret_key_ref is the per-purpose symmetric key.
--    Mode B: kem_algorithm NOT NULL -> public_key_ref is the encapsulation key;
--            secret_key_ref is the decapsulation key (self keys only).
--    kem_mode / pqc_mode are derived from the registry entry, not stored.
--    Hybrid keys are one structured secret per reference, components in registry order.
-- -----------------------------------------------------------------------------
CREATE TABLE `message_encryption_keys` (
  `mek_id`                      char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id`                      char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'NULL for shared application-scope keys',
  `key_label`                   varchar(200) NOT NULL,
  `key_version`                 int UNSIGNED NOT NULL COMMENT 'Lock-step with message_digital_signature_keys and message_blind_index_keys for the same key_label (self keys)',
  `metadata_schema_version`     smallint UNSIGNED NOT NULL DEFAULT 2,
  `key_owner`                   enum('self','counterparty') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'self',
  `counterparty_id`             char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `encryption_algorithm`        varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `kem_algorithm`               varchar(64) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `output_encoding`             enum('BASE64','HEX') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'BASE64',
  `secret_store_provider`       varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'ISecretKeyStore adapter id, e.g., aws_secrets_manager, hashicorp_vault',
  `secret_store_hosting`        enum('self_hosted','third_party_managed','third_party_hosted_self_managed_keys') CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `secret_key_ref`              varchar(2048) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'Symmetric key (Mode A) or decapsulation key (Mode B); never set for counterparty keys',
  `public_key_ref`              varchar(2048) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'KEM encapsulation (public) key',
  `public_key_fingerprint`      char(64) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'Hex SHA-256 of the public key; checked on every fetch',
  `certificate_ref`             varchar(2048) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `algorithm_metadata_json`     json DEFAULT NULL,
  `valid_from_date_time`        datetime(6) NOT NULL,
  `valid_to_date_time`          datetime(6) DEFAULT NULL,
  `created_datetime`            datetime(6) NOT NULL,
  `created_datetime_epoch`      bigint NOT NULL,
  `created_by_sm_memb_id`       char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime`       datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL,
  `last_updated_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `is_active_status`            enum('active','verify_decrypt_only','compromised_revoked','disabled','destroyed') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'active' COMMENT 'destroyed only from disabled, only when allow_key_destruction is enabled',
  PRIMARY KEY (`mek_id`),
  UNIQUE KEY `uk_mek_org_label_version` (`org_id`, `key_label`, `key_version`),
  KEY `idx_mek_label_status` (`key_label`, `is_active_status`),
  KEY `idx_mek_counterparty` (`key_owner`, `counterparty_id`),
  KEY `idx_mek_valid` (`valid_from_date_time`, `valid_to_date_time`),
  CONSTRAINT `fk_mek_enc_alg` FOREIGN KEY (`encryption_algorithm`) REFERENCES `crypto_algorithm_registry` (`algorithm_id`),
  CONSTRAINT `fk_mek_kem_alg` FOREIGN KEY (`kem_algorithm`) REFERENCES `crypto_algorithm_registry` (`algorithm_id`),
  CONSTRAINT `fk_mek_counterparty` FOREIGN KEY (`counterparty_id`) REFERENCES `counterparties` (`counterparty_id`),
  CONSTRAINT `chk_mek_owner` CHECK ((`key_owner` = 'self' AND `counterparty_id` IS NULL) OR (`key_owner` = 'counterparty' AND `counterparty_id` IS NOT NULL)),
  CONSTRAINT `chk_mek_counterparty_public_only` CHECK (`key_owner` = 'self' OR (`secret_key_ref` IS NULL AND `kem_algorithm` IS NOT NULL AND `public_key_ref` IS NOT NULL)),
  CONSTRAINT `chk_mek_mode_a` CHECK (`kem_algorithm` IS NOT NULL OR `secret_key_ref` IS NOT NULL),
  CONSTRAINT `chk_mek_mode_b` CHECK (`kem_algorithm` IS NULL OR (`public_key_ref` IS NOT NULL AND `public_key_fingerprint` IS NOT NULL)),
  CONSTRAINT `chk_mek_validity` CHECK ((`is_active_status` IN ('active','verify_decrypt_only') AND `valid_to_date_time` IS NULL) OR (`is_active_status` IN ('compromised_revoked','disabled','destroyed') AND `valid_to_date_time` IS NOT NULL AND `valid_to_date_time` >= `valid_from_date_time`)),
  CONSTRAINT `chk_mek_version` CHECK (`key_version` >= 1)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- 4. Signature / MAC (*_ds) key metadata (Section 8.2, 9.2)
-- -----------------------------------------------------------------------------
CREATE TABLE `message_digital_signature_keys` (
  `mdsk_id`                     char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id`                      char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `key_label`                   varchar(200) NOT NULL,
  `key_version`                 int UNSIGNED NOT NULL,
  `metadata_schema_version`     smallint UNSIGNED NOT NULL DEFAULT 2,
  `key_owner`                   enum('self','counterparty') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'self',
  `counterparty_id`             char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `ds_algorithm`                varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `ds_output_encoding`          enum('BASE64','HEX') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'BASE64',
  `secret_store_provider`       varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `secret_store_hosting`        enum('self_hosted','third_party_managed','third_party_hosted_self_managed_keys') CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `signing_key_ref`             varchar(2048) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'Private signing key or HMAC secret; never set for counterparty keys',
  `verification_key_ref`        varchar(2048) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'Public verification key; NULL for HMAC',
  `public_key_fingerprint`      char(64) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `certificate_ref`             varchar(2048) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `algorithm_metadata_json`     json DEFAULT NULL,
  `valid_from_date_time`        datetime(6) NOT NULL,
  `valid_to_date_time`          datetime(6) DEFAULT NULL,
  `created_datetime`            datetime(6) NOT NULL,
  `created_datetime_epoch`      bigint NOT NULL,
  `created_by_sm_memb_id`       char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime`       datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL,
  `last_updated_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `is_active_status`            enum('active','verify_decrypt_only','compromised_revoked','disabled','destroyed') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'active',
  PRIMARY KEY (`mdsk_id`),
  UNIQUE KEY `uk_mdsk_org_label_version` (`org_id`, `key_label`, `key_version`),
  KEY `idx_mdsk_label_status` (`key_label`, `is_active_status`),
  KEY `idx_mdsk_counterparty` (`key_owner`, `counterparty_id`),
  KEY `idx_mdsk_valid` (`valid_from_date_time`, `valid_to_date_time`),
  CONSTRAINT `fk_mdsk_ds_alg` FOREIGN KEY (`ds_algorithm`) REFERENCES `crypto_algorithm_registry` (`algorithm_id`),
  CONSTRAINT `fk_mdsk_counterparty` FOREIGN KEY (`counterparty_id`) REFERENCES `counterparties` (`counterparty_id`),
  CONSTRAINT `chk_mdsk_owner` CHECK ((`key_owner` = 'self' AND `counterparty_id` IS NULL) OR (`key_owner` = 'counterparty' AND `counterparty_id` IS NOT NULL)),
  CONSTRAINT `chk_mdsk_counterparty_public_only` CHECK (`key_owner` = 'self' OR (`signing_key_ref` IS NULL AND `verification_key_ref` IS NOT NULL AND `public_key_fingerprint` IS NOT NULL)),
  CONSTRAINT `chk_mdsk_self_signing` CHECK (`key_owner` = 'counterparty' OR `signing_key_ref` IS NOT NULL),
  CONSTRAINT `chk_mdsk_validity` CHECK ((`is_active_status` IN ('active','verify_decrypt_only') AND `valid_to_date_time` IS NULL) OR (`is_active_status` IN ('compromised_revoked','disabled','destroyed') AND `valid_to_date_time` IS NOT NULL AND `valid_to_date_time` >= `valid_from_date_time`)),
  CONSTRAINT `chk_mdsk_version` CHECK (`key_version` >= 1)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- 5. Blind-index (*_bi) key metadata (Section 8.2, 8.4, 9.3)
--    Separate key material for searchable encryption. Self keys only: counterparties never
--    receive blind-index keys. Rows exist only for key labels that protect searchable fields.
--    key_version is lock-step with the other key tables for the same key_label.
-- -----------------------------------------------------------------------------
CREATE TABLE `message_blind_index_keys` (
  `mbik_id`                     char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id`                      char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `key_label`                   varchar(200) NOT NULL,
  `key_version`                 int UNSIGNED NOT NULL,
  `metadata_schema_version`     smallint UNSIGNED NOT NULL DEFAULT 2,
  `blind_index_algorithm`       varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `bi_output_encoding`          enum('BASE64','HEX') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'BASE64',
  `secret_store_provider`       varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `secret_store_hosting`        enum('self_hosted','third_party_managed','third_party_hosted_self_managed_keys') CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `bi_key_ref`                  varchar(2048) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Blind-index MAC key in the secrets store',
  `algorithm_metadata_json`     json DEFAULT NULL,
  `valid_from_date_time`        datetime(6) NOT NULL,
  `valid_to_date_time`          datetime(6) DEFAULT NULL,
  `created_datetime`            datetime(6) NOT NULL,
  `created_datetime_epoch`      bigint NOT NULL,
  `created_by_sm_memb_id`       char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime`       datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL,
  `last_updated_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `is_active_status`            enum('active','verify_decrypt_only','compromised_revoked','disabled','destroyed') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'active',
  PRIMARY KEY (`mbik_id`),
  UNIQUE KEY `uk_mbik_org_label_version` (`org_id`, `key_label`, `key_version`),
  KEY `idx_mbik_label_status` (`key_label`, `is_active_status`),
  CONSTRAINT `fk_mbik_bi_alg` FOREIGN KEY (`blind_index_algorithm`) REFERENCES `crypto_algorithm_registry` (`algorithm_id`),
  CONSTRAINT `chk_mbik_validity` CHECK ((`is_active_status` IN ('active','verify_decrypt_only') AND `valid_to_date_time` IS NULL) OR (`is_active_status` IN ('compromised_revoked','disabled','destroyed') AND `valid_to_date_time` IS NOT NULL AND `valid_to_date_time` >= `valid_from_date_time`)),
  CONSTRAINT `chk_mbik_version` CHECK (`key_version` >= 1)
) ENGINE=InnoDB COMMENT='The library also checks that blind_index_algorithm is a registry entry of type mac';

-- -----------------------------------------------------------------------------
-- 6. Key lifecycle audit log — append-only, hash-chained (Section 8.2, threat model 3.3)
--    row_hash = SHA-256(prev_row_hash || canonical AUDIT_EVENT:v1 encoding of the event).
--    The chain makes modification of past events detectable; anchoring the chain head
--    externally (signed checkpoints or a tamper-evident store) is recommended.
-- -----------------------------------------------------------------------------
CREATE TABLE `key_lifecycle_audit_log` (
  `audit_seq`              bigint UNSIGNED NOT NULL AUTO_INCREMENT,
  `audit_event_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `event_type`             varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'e.g., key_version_added, status_changed, key_destroyed, counterparty_key_imported, profile_changed, data_pack_imported, rotation_cut_over',
  `org_id`                 char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `key_label`              varchar(200) DEFAULT NULL,
  `key_version`            int UNSIGNED DEFAULT NULL,
  `target_table`           varchar(64) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `target_id`              char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `old_value`              varchar(200) DEFAULT NULL,
  `new_value`              varchar(200) DEFAULT NULL,
  `request_ref`            varchar(200) DEFAULT NULL COMMENT 'Change ticket / approval reference',
  `details_json`           json DEFAULT NULL COMMENT 'Never contains key material or personal data',
  `actor_sm_memb_id`       char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `event_datetime`         datetime(6) NOT NULL,
  `event_datetime_epoch`   bigint NOT NULL,
  `prev_row_hash`          char(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT '64 zeros for the first row',
  `row_hash`               char(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  PRIMARY KEY (`audit_seq`),
  UNIQUE KEY `uk_klal_event` (`audit_event_id`),
  UNIQUE KEY `uk_klal_row_hash` (`row_hash`),
  KEY `idx_klal_key` (`key_label`, `key_version`),
  KEY `idx_klal_time` (`event_datetime`)
) ENGINE=InnoDB COMMENT='Append-only; UPDATE and DELETE are rejected by triggers';

DELIMITER //
CREATE TRIGGER `trg_klal_no_update` BEFORE UPDATE ON `key_lifecycle_audit_log` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'key_lifecycle_audit_log is append-only'; END//
CREATE TRIGGER `trg_klal_no_delete` BEFORE DELETE ON `key_lifecycle_audit_log` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'key_lifecycle_audit_log is append-only'; END//
DELIMITER ;
