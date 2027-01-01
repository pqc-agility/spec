-- =============================================================================
-- PQC Agility — Reference MySQL Schema (Blueprint v8.2)
-- 01: Cryptographic metadata store core
--     algorithm registry, counterparties, three key metadata tables (encryption/KEM,
--     signature/MAC, blind index), key lifecycle audit log and its chain head
-- Target: MySQL 8.4 LTS (minimum 8.0.16 for CHECK constraints)
-- =============================================================================
-- Conventions (see README.md for the full collation and porting guide)
--   * Identifiers are UUIDs generated outside the database: UUIDv7 for every identifier the
--     library creates (IIdGenerator port), any canonical UUID for those the application
--     supplies. Stored as lowercase CHAR(36) CHARACTER SET ascii COLLATE ascii_bin, readable
--     in consoles and logs. The database never generates identifiers.
--   * Collations: ascii_bin for UUIDs, codes, identifiers that enter signed inputs (key_label,
--     service/table/column names), and encoded cryptographic values; utf8mb4_0900_ai_ci for
--     human-readable text (the default of every table).
--   * Audit columns: *_datetime (DATETIME(6), UTC) + *_datetime_epoch (microseconds, the same instant) + *_by_sm_memb_id.
--   * Current-state tables carry record_version (1 on insert, +1 per change). The provisioning
--     layer writes a full snapshot to the matching *_history table (08_history.sql) in the same
--     transaction. No triggers are used; append-only behaviour is enforced through grants.
--   * Production tables hold NO secret key material, only secrets-store references and
--     public-key fingerprints. Dev/test key material: see 06_dev_only.sql.
--   * org_id IS NULL denotes a shared application-scope key. Because MySQL treats NULLs as
--     distinct in UNIQUE indexes, the provisioning layer validates (key_label, key_version)
--     uniqueness for org_id IS NULL in application logic. Look up with `org_id <=> ?`.
-- =============================================================================

CREATE DATABASE IF NOT EXISTS `security_keys`
  DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE `security_keys`;

