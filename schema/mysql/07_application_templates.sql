-- =============================================================================
-- PQC Agility — Reference MySQL Schema (Blueprint v8.2)
-- 07: Application-side templates (created in EACH service's own database)
--     sidecar envelopes, wire replay state, and an inline-binding example table
-- =============================================================================
-- These tables live next to the business tables so that a business row and its envelope
-- rows can be written in one transaction (Section 10). `app_service_example` stands in for
-- the service's own database. None of these tables belongs to the library schema:
-- * crypto_envelopes, wire_replay_guard, wire_sequence_state: templates an application copies
--   into its own database when it uses the sidecar binding or wire replay protection;
-- * customers_example: an ILLUSTRATIVE business table (Pattern A); its column names stand for
--   any application's sensitive fields and are not required by the library.
-- =============================================================================

CREATE DATABASE IF NOT EXISTS `app_service_example`
  DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE `app_service_example`;

-- -----------------------------------------------------------------------------
-- Sidecar envelope binding (Pattern B, Section 10)
-- record_pk holds the canonical string form of the business row's primary key:
--   UUID -> lowercase 36-character string; integer -> decimal string;
--   composite -> JSON array of the key columns' canonical strings, in declared key order.
-- -----------------------------------------------------------------------------
CREATE TABLE `crypto_envelopes` (
  `envelope_id`            char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `service_name`           varchar(100) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `table_name`             varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `record_pk`              varchar(255) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `column_name`            varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id`                 char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `key_label`              varchar(200) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `key_version`            int UNSIGNED NOT NULL,
  `data_subject_id`        char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'Mode C only',
  `row_version`            int UNSIGNED DEFAULT NULL,
  `ciphertext_value`       mediumtext CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'encode([kem_ciphertext ||] IV || ciphertext) when not stored in the business table',
  `value_ds`               text CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Signature / MAC (up to ~40 KB Base64 for SLH-DSA-SHA2-256s)',
  `value_bi`               varchar(150) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'Blind index, searchable fields only',
  `created_datetime`       datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL CHECK (`created_datetime_epoch` >= 100000000000000),
  `last_updated_datetime`  datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL CHECK (`last_updated_datetime_epoch` >= 100000000000000),
  PRIMARY KEY (`envelope_id`),
  UNIQUE KEY `uk_ce_field` (`service_name`, `table_name`, `record_pk`, `column_name`),
  KEY `idx_ce_bi` (`service_name`, `table_name`, `column_name`, `value_bi`),
  KEY `idx_ce_key` (`key_label`, `key_version`),
  KEY `idx_ce_subject` (`data_subject_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- -----------------------------------------------------------------------------
-- Wire replay protection (Section 9.5). A cache with TTL may replace these tables.
-- -----------------------------------------------------------------------------
CREATE TABLE `wire_replay_guard` (
  `sender_org_id`          char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `channel`                enum('b2b','ws','wt','webhook') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `message_id`             char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `expires_datetime`             datetime(6) NOT NULL,
  `recorded_at`            datetime(6) NOT NULL,
  PRIMARY KEY (`sender_org_id`, `channel`, `message_id`),
  KEY `idx_wrg_expiry` (`expires_datetime`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='Rows are recorded only after successful verification; purge expired rows';

CREATE TABLE `wire_sequence_state` (
  `sender_org_id`          char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `channel`                enum('ws','wt') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `session_id`             varchar(255) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `stream_id`              bigint UNSIGNED NOT NULL DEFAULT 0 COMMENT '0 for WebSockets',
  `last_sequence`          bigint UNSIGNED NOT NULL,
  `updated_at`             datetime(6) NOT NULL,
  PRIMARY KEY (`sender_org_id`, `channel`, `session_id`, `stream_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- -----------------------------------------------------------------------------
-- Inline binding example (Pattern A, Section 8.3, 10): a customers table where `email` is
-- sensitive and searchable, and `date_of_birth` is sensitive and erasable per data subject.
-- The protected columns are nullable so a value can be deleted, and `email_bi` so a data subject's
-- blind index can be cleared on erasure (Section 9.8);
-- `date_of_birth` has its own key columns because its (Mode C) key label differs from the row's.
-- -----------------------------------------------------------------------------
CREATE TABLE `customers_example` (
  `customer_id`            char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'UUIDv7 generated in the application; record_pk for signatures',
  `org_id`                 char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `data_subject_id`        char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'Mode C fields',
  `display_name`           varchar(200) NOT NULL COMMENT 'Not sensitive: plaintext',
  `email`                  text CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'encode(IV || ciphertext); nullable so a value can be deleted',
  `email_ds`               text CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `email_bi`               varchar(150) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'Cleared on data-subject erasure',
  `date_of_birth`          text CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'Mode C: encrypted with the subject key',
  `date_of_birth_ds`       text CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `date_of_birth_key_label` varchar(200) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `date_of_birth_key_version` int UNSIGNED DEFAULT NULL,
  `key_label`              varchar(200) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `key_version`            int UNSIGNED NOT NULL,
  `row_version`            int UNSIGNED NOT NULL DEFAULT 1,
  `created_datetime`       datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL CHECK (`created_datetime_epoch` >= 100000000000000),
  `last_updated_datetime`  datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL CHECK (`last_updated_datetime_epoch` >= 100000000000000),
  PRIMARY KEY (`customer_id`),
  KEY `idx_cust_email_bi` (`email_bi`),
  KEY `idx_cust_key` (`org_id`, `key_label`, `key_version`),
  KEY `idx_cust_subject` (`data_subject_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
