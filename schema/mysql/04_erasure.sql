-- =============================================================================
-- PQC Agility — Reference MySQL Schema (Blueprint v8.2)
-- 04: Right to erasure — per-data-subject keys (Mode C) and erasure events (Section 9.2, 9.8)
-- =============================================================================
-- data_subject_keys lives in its OWN database so that it can have its own, short backup
-- retention aligned with the organization's erasure response time. Erasure events live in
-- security_keys (separate backups) so they can be replayed after any restore of
-- security_subject_keys.
-- =============================================================================

CREATE DATABASE IF NOT EXISTS `security_subject_keys`
  DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE `security_subject_keys`;

CREATE TABLE `data_subject_keys` (
  `subject_key_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id`                 char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `data_subject_id`        char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Surrogate identifier (e.g., UUIDv7), never a natural identifier',
  `key_label`              varchar(200) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Purpose key that wraps this subject key',
  `wrapping_key_version`   int UNSIGNED NOT NULL COMMENT 'Updated when the purpose key rotates (re-wrap only)',
  `wrap_algorithm_name`    varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'AES-256-KW' COMMENT 'Registry algorithm_name (AES-256-KW, local wrapper) or a KMS adapter id such as KMS-TRANSIT; separate database, so no foreign key',
  `wrapped_key`            varchar(512) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Base64 of the wrapped key: 40 bytes for AES-256-KW; KMS adapters produce larger ciphertexts (Transit: about 90 bytes)',
  `legal_hold`             boolean NOT NULL DEFAULT 0,
  `legal_hold_reason`      varchar(500) DEFAULT NULL COMMENT 'e.g., KYC / AML record retention; never personal data',
  `status`                 enum('active','erasure_deferred') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'active',
  `created_datetime`       datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL CHECK (`created_datetime_epoch` >= 100000000000000),
  `created_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime`  datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL CHECK (`last_updated_datetime_epoch` >= 100000000000000),
  `last_updated_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  PRIMARY KEY (`subject_key_id`),
  UNIQUE KEY `uk_dsk_subject_label` (`org_id`, `data_subject_id`, `key_label`),
  KEY `idx_dsk_rewrap` (`key_label`, `wrapping_key_version`),
  CONSTRAINT `chk_dsk_hold` CHECK (`legal_hold` = 0 OR `legal_hold_reason` IS NOT NULL)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='Erasure = DELETE of the row; separate, short backup retention';

USE `security_keys`;

CREATE TABLE `data_subject_erasure_events` (
  `erasure_event_id`       char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id`                 char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `data_subject_id`        char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `key_label`              varchar(200) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'NULL = all subject keys of this data subject',
  `legal_hold_id`          char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'For hold_placed and hold_released: the hold (data_subject_legal_holds); NULL for a release of keys held with no hold record',
  `outcome`                enum('executed','deferred_legal_hold','hold_released','requested','deferred_retention','retention_set','retention_released','trigger_recorded','cancelled','reinstated','hold_placed','replayed') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `request_ref`            varchar(200) NOT NULL COMMENT 'Authorizing request reference (for hold_placed, the hold reason; for replayed, the replay with its since time); no personal data',
  `actor_sm_memb_id`       char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `event_datetime`         datetime(6) NOT NULL,
  `event_datetime_epoch`   bigint NOT NULL CHECK (`event_datetime_epoch` >= 100000000000000),
  `prev_row_hash`          char(64) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'ERASURE_EVENT:v1 chain: row_hash of the previous event (64 zeros for the first); NULL only for events written before 0.1.0-beta.14',
  `row_hash`               char(64) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'SHA-256(prev_row_hash || ERASURE_EVENT:v1 canonical encoding of the event)',
  PRIMARY KEY (`erasure_event_id`),
  UNIQUE KEY `uk_dsee_prev` (`prev_row_hash`),
  KEY `idx_dsee_subject` (`data_subject_id`),
  KEY `idx_dsee_time` (`event_datetime`),
  KEY `idx_dsee_legal_hold` (`legal_hold_id`, `outcome`),
  CONSTRAINT `chk_dsee_chain` CHECK ((`prev_row_hash` IS NULL) = (`row_hash` IS NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='Append-only (grants), hash-chained (ERASURE_EVENT:v1); replayed in event-time order after any restore of security_subject_keys';

-- -----------------------------------------------------------------------------
-- Erasure event chain head (ERASURE_EVENT:v1). Each event's row_hash = SHA-256(prev_row_hash ||
-- canonical event); UNIQUE (prev_row_hash) keeps the chain linear, and the library appends under
-- a lock on this row. Changing or deleting an event, or inserting one outside the library, breaks
-- the chain. Events written before 0.1.0-beta.14 have no hashes and stay outside the chain.
-- -----------------------------------------------------------------------------
CREATE TABLE `data_subject_erasure_chain_head` (
  `data_subject_erasure_chain_head_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Surrogate key; the library finds the row by chain_name',
  `chain_name`             varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'data_subject_erasure_events',
  `last_erasure_event_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `last_row_hash`          char(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `updated_datetime`       datetime(6) NOT NULL,
  `unchained_event_count`  bigint NOT NULL DEFAULT 0 COMMENT 'Events without hashes (written before the chain began) when the library created this row; verification requires the same count',
  `unchained_until_datetime_epoch`  bigint NOT NULL DEFAULT 0 COMMENT 'Newest event_datetime_epoch among those events (0: none); verification refuses an unchained event dated later' CHECK (`unchained_until_datetime_epoch` = 0 OR `unchained_until_datetime_epoch` >= 100000000000000),
  PRIMARY KEY (`data_subject_erasure_chain_head_id`),
  UNIQUE KEY `uk_dsech_name` (`chain_name`),
  CONSTRAINT `chk_dsech_id` CHECK (REGEXP_LIKE(`data_subject_erasure_chain_head_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='One row, created by the library at the first erasure event (no row: the chain is empty); locked with SELECT ... FOR UPDATE while appending';

-- -----------------------------------------------------------------------------
-- Signed checkpoints of the erasure event chain (AUDIT_CHECKPOINT:v1 with chain_name
-- data_subject_erasure_events, as for the audit chain). Each row records the chain at one point,
-- signed with a key the database cannot use, so a rebuilt or shortened chain fails against an
-- earlier checkpoint. Written by the erasure operator; append-only (INSERT only). Also copy each
-- checkpoint outside the database, so a deleted row is caught by the copy.
-- -----------------------------------------------------------------------------
CREATE TABLE `data_subject_erasure_checkpoints` (
  `checkpoint_id`          char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'UUIDv7; signed into the checkpoint',
  `chain_name`             varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'data_subject_erasure_events',
  `event_count`            bigint NOT NULL COMMENT 'Chained events up to and including last_event_id',
  `last_row_hash`          char(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_event_id`          char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'The last erasure event covered; NULL for an empty chain',
  `created_datetime_epoch`       bigint NOT NULL CHECK (`created_datetime_epoch` >= 100000000000000),
  `signature_algorithm`    varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'ML-DSA-65',
  `signer_key_id`          varchar(512) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'KMS key ARN, Transit key name and version, or key file fingerprint',
  `signature`              varchar(8192) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Base64',
  `created_datetime`       datetime(6) NOT NULL,
  PRIMARY KEY (`checkpoint_id`),
  KEY `idx_dsecp_chain` (`chain_name`, `event_count`),
  CONSTRAINT `chk_dsecp_ids` CHECK (REGEXP_LIKE(`checkpoint_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c')),
  CONSTRAINT `chk_dsecp_count` CHECK (`event_count` >= 0 AND `created_datetime_epoch` >= 0),
  CONSTRAINT `chk_dsecp_hash` CHECK (REGEXP_LIKE(`last_row_hash`, '^[0-9a-f]{64}$', 'c')),
  CONSTRAINT `chk_dsecp_id` CHECK (`last_event_id` IS NULL OR REGEXP_LIKE(`last_event_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c')),
  CONSTRAINT `chk_dsecp_chain` CHECK (`chain_name` = 'data_subject_erasure_events'),
  CONSTRAINT `chk_dsecp_signer` CHECK (REGEXP_LIKE(`signer_key_id`, '^[!-~]+$', 'c'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='Signed checkpoints of the erasure event chain (AUDIT_CHECKPOINT:v1); INSERT only';


-- -----------------------------------------------------------------------------
-- Erasure counter (key change check). Moved in the same transaction as every deletion of
-- subject keys; engines read it before each operation and drop their cached per-person keys
-- when it has moved, so an erasure takes effect on every service at its next operation.
-- -----------------------------------------------------------------------------
CREATE TABLE `data_subject_erasure_head` (
  `data_subject_erasure_head_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Surrogate key; the library finds the row by head_name',
  `head_name`              varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'data_subject_keys',
  `erasure_count`          bigint NOT NULL DEFAULT 0 COMMENT 'Deletions of subject keys so far',
  `updated_datetime`       datetime(6) NOT NULL,
  PRIMARY KEY (`data_subject_erasure_head_id`),
  UNIQUE KEY `uk_dseh_name` (`head_name`),
  CONSTRAINT `chk_dseh_count` CHECK (`erasure_count` >= 0),
  CONSTRAINT `chk_dseh_id` CHECK (REGEXP_LIKE(`data_subject_erasure_head_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='One row, created by the library at the first deletion of subject keys (no row: count 0); moved in the transaction that deletes them';


-- -----------------------------------------------------------------------------
-- Legal holds (from 0.1.0-beta.14): one row per hold placed through the erasure service, with
-- its own identifier. A subject's keys carry legal_hold while at least one of its holds is open
-- (released_datetime NULL), with the reason of the latest. Releasing a hold fills its released_*
-- columns; rows are never deleted (grants). Replay after a restore of security_subject_keys sets
-- the hold flags again from the open rows. References only; no personal data.
-- -----------------------------------------------------------------------------
CREATE TABLE `data_subject_legal_holds` (
  `legal_hold_id`          char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id`                 char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `data_subject_id`        char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `hold_reason`            varchar(200) NOT NULL COMMENT 'Reference of the hold (e.g., a matter number); no personal data',
  `placed_datetime`        datetime(6) NOT NULL,
  `placed_datetime_epoch`  bigint NOT NULL CHECK (`placed_datetime_epoch` >= 100000000000000),
  `placed_by_sm_memb_id`   char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `released_datetime`      datetime(6) DEFAULT NULL COMMENT 'NULL while the hold is open',
  `released_datetime_epoch` bigint DEFAULT NULL CHECK (`released_datetime_epoch` >= 100000000000000),
  `released_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `release_ref`            varchar(200) DEFAULT NULL COMMENT 'Authorizing reference of the release; no personal data',
  PRIMARY KEY (`legal_hold_id`),
  KEY `idx_dslh_subject` (`org_id`, `data_subject_id`, `released_datetime`),
  CONSTRAINT `chk_dslh_ids` CHECK (REGEXP_LIKE(`legal_hold_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c') AND REGEXP_LIKE(`data_subject_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c')
    AND (`org_id` IS NULL OR REGEXP_LIKE(`org_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c'))),
  CONSTRAINT `chk_dslh_release` CHECK ((`released_datetime` IS NULL) = (`released_datetime_epoch` IS NULL)
    AND (`released_datetime` IS NULL) = (`released_by_sm_memb_id` IS NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='One row per legal hold; released holds stay (no DELETE by grants)';

-- -----------------------------------------------------------------------------
-- Retention-aware erasure (Section 9.8). The library enforces retention constraints that the
-- application supplies (it ships no industry rules); requests wait until every constraint has
-- passed. These tables hold surrogate identifiers, dates, and references only, and live in
-- security_keys so that a restore of security_subject_keys cannot lose them.
-- -----------------------------------------------------------------------------
CREATE TABLE `data_subject_retention` (
  `retention_id`           char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id`                 char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `data_subject_id`        char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `key_label`              varchar(200) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'NULL = every label of the data subject',
  `basis_ref`              varchar(200) NOT NULL COMMENT 'Legal basis or retention rule reference supplied by the application; never personal data',
  `retain_until`           date DEFAULT NULL COMMENT 'Fixed end date (inclusive)',
  `trigger_name`           varchar(64) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'Application event that starts the retention period, e.g. loan_settled',
  `retain_days_after_trigger` int UNSIGNED DEFAULT NULL,
  `trigger_occurred_on`    date DEFAULT NULL COMMENT 'Reported by the application; NULL while obligations are open',
  `status`                 enum('active','released') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'active',
  `record_version`         int UNSIGNED NOT NULL DEFAULT 1,
  `created_datetime`       datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL CHECK (`created_datetime_epoch` >= 100000000000000),
  `created_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime`  datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL CHECK (`last_updated_datetime_epoch` >= 100000000000000),
  `last_updated_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  PRIMARY KEY (`retention_id`),
  KEY `idx_dsr_subject` (`org_id`, `data_subject_id`),
  CONSTRAINT `chk_dsr_ids` CHECK (REGEXP_LIKE(`retention_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c') AND REGEXP_LIKE(`data_subject_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c')
    AND (`org_id` IS NULL OR REGEXP_LIKE(`org_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c'))),
  CONSTRAINT `chk_dsr_rule` CHECK ((`retain_until` IS NOT NULL AND `trigger_name` IS NULL AND `retain_days_after_trigger` IS NULL AND `trigger_occurred_on` IS NULL)
    OR (`retain_until` IS NULL AND `trigger_name` IS NOT NULL AND `retain_days_after_trigger` IS NOT NULL)),
  CONSTRAINT `chk_dsr_trigger` CHECK (`trigger_name` IS NULL OR REGEXP_LIKE(`trigger_name`, '^[a-z][a-z0-9_]*$', 'c'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='Retention constraints supplied by the application; changes recorded as erasure events';

CREATE TABLE `data_subject_erasure_requests` (
  `request_id`             char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id`                 char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `data_subject_id`        char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `key_label`              varchar(200) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'NULL = every label of the data subject',
  `request_ref`            varchar(200) NOT NULL COMMENT 'Authorizing request reference; no personal data',
  `status`                 enum('pending','completed','cancelled') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'pending',
  `next_due_date`          date DEFAULT NULL COMMENT 'Earliest date the deferral can end; NULL while a trigger or legal hold is outstanding',
  `completed_datetime`     datetime(6) DEFAULT NULL,
  `record_version`         int UNSIGNED NOT NULL DEFAULT 1,
  `created_datetime`       datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL CHECK (`created_datetime_epoch` >= 100000000000000),
  `created_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime`  datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL CHECK (`last_updated_datetime_epoch` >= 100000000000000),
  `last_updated_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  PRIMARY KEY (`request_id`),
  KEY `idx_dser_due` (`status`, `next_due_date`),
  KEY `idx_dser_subject` (`org_id`, `data_subject_id`),
  CONSTRAINT `chk_dser_ids` CHECK (REGEXP_LIKE(`request_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c') AND REGEXP_LIKE(`data_subject_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c')
    AND (`org_id` IS NULL OR REGEXP_LIKE(`org_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c')))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='Erasure requests; deferred ones are executed when due';

CREATE TABLE `data_subject_tombstones` (
  `tombstone_id`           char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id`                 char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `data_subject_id`        char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Surrogate identifier kept after erasure for follow-up and restore replay',
  `key_label`              varchar(200) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `request_id`             char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `erased_datetime`        datetime(6) NOT NULL,
  `reinstated_datetime`    datetime(6) DEFAULT NULL COMMENT 'Set when the application explicitly reinstates the identifier for this label',
  `reinstated_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `created_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  PRIMARY KEY (`tombstone_id`),
  KEY `idx_dst_subject` (`org_id`, `data_subject_id`, `key_label`),
  CONSTRAINT `chk_dst_ids` CHECK (REGEXP_LIKE(`tombstone_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c') AND REGEXP_LIKE(`data_subject_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c')
    AND (`org_id` IS NULL OR REGEXP_LIKE(`org_id`, '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', 'c')))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='New subject keys are refused for a tombstoned identifier and label until reinstated';
