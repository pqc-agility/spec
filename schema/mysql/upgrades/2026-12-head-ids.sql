-- Upgrade 2026-12 (sixth): surrogate primary keys on the head tables audit_chain_head and
-- data_subject_erasure_head (a UUID identifier; the name the library finds the row by stays
-- unique), and INSERT for the roles that write them: from 0.1.0-beta.14 the library creates a
-- head row itself, with its own UUIDv7, when it first needs one. A row that already exists gets
-- its identifier here, once (a UUIDv7 formed in SQL). For a database created before; a new
-- database gets the tables from 01_security_keys_core.sql and 04_erasure.sql, with no rows.
-- Run as the schema owner, after 2026-12-erasure-head.sql. Safe to repeat.
USE `security_keys`;

-- audit_chain_head
SET @pqca_upgrade = IF(
  (SELECT COUNT(*) FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'security_keys' AND TABLE_NAME = 'audit_chain_head' AND COLUMN_NAME = 'audit_chain_head_id') = 0,
  'ALTER TABLE `audit_chain_head` ADD COLUMN `audit_chain_head_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT ''Surrogate key; the library finds the row by chain_name'' FIRST',
  'DO 0');
PREPARE pqca_upgrade_stmt FROM @pqca_upgrade;
EXECUTE pqca_upgrade_stmt;
DEALLOCATE PREPARE pqca_upgrade_stmt;
UPDATE `audit_chain_head` SET `audit_chain_head_id` = LOWER(CONCAT(SUBSTR(LPAD(HEX(FLOOR(UNIX_TIMESTAMP(NOW(3)) * 1000)), 12, '0'), 1, 8), '-', SUBSTR(LPAD(HEX(FLOOR(UNIX_TIMESTAMP(NOW(3)) * 1000)), 12, '0'), 9, 4), '-7', SUBSTR(HEX(RANDOM_BYTES(2)), 1, 3), '-', HEX(8 + (ASCII(RANDOM_BYTES(1)) & 3)), SUBSTR(HEX(RANDOM_BYTES(2)), 1, 3), '-', HEX(RANDOM_BYTES(6)))) WHERE `chain_name` = 'key_lifecycle_audit_log' AND `audit_chain_head_id` IS NULL;
SET @pqca_upgrade = IF(
  (SELECT COUNT(*) FROM information_schema.TABLE_CONSTRAINTS
    WHERE TABLE_SCHEMA = 'security_keys' AND TABLE_NAME = 'audit_chain_head' AND CONSTRAINT_NAME = 'uk_ach_name') = 0,
  'ALTER TABLE `audit_chain_head` MODIFY COLUMN `audit_chain_head_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT ''Surrogate key; the library finds the row by chain_name'', DROP PRIMARY KEY, ADD PRIMARY KEY (`audit_chain_head_id`), ADD UNIQUE KEY `uk_ach_name` (`chain_name`), ADD CONSTRAINT `chk_ach_id` CHECK (REGEXP_LIKE(`audit_chain_head_id`, ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'', ''c''))',
  'DO 0');
PREPARE pqca_upgrade_stmt FROM @pqca_upgrade;
EXECUTE pqca_upgrade_stmt;
DEALLOCATE PREPARE pqca_upgrade_stmt;
SET @pqca_upgrade = NULL;

-- data_subject_erasure_head
SET @pqca_upgrade = IF(
  (SELECT COUNT(*) FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = 'security_keys' AND TABLE_NAME = 'data_subject_erasure_head' AND COLUMN_NAME = 'data_subject_erasure_head_id') = 0,
  'ALTER TABLE `data_subject_erasure_head` ADD COLUMN `data_subject_erasure_head_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT ''Surrogate key; the library finds the row by head_name'' FIRST',
  'DO 0');
PREPARE pqca_upgrade_stmt FROM @pqca_upgrade;
EXECUTE pqca_upgrade_stmt;
DEALLOCATE PREPARE pqca_upgrade_stmt;
UPDATE `data_subject_erasure_head` SET `data_subject_erasure_head_id` = LOWER(CONCAT(SUBSTR(LPAD(HEX(FLOOR(UNIX_TIMESTAMP(NOW(3)) * 1000)), 12, '0'), 1, 8), '-', SUBSTR(LPAD(HEX(FLOOR(UNIX_TIMESTAMP(NOW(3)) * 1000)), 12, '0'), 9, 4), '-7', SUBSTR(HEX(RANDOM_BYTES(2)), 1, 3), '-', HEX(8 + (ASCII(RANDOM_BYTES(1)) & 3)), SUBSTR(HEX(RANDOM_BYTES(2)), 1, 3), '-', HEX(RANDOM_BYTES(6)))) WHERE `head_name` = 'data_subject_keys' AND `data_subject_erasure_head_id` IS NULL;
SET @pqca_upgrade = IF(
  (SELECT COUNT(*) FROM information_schema.TABLE_CONSTRAINTS
    WHERE TABLE_SCHEMA = 'security_keys' AND TABLE_NAME = 'data_subject_erasure_head' AND CONSTRAINT_NAME = 'uk_dseh_name') = 0,
  'ALTER TABLE `data_subject_erasure_head` MODIFY COLUMN `data_subject_erasure_head_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT ''Surrogate key; the library finds the row by head_name'', DROP PRIMARY KEY, ADD PRIMARY KEY (`data_subject_erasure_head_id`), ADD UNIQUE KEY `uk_dseh_name` (`head_name`), ADD CONSTRAINT `chk_dseh_id` CHECK (REGEXP_LIKE(`data_subject_erasure_head_id`, ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'', ''c''))',
  'DO 0');
PREPARE pqca_upgrade_stmt FROM @pqca_upgrade;
EXECUTE pqca_upgrade_stmt;
DEALLOCATE PREPARE pqca_upgrade_stmt;
SET @pqca_upgrade = NULL;

GRANT INSERT, UPDATE ON `security_keys`.`audit_chain_head` TO 'pqca_provisioning';
GRANT INSERT, UPDATE ON `security_keys`.`audit_chain_head` TO 'pqca_policy_admin';
GRANT SELECT, INSERT, UPDATE ON `security_keys`.`data_subject_erasure_head` TO 'pqca_erasure_operator';
