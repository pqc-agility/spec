-- Upgrade 2026-12 (third): data_subject_erasure_head, the erasure counter read by the key change
-- check before each operation. For a database created before this table existed; a new database
-- gets it from 04_erasure.sql and 09_roles_and_grants.sql. Run as the schema owner. Safe to repeat.
-- Engines from 0.1.0-beta.13 on read it when the key change check is on (the default); run this
-- before updating.
USE `security_keys`;

-- -----------------------------------------------------------------------------
-- Erasure counter (key change check). Moved in the same transaction as every deletion of
-- subject keys; engines read it before each operation and drop their cached per-person keys
-- when it has moved, so an erasure takes effect on every service at its next operation.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS `data_subject_erasure_head` (
  `head_name`              varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'data_subject_keys',
  `erasure_count`          bigint NOT NULL DEFAULT 0 COMMENT 'Deletions of subject keys so far',
  `updated_datetime`       datetime(6) NOT NULL,
  PRIMARY KEY (`head_name`),
  CONSTRAINT `chk_dseh_count` CHECK (`erasure_count` >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='One row; UPDATE only, in the transaction that deletes subject keys';

INSERT INTO `data_subject_erasure_head` (`head_name`, `erasure_count`, `updated_datetime`)
SELECT 'data_subject_keys', 0, UTC_TIMESTAMP(6) FROM DUAL
WHERE NOT EXISTS (SELECT 1 FROM `data_subject_erasure_head` WHERE `head_name` = 'data_subject_keys');

GRANT SELECT, UPDATE ON `security_keys`.`data_subject_erasure_head` TO 'pqca_erasure_operator';
