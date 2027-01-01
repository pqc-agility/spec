-- =============================================================================
-- PQC Agility — Reference MySQL Schema (Blueprint v8.2)
-- 03: Operational configuration and evidence
--     field policies, wire channel policies, rotation jobs, provider inventory (CBOM evidence)
-- =============================================================================
USE `security_keys`;

-- -----------------------------------------------------------------------------
-- Field crypto policies — drives the library per field from configuration (Section 8.4)
-- -----------------------------------------------------------------------------
CREATE TABLE `field_crypto_policies` (
  `field_policy_id`        char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `service_name`           varchar(100) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `table_name`             varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `column_name`            varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `classification`         enum('not_sensitive','sensitive','sensitive_searchable','sensitive_low_cardinality') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `key_label`              varchar(200) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'NULL only when not_sensitive',
  `key_scope`              enum('purpose','data_subject') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'purpose' COMMENT 'data_subject = Mode C (Section 9.2, 9.8)',
  `blind_index_mode`       enum('none','standalone','compound') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'none',
  `compound_bi_columns_json` json DEFAULT NULL COMMENT 'Ordered column list for compound blind indexes',
  `normalization_rule`     varchar(64) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'e.g., nfc_trim_lower',
  `storage_binding`        enum('inline','sidecar') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'inline',
  `status`                 enum('active','retired') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'active',
  `record_version`         int UNSIGNED NOT NULL DEFAULT 1,
  `created_datetime`       datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL CHECK (`created_datetime_epoch` >= 100000000000000),
  `created_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime`  datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL CHECK (`last_updated_datetime_epoch` >= 100000000000000),
  `last_updated_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  PRIMARY KEY (`field_policy_id`),
  UNIQUE KEY `uk_fcp_field` (`service_name`, `table_name`, `column_name`),
  CONSTRAINT `chk_fcp_key` CHECK (`classification` = 'not_sensitive' OR `key_label` IS NOT NULL),
  CONSTRAINT `chk_fcp_bi` CHECK (`blind_index_mode` = 'none' OR (`classification` IN ('sensitive_searchable','sensitive_low_cardinality') AND `normalization_rule` IS NOT NULL)),
  CONSTRAINT `chk_fcp_compound` CHECK (`blind_index_mode` <> 'compound' OR `compound_bi_columns_json` IS NOT NULL)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- -----------------------------------------------------------------------------
-- Wire channel policies — configuration-based enablement (Section 9.5)
-- -----------------------------------------------------------------------------
CREATE TABLE `wire_channel_policies` (
  `wire_policy_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id`                 char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `counterparty_id`        char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'NULL = internal server-to-server traffic',
  `channel`                enum('b2b','ws','wt','webhook') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `direction`              enum('inbound','outbound','both') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `envelope_required`      boolean NOT NULL DEFAULT 1,
  `signer_key_label`       varchar(200) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Own signing key label (outbound)',
  `recipient_key_label`    varchar(200) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Payload protection key label',
  `replay_window_seconds`  int UNSIGNED NOT NULL DEFAULT 300,
  `enabled`                boolean NOT NULL DEFAULT 1,
  `record_version`         int UNSIGNED NOT NULL DEFAULT 1,
  `created_datetime`       datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL CHECK (`created_datetime_epoch` >= 100000000000000),
  `created_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime`  datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL CHECK (`last_updated_datetime_epoch` >= 100000000000000),
  `last_updated_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  PRIMARY KEY (`wire_policy_id`),
  KEY `idx_wcp_lookup` (`org_id`, `counterparty_id`, `channel`, `enabled`),
  CONSTRAINT `fk_wcp_counterparty` FOREIGN KEY (`counterparty_id`) REFERENCES `counterparties` (`counterparty_id`),
  CONSTRAINT `chk_wcp_window` CHECK (`replay_window_seconds` BETWEEN 1 AND 86400)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- -----------------------------------------------------------------------------
-- Replica-based key rotation jobs and validation results (Section 11)
-- -----------------------------------------------------------------------------
CREATE TABLE `rotation_jobs` (
  `rotation_job_id`        char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id`                 char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `key_label`              varchar(200) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `from_key_version`       int UNSIGNED NOT NULL,
  `to_key_version`         int UNSIGNED NOT NULL,
  `state`                  enum('planned','approved','running','validating','ready_for_cutover','cut_over','failed','cancelled') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'planned',
  `source_replica_ref`     varchar(500) NOT NULL,
  `target_database_ref`    varchar(500) NOT NULL,
  `transition_action_id`   char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `cutover_window_start`   datetime(6) DEFAULT NULL,
  `cutover_window_end`     datetime(6) DEFAULT NULL,
  `triggered_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `approved_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `started_datetime`       datetime(6) DEFAULT NULL,
  `finished_datetime`      datetime(6) DEFAULT NULL,
  `notes`                  varchar(2000) DEFAULT NULL,
  `record_version`         int UNSIGNED NOT NULL DEFAULT 1,
  `created_datetime`       datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL CHECK (`created_datetime_epoch` >= 100000000000000),
  `last_updated_datetime`  datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL CHECK (`last_updated_datetime_epoch` >= 100000000000000),
  PRIMARY KEY (`rotation_job_id`),
  KEY `idx_rj_key_state` (`key_label`, `state`),
  CONSTRAINT `fk_rj_action` FOREIGN KEY (`transition_action_id`) REFERENCES `crypto_transition_actions` (`action_id`),
  CONSTRAINT `chk_rj_versions` CHECK (`to_key_version` > `from_key_version`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `rotation_validation_results` (
  `validation_result_id`   char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `rotation_job_id`        char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `check_type`             enum('row_count','signature_verification','plaintext_hash_comparison','blind_index_result_set','spot_check') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `table_name`             varchar(64) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `expected_value`         varchar(200) DEFAULT NULL,
  `actual_value`           varchar(200) DEFAULT NULL,
  `passed`                 boolean NOT NULL,
  `details_json`           json DEFAULT NULL COMMENT 'Never contains plaintext',
  `checked_datetime`       datetime(6) NOT NULL,
  `checked_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'NULL for automated checks',
  PRIMARY KEY (`validation_result_id`),
  KEY `idx_rvr_job` (`rotation_job_id`, `check_type`),
  CONSTRAINT `fk_rvr_job` FOREIGN KEY (`rotation_job_id`) REFERENCES `rotation_jobs` (`rotation_job_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- -----------------------------------------------------------------------------
-- Provider inventory — startup capability check results (CBOM evidence, Section 6.1, 6.2)
-- -----------------------------------------------------------------------------
CREATE TABLE `crypto_provider_inventory` (
  `observation_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `node_id`                varchar(200) NOT NULL COMMENT 'Host / pod / instance identifier',
  `service_name`           varchar(100) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `library_version`        varchar(30) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `language_runtime`       varchar(100) NOT NULL COMMENT 'e.g., Java 25, .NET 10, Node.js 24.7, Go 1.26',
  `backend`                enum('native','core') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `provider_name`          varchar(200) NOT NULL COMMENT 'e.g., OpenSSL FIPS Provider, aws-lc-rs, JDK SunJCE',
  `provider_version`       varchar(50) NOT NULL,
  `validated_module`       boolean NOT NULL DEFAULT 0,
  `cmvp_certificate`       varchar(20) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `algorithms_json`        json NOT NULL COMMENT 'Algorithms this provider serves on this node: [{algorithm, role (direct | pq_component | classical_component), validated}]',
  `observed_datetime`      datetime(6) NOT NULL,
  `observed_datetime_epoch` bigint NOT NULL CHECK (`observed_datetime_epoch` >= 100000000000000),
  `connections_json`       json DEFAULT NULL COMMENT 'Outbound connections of the node and the TLS each accepts: [{connection, env_prefix, tls: [{version, cipher_suites, key_exchange_groups}]}]; NULL when not recorded (engines before 0.1.0-beta.10)',
  `content_sha256`         char(64) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'SHA-256 (hex) of the observation without its time: node, service, library version, runtime, backend, provider, version, validation, certificate, algorithms and connections. One row per distinct observation; its time is refreshed at most hourly. NULL for rows written before 0.1.0-beta.11',
  PRIMARY KEY (`observation_id`),
  UNIQUE KEY `uk_cpi_content` (`content_sha256`),
  KEY `idx_cpi_node_time` (`node_id`, `observed_datetime`),
  KEY `idx_cpi_service` (`service_name`, `observed_datetime`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
