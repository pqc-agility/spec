-- Upgrade 2026-12: crypto_provider_inventory.connections_json, the TLS each node's outbound
-- connections accept (CBOM protocol entries). For a database created before this column
-- existed; a new database gets it from 03_operations.sql. Run as the schema owner. Safe to repeat.
-- Engines from 0.1.0-beta.10 on write this column when they start, so run this before updating.
USE `security_keys`;

SET @pqca_upgrade = IF(
  (SELECT COUNT(*) FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'security_keys' AND TABLE_NAME = 'crypto_provider_inventory'
      AND COLUMN_NAME = 'connections_json') = 0,
  'ALTER TABLE `crypto_provider_inventory` ADD COLUMN `connections_json` json DEFAULT NULL COMMENT ''Outbound connections of the node and the TLS each accepts: [{connection, env_prefix, tls: [{version, cipher_suites, key_exchange_groups}]}]; NULL when not recorded (engines before 0.1.0-beta.10)''',
  'DO 0');
PREPARE pqca_upgrade_stmt FROM @pqca_upgrade;
EXECUTE pqca_upgrade_stmt;
DEALLOCATE PREPARE pqca_upgrade_stmt;
SET @pqca_upgrade = NULL;
