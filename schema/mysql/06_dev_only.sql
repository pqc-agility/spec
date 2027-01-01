-- =============================================================================
-- PQC Agility — Reference MySQL Schema (Blueprint v8.2)
-- 06: DEVELOPMENT AND TEST ONLY — local secret store
-- =============================================================================
-- Backs the `dev_database_table` ISecretKeyStore adapter so that development and test
-- environments can run without Secrets Manager or Vault. Key rows in security_keys point here
-- with secret_store_provider = 'dev_database_table' and refs of the form 'dev://<secret_id>'.
--
-- NEVER deploy this database in production. The library refuses to start in a production
-- profile if any key row uses secret_store_provider = 'dev_database_table'.
-- =============================================================================

CREATE DATABASE IF NOT EXISTS `security_keys_dev`
  DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE `security_keys_dev`;

CREATE TABLE `dev_secret_store` (
  `secret_id`              char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `secret_kind`            enum('symmetric_key','private_key','public_key','certificate','structured_hybrid') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `algorithm_name`         varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `secret_value_b64`       mediumtext CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Base64; hybrid keys as a JSON structure of components',
  `created_datetime`       datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL CHECK (`created_datetime_epoch` >= 100000000000000),
  PRIMARY KEY (`secret_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='DEVELOPMENT AND TEST ONLY';
