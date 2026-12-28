-- Upgrade 2026-12 (second): crypto_provider_inventory.content_sha256 and its unique key, so an
-- engine writes a new inventory row only when what it observes changes, and otherwise refreshes the
-- row's time at most hourly. The runtime role may update those two time columns. For a database
-- created before this column existed; a new database gets it from 03_operations.sql and
-- 09_roles_and_grants.sql. Run as the schema owner, after 2026-12-inventory-connections.sql.
-- Safe to repeat. Engines from 0.1.0-beta.11 on use the column; run this before updating.
USE `security_keys`;

SET @pqca_upgrade = IF(
  (SELECT COUNT(*) FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'security_keys' AND TABLE_NAME = 'crypto_provider_inventory'
      AND COLUMN_NAME = 'content_sha256') = 0,
  'ALTER TABLE `crypto_provider_inventory` ADD COLUMN `content_sha256` char(64) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT ''SHA-256 (hex) of the observation without its time: node, service, library version, runtime, backend, provider, version, validation, certificate, algorithms and connections. One row per distinct observation; its time is refreshed at most hourly. NULL for rows written before 0.1.0-beta.11'', ADD UNIQUE KEY `uk_cpi_content` (`content_sha256`)',
  'DO 0');
PREPARE pqca_upgrade_stmt FROM @pqca_upgrade;
EXECUTE pqca_upgrade_stmt;
DEALLOCATE PREPARE pqca_upgrade_stmt;
SET @pqca_upgrade = NULL;

GRANT INSERT, UPDATE (`observed_datetime`, `observed_datetime_epoch`) ON `security_keys`.`crypto_provider_inventory` TO 'pqca_runtime';