-- -----------------------------------------------------------------------------
-- 0. Schema versions
--    One row: the schema series this database was created from. A library of series 0.2
--    opens only a database created from the 0.2 schema and refuses any other at startup, with
--    one message (0.2.0 started afresh: times in microseconds, a new database). Additive
--    changes within a series come with upgrade scripts and keep the series.
-- -----------------------------------------------------------------------------
CREATE TABLE `schema_versions` (
  `schema_version_id`        char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `schema_series`            varchar(16) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'The library series whose schema created this database, e.g. 0.2',
  `created_datetime`         datetime(6) NOT NULL COMMENT 'UTC',
  PRIMARY KEY (`schema_version_id`),
  UNIQUE KEY `uq_schema_versions_series` (`schema_series`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='One row: the schema series of this database, checked by the library at startup';

INSERT INTO `schema_versions` (`schema_version_id`, `schema_series`, `created_datetime`)
VALUES ('019b7a2e-5c00-7000-8000-00000000a002', '0.2', UTC_TIMESTAMP(6));

-- -----------------------------------------------------------------------------
-- 1. Algorithm registry (Blueprint Section 7.2, 7.3)
--    Shared reference data: algorithm_id values are fixed UUIDs shipped with the library
--    and identical in every installation. algorithm_name is immutable once released, because
--    it appears in canonical byte formats (KEM_DEK:v1, FILE_HEADER:v1); a naming change is a
--    new entry, and the old entry is withdrawn.
-- -----------------------------------------------------------------------------
CREATE TABLE `crypto_algorithm_registry` (
  `algorithm_id`             char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `algorithm_name`           varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Immutable, e.g., AES-256-CTR, ML-KEM-768, MLDSA65-Ed25519-SHA512',
  `algorithm_type`           enum('cipher','kem','signature','mac','kdf','hash','key_wrap') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `pqc_mode`                 enum('symmetric','classical','pure_pqc','hybrid') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `display_name`             varchar(200) NOT NULL,
  `standard_reference`       varchar(200) NOT NULL COMMENT 'e.g., FIPS 203; RFC 10073; SP 800-38A',
  `nist_security_category`   tinyint UNSIGNED DEFAULT NULL COMMENT 'NIST IR 8547 Tables 1-8 (1-5); hashes: collision category; NULL where NIST assigns none (classical, MAC, KDF, not NIST)',
  `key_bytes`                smallint UNSIGNED DEFAULT NULL,
  `public_key_bytes`         smallint UNSIGNED DEFAULT NULL,
  `ciphertext_bytes`         smallint UNSIGNED DEFAULT NULL COMMENT 'KEM ciphertext length',
  `shared_secret_bytes`      smallint UNSIGNED DEFAULT NULL,
  `signature_bytes`          smallint UNSIGNED DEFAULT NULL COMMENT 'Fixed signature length; NULL if variable',
  `signature_max_bytes`      smallint UNSIGNED DEFAULT NULL COMMENT 'Upper bound when variable (e.g., ECDSA DER)',
  `iv_bytes`                 tinyint UNSIGNED DEFAULT NULL,
  `output_bytes`             smallint UNSIGNED DEFAULT NULL COMMENT 'MAC / hash / KDF / key-wrap output length',
  `components_json`          json DEFAULT NULL COMMENT 'Hybrid/composite component algorithm_names in their fixed order',
  `combiner`                 varchar(200) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `composite_label`          varchar(100) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'RFC 10073 Label',
  `required_capability`      varchar(200) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Capability token checked at startup',
  `selectable_standalone`    boolean NOT NULL DEFAULT 1 COMMENT '0 = only usable as a component of a hybrid/composite',
  `legacy_verify_only`       boolean NOT NULL DEFAULT 0 COMMENT '1 = kept only to verify/decrypt data created before migration',
  `registry_status`          enum('supported','candidate','deprecated','withdrawn') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'supported' COMMENT 'Lifecycle: candidate -> supported -> deprecated (no new key versions in any role) -> withdrawn (removed in a later major release)',
  `added_in_library_version` varchar(20) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `notes`                    varchar(1000) DEFAULT NULL,
  PRIMARY KEY (`algorithm_id`),
  UNIQUE KEY `uk_car_name` (`algorithm_name`),
  KEY `idx_car_type_mode` (`algorithm_type`, `pqc_mode`),
  CONSTRAINT `chk_car_id` CHECK (REGEXP_LIKE(`algorithm_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c')),
  CONSTRAINT `chk_car_category` CHECK (`nist_security_category` IS NULL OR `nist_security_category` BETWEEN 1 AND 5)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='Authority-neutral algorithm registry (library data)';

-- -----------------------------------------------------------------------------
-- 2. Counterparties (partners) for B2B and wire channels (Section 8.2, 9.5)
-- -----------------------------------------------------------------------------
CREATE TABLE `counterparties` (
  `counterparty_id`             char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id`                      char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'Tenant that holds this relationship; NULL = application scope',
  `partner_org_id`              char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Organization identifier the partner uses as sender/receiver in WIRE:v1 envelopes',
  `display_name`                varchar(300) NOT NULL,
  `external_ref`                varchar(200) DEFAULT NULL,
  `status`                      enum('active','suspended','offboarded') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'active',
  `record_version`              int UNSIGNED NOT NULL DEFAULT 1,
  `created_datetime`            datetime(6) NOT NULL,
  `created_datetime_epoch`      bigint NOT NULL CHECK (`created_datetime_epoch` >= 100000000000000),
  `created_by_sm_memb_id`       char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime`       datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL CHECK (`last_updated_datetime_epoch` >= 100000000000000),
  `last_updated_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  PRIMARY KEY (`counterparty_id`),
  KEY `idx_cp_org` (`org_id`, `status`),
  UNIQUE KEY `uk_cp_partner` (`org_id`, `partner_org_id`),
  CONSTRAINT `chk_cp_partner` CHECK (REGEXP_LIKE(`partner_org_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c')),
  CONSTRAINT `chk_cp_ids` CHECK (REGEXP_LIKE(`counterparty_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c')
    AND (`org_id` IS NULL OR REGEXP_LIKE(`org_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c')))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- -----------------------------------------------------------------------------
-- Key tables hold CURRENT STATE, updated in place with a stable row identifier; snapshots go
-- to the *_history tables. There are no validity-period columns: the lifecycle is
-- is_active_status, and the time each state began is recorded in history.
-- Data references a key by its business key (org_id, key_label, key_version), never by row id.
-- key_label: lowercase ASCII identifier, exact (binary) comparison, because it enters signed inputs.
-- -----------------------------------------------------------------------------

-- -----------------------------------------------------------------------------
-- 3. Encryption & key-encapsulation key metadata (Section 8.2, 9.2)
--    Mode A: kem_algorithm_id IS NULL  -> secret_key_ref is the per-purpose symmetric key.
--    Mode B: kem_algorithm_id NOT NULL -> public_key_ref is the encapsulation key;
--            secret_key_ref is the decapsulation key (self keys only).
--    kem_mode / pqc_mode are derived from the registry entry, not stored.
-- -----------------------------------------------------------------------------
CREATE TABLE `message_encryption_keys` (
  `mek_id`                      char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id`                      char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `key_label`                   varchar(200) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `key_version`                 int UNSIGNED NOT NULL COMMENT 'Lock-step with the signature and blind-index tables for the same key_label (self keys)',
  `metadata_schema_version`     smallint UNSIGNED NOT NULL DEFAULT 2,
  `key_owner`                   enum('self','counterparty') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'self',
  `counterparty_id`             char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `encryption_algorithm_id`     char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `kem_algorithm_id`            char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `output_encoding`             enum('BASE64','HEX') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'BASE64',
  `secret_store_provider`       varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'ISecretKeyStore adapter id, e.g., aws_secrets_manager, hashicorp_vault',
  `secret_store_hosting`        enum('self_hosted','third_party_managed','third_party_hosted_self_managed_keys') CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `secret_key_ref`              varchar(2048) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'Symmetric key (Mode A) or decapsulation key (Mode B); never set for counterparty keys',
  `subject_kek_ref`             varchar(2048) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'AES-256-KW key-encryption key for Mode C subject keys (self, Mode A labels only); never the data key',
  `public_key_ref`              varchar(2048) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `public_key_fingerprint`      char(64) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'Lowercase hex SHA-256 of the public key; checked on every fetch',
  `certificate_ref`             varchar(2048) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `algorithm_metadata_json`     json DEFAULT NULL,
  `is_active_status`            enum('active','verify_decrypt_only','compromised_revoked','disabled','destroyed') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'active' COMMENT 'destroyed only from disabled, only when allow_key_destruction is enabled',
  `record_version`              int UNSIGNED NOT NULL DEFAULT 1,
  `created_datetime`            datetime(6) NOT NULL,
  `created_datetime_epoch`      bigint NOT NULL CHECK (`created_datetime_epoch` >= 100000000000000),
  `created_by_sm_memb_id`       char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime`       datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL CHECK (`last_updated_datetime_epoch` >= 100000000000000),
  `last_updated_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  PRIMARY KEY (`mek_id`),
  UNIQUE KEY `uk_mek_org_label_version` (`org_id`, `key_label`, `key_version`),
  KEY `idx_mek_label_status` (`key_label`, `is_active_status`),
  KEY `idx_mek_counterparty` (`key_owner`, `counterparty_id`),
  CONSTRAINT `fk_mek_enc_alg` FOREIGN KEY (`encryption_algorithm_id`) REFERENCES `crypto_algorithm_registry` (`algorithm_id`),
  CONSTRAINT `fk_mek_kem_alg` FOREIGN KEY (`kem_algorithm_id`) REFERENCES `crypto_algorithm_registry` (`algorithm_id`),
  CONSTRAINT `fk_mek_counterparty` FOREIGN KEY (`counterparty_id`) REFERENCES `counterparties` (`counterparty_id`),
  CONSTRAINT `chk_mek_ids` CHECK (REGEXP_LIKE(`mek_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c')
    AND (`org_id` IS NULL OR REGEXP_LIKE(`org_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c'))),
  CONSTRAINT `chk_mek_label` CHECK (REGEXP_LIKE(`key_label`, '^[a-z0-9][a-z0-9._:-]*$', 'c')),
  CONSTRAINT `chk_mek_fingerprint` CHECK (`public_key_fingerprint` IS NULL OR REGEXP_LIKE(`public_key_fingerprint`, '^[0-9a-f]{64}$', 'c')),
  CONSTRAINT `chk_mek_owner` CHECK ((`key_owner` = 'self' AND `counterparty_id` IS NULL) OR (`key_owner` = 'counterparty' AND `counterparty_id` IS NOT NULL)),
  CONSTRAINT `chk_mek_counterparty_public_only` CHECK (`key_owner` = 'self' OR (`secret_key_ref` IS NULL AND `kem_algorithm_id` IS NOT NULL AND `public_key_ref` IS NOT NULL)),
  CONSTRAINT `chk_mek_mode_a` CHECK (`kem_algorithm_id` IS NOT NULL OR `secret_key_ref` IS NOT NULL),
  CONSTRAINT `chk_mek_mode_b` CHECK (`kem_algorithm_id` IS NULL OR (`public_key_ref` IS NOT NULL AND `public_key_fingerprint` IS NOT NULL)),
  CONSTRAINT `chk_mek_subject_kek` CHECK (`subject_kek_ref` IS NULL OR (`key_owner` = 'self' AND `kem_algorithm_id` IS NULL AND `subject_kek_ref` <> `secret_key_ref`)),
  CONSTRAINT `chk_mek_version` CHECK (`key_version` >= 1 AND `record_version` >= 1)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- -----------------------------------------------------------------------------
-- 4. Signature / MAC (*_ds) key metadata (Section 8.2, 9.2)
-- -----------------------------------------------------------------------------
CREATE TABLE `message_digital_signature_keys` (
  `mdsk_id`                     char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id`                      char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `key_label`                   varchar(200) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `key_version`                 int UNSIGNED NOT NULL,
  `metadata_schema_version`     smallint UNSIGNED NOT NULL DEFAULT 2,
  `key_owner`                   enum('self','counterparty') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'self',
  `counterparty_id`             char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `ds_algorithm_id`             char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `ds_output_encoding`          enum('BASE64','HEX') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'BASE64',
  `secret_store_provider`       varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `secret_store_hosting`        enum('self_hosted','third_party_managed','third_party_hosted_self_managed_keys') CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `signing_key_ref`             varchar(2048) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'Private signing key or HMAC secret; never set for counterparty keys',
  `verification_key_ref`        varchar(2048) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'Public verification key; NULL for HMAC',
  `public_key_fingerprint`      char(64) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `certificate_ref`             varchar(2048) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `algorithm_metadata_json`     json DEFAULT NULL,
  `is_active_status`            enum('active','verify_decrypt_only','compromised_revoked','disabled','destroyed') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'active',
  `record_version`              int UNSIGNED NOT NULL DEFAULT 1,
  `created_datetime`            datetime(6) NOT NULL,
  `created_datetime_epoch`      bigint NOT NULL CHECK (`created_datetime_epoch` >= 100000000000000),
  `created_by_sm_memb_id`       char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime`       datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL CHECK (`last_updated_datetime_epoch` >= 100000000000000),
  `last_updated_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  PRIMARY KEY (`mdsk_id`),
  UNIQUE KEY `uk_mdsk_org_label_version` (`org_id`, `key_label`, `key_version`),
  KEY `idx_mdsk_label_status` (`key_label`, `is_active_status`),
  KEY `idx_mdsk_counterparty` (`key_owner`, `counterparty_id`),
  CONSTRAINT `fk_mdsk_ds_alg` FOREIGN KEY (`ds_algorithm_id`) REFERENCES `crypto_algorithm_registry` (`algorithm_id`),
  CONSTRAINT `fk_mdsk_counterparty` FOREIGN KEY (`counterparty_id`) REFERENCES `counterparties` (`counterparty_id`),
  CONSTRAINT `chk_mdsk_ids` CHECK (REGEXP_LIKE(`mdsk_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c')
    AND (`org_id` IS NULL OR REGEXP_LIKE(`org_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c'))),
  CONSTRAINT `chk_mdsk_label` CHECK (REGEXP_LIKE(`key_label`, '^[a-z0-9][a-z0-9._:-]*$', 'c')),
  CONSTRAINT `chk_mdsk_fingerprint` CHECK (`public_key_fingerprint` IS NULL OR REGEXP_LIKE(`public_key_fingerprint`, '^[0-9a-f]{64}$', 'c')),
  CONSTRAINT `chk_mdsk_owner` CHECK ((`key_owner` = 'self' AND `counterparty_id` IS NULL) OR (`key_owner` = 'counterparty' AND `counterparty_id` IS NOT NULL)),
  CONSTRAINT `chk_mdsk_counterparty_public_only` CHECK (`key_owner` = 'self' OR (`signing_key_ref` IS NULL AND `verification_key_ref` IS NOT NULL AND `public_key_fingerprint` IS NOT NULL)),
  CONSTRAINT `chk_mdsk_self_signing` CHECK (`key_owner` = 'counterparty' OR `signing_key_ref` IS NOT NULL),
  CONSTRAINT `chk_mdsk_version` CHECK (`key_version` >= 1 AND `record_version` >= 1)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- -----------------------------------------------------------------------------
-- 5. Blind-index (*_bi) key metadata (Section 8.2, 8.4, 9.3)
--    Self keys only; rows only for key labels that protect searchable fields.
-- -----------------------------------------------------------------------------
CREATE TABLE `message_blind_index_keys` (
  `mbik_id`                     char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id`                      char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `key_label`                   varchar(200) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `key_version`                 int UNSIGNED NOT NULL,
  `metadata_schema_version`     smallint UNSIGNED NOT NULL DEFAULT 2,
  `blind_index_algorithm_id`    char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `bi_output_encoding`          enum('BASE64','HEX') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'BASE64',
  `secret_store_provider`       varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `secret_store_hosting`        enum('self_hosted','third_party_managed','third_party_hosted_self_managed_keys') CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `bi_key_ref`                  varchar(2048) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `algorithm_metadata_json`     json DEFAULT NULL,
  `is_active_status`            enum('active','verify_decrypt_only','compromised_revoked','disabled','destroyed') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'active',
  `record_version`              int UNSIGNED NOT NULL DEFAULT 1,
  `created_datetime`            datetime(6) NOT NULL,
  `created_datetime_epoch`      bigint NOT NULL CHECK (`created_datetime_epoch` >= 100000000000000),
  `created_by_sm_memb_id`       char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime`       datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL CHECK (`last_updated_datetime_epoch` >= 100000000000000),
  `last_updated_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  PRIMARY KEY (`mbik_id`),
  UNIQUE KEY `uk_mbik_org_label_version` (`org_id`, `key_label`, `key_version`),
  KEY `idx_mbik_label_status` (`key_label`, `is_active_status`),
  CONSTRAINT `fk_mbik_bi_alg` FOREIGN KEY (`blind_index_algorithm_id`) REFERENCES `crypto_algorithm_registry` (`algorithm_id`),
  CONSTRAINT `chk_mbik_ids` CHECK (REGEXP_LIKE(`mbik_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c')
    AND (`org_id` IS NULL OR REGEXP_LIKE(`org_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c'))),
  CONSTRAINT `chk_mbik_label` CHECK (REGEXP_LIKE(`key_label`, '^[a-z0-9][a-z0-9._:-]*$', 'c')),
  CONSTRAINT `chk_mbik_version` CHECK (`key_version` >= 1 AND `record_version` >= 1)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='The library also checks that the algorithm is a registry entry of type mac';

-- -----------------------------------------------------------------------------
-- 6. Key lifecycle audit log — append-only (grants), hash-chained (Section 8.2, 3.3)
--    row_hash = SHA-256(prev_row_hash || AUDIT_EVENT:v1 canonical encoding of the event).
--    The chain itself defines the order: UNIQUE (prev_row_hash) keeps it linear, and the
--    application appends under a lock on audit_chain_head. The first row's prev_row_hash is
--    64 zeros. Anchoring the head outside the database is recommended.
-- -----------------------------------------------------------------------------
CREATE TABLE `key_lifecycle_audit_log` (
  `audit_event_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `event_type`             varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'e.g., key_version_added, status_changed, key_destroyed, counterparty_key_imported, profile_changed, data_pack_imported, rotation_cut_over',
  `org_id`                 char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `key_label`              varchar(200) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `key_version`            int UNSIGNED DEFAULT NULL,
  `target_table`           varchar(64) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `target_id`              char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `old_value`              varchar(200) DEFAULT NULL,
  `new_value`              varchar(200) DEFAULT NULL,
  `request_ref`            varchar(200) DEFAULT NULL COMMENT 'Change ticket / approval reference',
  `details_json`           json DEFAULT NULL COMMENT 'Never contains key material or personal data',
  `actor_sm_memb_id`       char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `event_datetime`         datetime(6) NOT NULL,
  `event_datetime_epoch`   bigint NOT NULL CHECK (`event_datetime_epoch` >= 100000000000000),
  `prev_row_hash`          char(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `row_hash`               char(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  PRIMARY KEY (`audit_event_id`),
  UNIQUE KEY `uk_klal_prev` (`prev_row_hash`),
  UNIQUE KEY `uk_klal_row_hash` (`row_hash`),
  KEY `idx_klal_key` (`key_label`, `key_version`),
  KEY `idx_klal_time` (`event_datetime`),
  CONSTRAINT `chk_klal_id` CHECK (REGEXP_LIKE(`audit_event_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c')),
  CONSTRAINT `chk_klal_hashes` CHECK (REGEXP_LIKE(`prev_row_hash`, '^[0-9a-f]{64}$', 'c') AND REGEXP_LIKE(`row_hash`, '^[0-9a-f]{64}$', 'c'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='Append-only: no role is granted UPDATE or DELETE';

CREATE TABLE `audit_chain_head` (
  `audit_chain_head_id`    char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Surrogate key; the library finds the row by chain_name',
  `chain_name`             varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'key_lifecycle_audit_log',
  `last_audit_event_id`    char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `last_row_hash`          char(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `updated_datetime`       datetime(6) NOT NULL,
  PRIMARY KEY (`audit_chain_head_id`),
  UNIQUE KEY `uk_ach_name` (`chain_name`),
  CONSTRAINT `chk_ach_id` CHECK (REGEXP_LIKE(`audit_chain_head_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='One row, created by the library at the first audit event (no row: the chain is empty); locked with SELECT ... FOR UPDATE while appending';


-- -----------------------------------------------------------------------------
-- Signed audit checkpoints (AUDIT_CHECKPOINT:v1, Blueprint Section 9.6). Each row records the
-- chain at one point (event count, last row_hash, last event) signed with a key the database
-- cannot use: an ML-DSA key in a KMS (AWS KMS, OpenBao Transit) or a key file kept outside
-- the database. Someone who can write to the database can rebuild the hash chain, but cannot
-- sign a checkpoint for the rebuilt chain: the rebuilt chain fails against an earlier
-- checkpoint. Append-only (INSERT only); also copy each checkpoint outside the database, so a
-- deleted checkpoint row is caught by the copy.
-- -----------------------------------------------------------------------------
CREATE TABLE `audit_checkpoints` (
  `checkpoint_id`          char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'UUIDv7; signed into the checkpoint',
  `chain_name`             varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'key_lifecycle_audit_log',
  `event_count`            bigint NOT NULL COMMENT 'Events in the chain up to and including last_event_id',
  `last_row_hash`          char(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_event_id`          char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'The last audit event covered; NULL for an empty chain',
  `created_datetime_epoch`       bigint NOT NULL CHECK (`created_datetime_epoch` >= 100000000000000),
  `signature_algorithm`    varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'ML-DSA-65',
  `signer_key_id`          varchar(512) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'KMS key ARN, Transit key name and version, or key file fingerprint',
  `signature`              varchar(8192) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Base64',
  `created_datetime`       datetime(6) NOT NULL,
  PRIMARY KEY (`checkpoint_id`),
  KEY `idx_acp_chain` (`chain_name`, `event_count`),
  CONSTRAINT `chk_acp_ids` CHECK (REGEXP_LIKE(`checkpoint_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c')),
  CONSTRAINT `chk_acp_count` CHECK (`event_count` >= 0 AND `created_datetime_epoch` >= 0),
  CONSTRAINT `chk_acp_hash` CHECK (REGEXP_LIKE(`last_row_hash`, '^[0-9a-f]{64}$', 'c')),
  CONSTRAINT `chk_acp_id` CHECK (`last_event_id` IS NULL OR REGEXP_LIKE(`last_event_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c')),
  CONSTRAINT `chk_acp_chain` CHECK (`chain_name` = 'key_lifecycle_audit_log'),
  CONSTRAINT `chk_acp_signer` CHECK (REGEXP_LIKE(`signer_key_id`, '^[!-~]+$', 'c'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='Signed checkpoints of the audit chain; INSERT only';
