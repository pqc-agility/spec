-- =============================================================================
-- PQC Agility — Reference MySQL Schema (Blueprint v8.2)
-- 02: Policy model — regulatory mandates, cryptographic baselines & transition guidance
--     (Blueprint Section 7)
-- =============================================================================
-- History rule: policy facts (rules, milestones, requirements) are append-only. A change is
-- a NEW row whose supersedes_*_id points at the row it replaces; existing rows are never
-- updated or deleted (no role is granted UPDATE or DELETE on these tables). The current view of each fact is "rows not superseded by any other row"
-- (see the v_current_* views). recorded_at is when the fact became known.
-- =============================================================================
USE `security_keys`;

-- -----------------------------------------------------------------------------
-- Policy data packs: versioned, dated seed data (Section 7.6)
-- -----------------------------------------------------------------------------
CREATE TABLE `crypto_policy_data_packs` (
  `data_pack_id`           char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `pack_name`              varchar(100) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `pack_version`           varchar(30) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `published_date`         date NOT NULL,
  `content_sha256`         char(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'Integrity of the imported pack file',
  `imported_datetime`      datetime(6) NOT NULL,
  `imported_datetime_epoch` bigint NOT NULL CHECK (`imported_datetime_epoch` >= 100000000000000),
  `imported_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  PRIMARY KEY (`data_pack_id`),
  UNIQUE KEY `uk_cpdp_name_version` (`pack_name`, `pack_version`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- -----------------------------------------------------------------------------
-- Policy authorities (Section 7.1)
-- -----------------------------------------------------------------------------
CREATE TABLE `policy_authorities` (
  `authority_id`           char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `short_name`             varchar(50) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'e.g., NIST, RBI, BSI, NCSC, EU, CSA, MAS, CERT-IN, OMB',
  `name`                   varchar(300) NOT NULL,
  `jurisdiction`           varchar(100) NOT NULL COMMENT 'e.g., United States, India, European Union, Germany',
  `authority_type`         enum('statutory_regulator','standards_body','national_cybersecurity_agency','government_executive','supranational_body') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `website_url`            varchar(2048) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `data_pack_id`           char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `created_datetime`       datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL CHECK (`created_datetime_epoch` >= 100000000000000),
  `created_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  PRIMARY KEY (`authority_id`),
  UNIQUE KEY `uk_pa_short_name` (`short_name`),
  CONSTRAINT `fk_pa_pack` FOREIGN KEY (`data_pack_id`) REFERENCES `crypto_policy_data_packs` (`data_pack_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- -----------------------------------------------------------------------------
-- Policy publications (Section 7.1) — legal force is recorded per publication
-- -----------------------------------------------------------------------------
CREATE TABLE `policy_publications` (
  `publication_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `authority_id`           char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `short_ref`              varchar(100) NOT NULL COMMENT 'e.g., NIST IR 8547; EO 14412; RBI Q-SAFE',
  `title`                  varchar(500) NOT NULL,
  `publication_type`       enum('regulation','directive','executive_order','memorandum','master_direction','notice','circular','code_of_practice','standard','technical_guideline','report','roadmap','consultation','guidance') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `publication_category`   enum('binding_mandate','cryptographic_baseline','transition_guidance','proposed') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `legal_force`            enum('binding','binding_within_scope','de_facto','advisory','not_yet_in_force') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `applicability_scope`    varchar(500) DEFAULT NULL COMMENT 'e.g., US federal agencies; RBI-regulated entities',
  `lifecycle_status`       enum('draft','consultation','final','superseded','withdrawn') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `version_label`          varchar(50) DEFAULT NULL,
  `publication_date`       date NOT NULL,
  `publication_date_precision` enum('day','month','year') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'day' COMMENT 'month/year: stored as the last day of that month/year',
  `effective_date`         date DEFAULT NULL,
  `url`                    varchar(2048) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `verification_status`    enum('primary_source','secondary_source','needs_verification') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'needs_verification' COMMENT 'Provenance of this fact in the data pack',
  `notes`                  varchar(1000) DEFAULT NULL,
  `supersedes_publication_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `recorded_at`            datetime(6) NOT NULL,
  `data_pack_id`           char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `created_datetime`       datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL CHECK (`created_datetime_epoch` >= 100000000000000),
  `created_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  PRIMARY KEY (`publication_id`),
  KEY `idx_pp_authority` (`authority_id`, `publication_date`),
  CONSTRAINT `fk_pp_authority` FOREIGN KEY (`authority_id`) REFERENCES `policy_authorities` (`authority_id`),
  CONSTRAINT `fk_pp_supersedes` FOREIGN KEY (`supersedes_publication_id`) REFERENCES `policy_publications` (`publication_id`),
  CONSTRAINT `fk_pp_pack` FOREIGN KEY (`data_pack_id`) REFERENCES `crypto_policy_data_packs` (`data_pack_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- -----------------------------------------------------------------------------
-- Algorithm rules per publication — append-only history (Section 7.3)
-- -----------------------------------------------------------------------------
CREATE TABLE `publication_algorithm_rules` (
  `rule_id`                char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `publication_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `algorithm_id`           char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `rule_status`            enum('approved','approved_hybrid_only','acceptable','legacy_use','deprecated','disallowed') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `recommendation`         enum('recommended_default','recommended','none') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'none' COMMENT 'Only where the publication itself recommends the algorithm; independent of approval status',
  `effective_from`         date NOT NULL,
  `scope`                  varchar(500) DEFAULT NULL,
  `source_reference`       varchar(255) NOT NULL COMMENT 'Section / page / table in the publication',
  `verification_status`    enum('primary_source','secondary_source','needs_verification') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'needs_verification' COMMENT 'Provenance of this fact in the data pack',
  `notes`                  varchar(1000) DEFAULT NULL,
  `supersedes_rule_id`     char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `recorded_at`            datetime(6) NOT NULL,
  `data_pack_id`           char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `created_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  PRIMARY KEY (`rule_id`),
  UNIQUE KEY `uk_par_supersedes` (`supersedes_rule_id`),
  KEY `idx_par_pub_alg` (`publication_id`, `algorithm_id`, `effective_from`),
  CONSTRAINT `fk_par_pub` FOREIGN KEY (`publication_id`) REFERENCES `policy_publications` (`publication_id`),
  CONSTRAINT `fk_par_alg` FOREIGN KEY (`algorithm_id`) REFERENCES `crypto_algorithm_registry` (`algorithm_id`),
  CONSTRAINT `fk_par_supersedes` FOREIGN KEY (`supersedes_rule_id`) REFERENCES `publication_algorithm_rules` (`rule_id`),
  CONSTRAINT `fk_par_pack` FOREIGN KEY (`data_pack_id`) REFERENCES `crypto_policy_data_packs` (`data_pack_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='Append-only';

-- -----------------------------------------------------------------------------
-- Milestones per publication — append-only history; due_date is a full DATE
-- -----------------------------------------------------------------------------
CREATE TABLE `publication_milestones` (
  `milestone_id`           char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `publication_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `milestone_type`         enum('cbom_inventory','migration_plan','key_establishment_migrated','signatures_migrated','deprecation','disallowance','migration_completed','other') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `scope`                  varchar(500) DEFAULT NULL COMMENT 'e.g., all systems; high-value assets; critical information infrastructure',
  `due_date`               date NOT NULL,
  `due_date_precision`     enum('day','month','year') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'day' COMMENT 'month/year: stored as the last day of that month/year',
  `description`            varchar(1000) NOT NULL,
  `source_reference`       varchar(255) NOT NULL,
  `verification_status`    enum('primary_source','secondary_source','needs_verification') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'needs_verification' COMMENT 'Provenance of this fact in the data pack',
  `supersedes_milestone_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `recorded_at`            datetime(6) NOT NULL,
  `data_pack_id`           char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `created_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  PRIMARY KEY (`milestone_id`),
  UNIQUE KEY `uk_pm_supersedes` (`supersedes_milestone_id`),
  KEY `idx_pm_pub_due` (`publication_id`, `due_date`),
  CONSTRAINT `fk_pm_pub` FOREIGN KEY (`publication_id`) REFERENCES `policy_publications` (`publication_id`),
  CONSTRAINT `fk_pm_supersedes` FOREIGN KEY (`supersedes_milestone_id`) REFERENCES `publication_milestones` (`milestone_id`),
  CONSTRAINT `fk_pm_pack` FOREIGN KEY (`data_pack_id`) REFERENCES `crypto_policy_data_packs` (`data_pack_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='Append-only';

-- -----------------------------------------------------------------------------
-- Non-algorithm requirements per publication — append-only history
-- -----------------------------------------------------------------------------
CREATE TABLE `publication_requirements` (
  `requirement_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `publication_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `requirement_type`       enum('cbom_format','reporting','inventory','vendor_disclosure','governance','other') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `description`            text NOT NULL,
  `due_date`               date DEFAULT NULL,
  `due_date_precision`     enum('day','month','year') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'day' COMMENT 'month/year: stored as the last day of that month/year',
  `source_reference`       varchar(255) NOT NULL,
  `verification_status`    enum('primary_source','secondary_source','needs_verification') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'needs_verification' COMMENT 'Provenance of this fact in the data pack',
  `supersedes_requirement_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `recorded_at`            datetime(6) NOT NULL,
  `data_pack_id`           char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `created_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  PRIMARY KEY (`requirement_id`),
  UNIQUE KEY `uk_pr_supersedes` (`supersedes_requirement_id`),
  KEY `idx_pr_pub` (`publication_id`),
  CONSTRAINT `fk_pr_pub` FOREIGN KEY (`publication_id`) REFERENCES `policy_publications` (`publication_id`),
  CONSTRAINT `fk_pr_supersedes` FOREIGN KEY (`supersedes_requirement_id`) REFERENCES `publication_requirements` (`requirement_id`),
  CONSTRAINT `fk_pr_pack` FOREIGN KEY (`data_pack_id`) REFERENCES `crypto_policy_data_packs` (`data_pack_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='Append-only';


-- Current (not superseded) facts
CREATE VIEW `v_current_publication_algorithm_rules` AS
  SELECT r.* FROM `publication_algorithm_rules` r
  WHERE NOT EXISTS (SELECT 1 FROM `publication_algorithm_rules` n WHERE n.`supersedes_rule_id` = r.`rule_id`);
CREATE VIEW `v_current_publication_milestones` AS
  SELECT m.* FROM `publication_milestones` m
  WHERE NOT EXISTS (SELECT 1 FROM `publication_milestones` n WHERE n.`supersedes_milestone_id` = m.`milestone_id`);
CREATE VIEW `v_current_publication_requirements` AS
  SELECT q.* FROM `publication_requirements` q
  WHERE NOT EXISTS (SELECT 1 FROM `publication_requirements` n WHERE n.`supersedes_requirement_id` = q.`requirement_id`);

-- -----------------------------------------------------------------------------
-- Policy profiles (Section 7.4, 7.6)
-- -----------------------------------------------------------------------------
CREATE TABLE `crypto_policy_profiles` (
  `profile_id`                 char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `profile_name`               varchar(100) CHARACTER SET ascii COLLATE ascii_bin NOT NULL COMMENT 'e.g., NIST_FIPS, RBI, EU_BSI_HYBRID, UK_NCSC',
  `description`                varchar(1000) DEFAULT NULL,
  `planning_lead_time_months`  smallint UNSIGNED NOT NULL DEFAULT 18,
  `require_validated_module`   boolean NOT NULL DEFAULT 0 COMMENT 'Section 6.2: FIPS-validated deployments',
  `minimum_security_category`  tinyint UNSIGNED NOT NULL DEFAULT 3 COMMENT 'Section 7.7: lowest NIST security category for new key versions (cipher, kem, signature, key_wrap)',
  `is_preloaded`               boolean NOT NULL DEFAULT 0,
  `data_pack_id`               char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `status`                     enum('active','retired') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'active',
  `record_version`         int UNSIGNED NOT NULL DEFAULT 1,
  `created_datetime`           datetime(6) NOT NULL,
  `created_datetime_epoch`     bigint NOT NULL CHECK (`created_datetime_epoch` >= 100000000000000),
  `created_by_sm_memb_id`      char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime`      datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL CHECK (`last_updated_datetime_epoch` >= 100000000000000),
  `last_updated_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  PRIMARY KEY (`profile_id`),
  UNIQUE KEY `uk_cpp_name` (`profile_name`),
  CONSTRAINT `fk_cpp_pack` FOREIGN KEY (`data_pack_id`) REFERENCES `crypto_policy_data_packs` (`data_pack_id`),
  CONSTRAINT `chk_cpp_min_category` CHECK (`minimum_security_category` BETWEEN 1 AND 5)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `crypto_policy_profile_publications` (
  `profile_id`             char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `publication_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `created_datetime`       datetime(6) NOT NULL,
  `created_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  PRIMARY KEY (`profile_id`, `publication_id`),
  CONSTRAINT `fk_cppp_profile` FOREIGN KEY (`profile_id`) REFERENCES `crypto_policy_profiles` (`profile_id`),
  CONSTRAINT `fk_cppp_pub` FOREIGN KEY (`publication_id`) REFERENCES `policy_publications` (`publication_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- Which registry algorithms each profile enables (layer 3 of the algorithm model, Section 7.2).
-- Only registry algorithms can appear; the code-level denylist is never represented here.
CREATE TABLE `crypto_policy_profile_algorithm_settings` (
  `profile_id`             char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `algorithm_id`           char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `enabled`                boolean NOT NULL,
  `reason`                 varchar(500) DEFAULT NULL,
  `record_version`         int UNSIGNED NOT NULL DEFAULT 1,
  `last_updated_datetime`  datetime(6) NOT NULL,
  `last_updated_datetime_epoch` bigint NOT NULL CHECK (`last_updated_datetime_epoch` >= 100000000000000),
  `last_updated_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  PRIMARY KEY (`profile_id`, `algorithm_id`),
  CONSTRAINT `fk_cpas_profile` FOREIGN KEY (`profile_id`) REFERENCES `crypto_policy_profiles` (`profile_id`),
  CONSTRAINT `fk_cpas_alg` FOREIGN KEY (`algorithm_id`) REFERENCES `crypto_algorithm_registry` (`algorithm_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='Changes are recorded in key_lifecycle_audit_log (event_type profile_changed)';

-- Default algorithm per purpose for each profile: used when a new key version is provisioned
-- without naming an algorithm (Section 7.4). The default must be a setting of the same profile
-- (foreign key); the library also checks that it is enabled and matches the purpose's type.
CREATE TABLE `crypto_policy_profile_defaults` (
  `profile_id`             char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `purpose`                enum('cipher','kem','signature','mac','blind_index','kdf','key_wrap','file_hash') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `algorithm_id`           char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `reason`                 varchar(500) DEFAULT NULL,
  `record_version`         int UNSIGNED NOT NULL DEFAULT 1,
  `last_updated_datetime`  datetime(6) NOT NULL,
  `last_updated_datetime_epoch` bigint NOT NULL CHECK (`last_updated_datetime_epoch` >= 100000000000000),
  `last_updated_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  PRIMARY KEY (`profile_id`, `purpose`),
  CONSTRAINT `fk_cpd_setting` FOREIGN KEY (`profile_id`, `algorithm_id`) REFERENCES `crypto_policy_profile_algorithm_settings` (`profile_id`, `algorithm_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `crypto_policy_profile_assignments` (
  `assignment_id`          char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `profile_id`             char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `subject_type`           enum('default','tenant','counterparty') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id`                 char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `counterparty_id`        char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `effective_from`         datetime(6) NOT NULL,
  `created_datetime`       datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL CHECK (`created_datetime_epoch` >= 100000000000000),
  `created_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  PRIMARY KEY (`assignment_id`),
  KEY `idx_cppa_subject` (`subject_type`, `org_id`, `counterparty_id`, `effective_from`),
  CONSTRAINT `fk_cppa_profile` FOREIGN KEY (`profile_id`) REFERENCES `crypto_policy_profiles` (`profile_id`),
  CONSTRAINT `fk_cppa_counterparty` FOREIGN KEY (`counterparty_id`) REFERENCES `counterparties` (`counterparty_id`),
  CONSTRAINT `chk_cppa_subject` CHECK (
    (`subject_type` = 'default' AND `org_id` IS NULL AND `counterparty_id` IS NULL) OR
    (`subject_type` = 'tenant' AND `org_id` IS NOT NULL AND `counterparty_id` IS NULL) OR
    (`subject_type` = 'counterparty' AND `counterparty_id` IS NOT NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- -----------------------------------------------------------------------------
-- Transition actions produced by the policy evaluator (Section 7.5)
-- -----------------------------------------------------------------------------
CREATE TABLE `crypto_transition_actions` (
  `action_id`              char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `profile_id`             char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id`                 char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `key_label`              varchar(200) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `key_version`            int UNSIGNED DEFAULT NULL,
  `finding_type`           enum('algorithm_not_permitted','hybrid_required','milestone_due','requirement_due','non_endorsed_algorithm_enabled','validated_module_required','below_minimum_security_category','out_of_band_change','other') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `severity`               enum('violation','non_conformance','advisory','watch') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `publication_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `rule_id`                char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `milestone_id`           char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `requirement_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `description`            varchar(2000) NOT NULL,
  `proposed_change`        varchar(2000) DEFAULT NULL,
  `external_due_date`      date DEFAULT NULL,
  `internal_due_date`      date DEFAULT NULL COMMENT 'external_due_date minus planning lead time',
  `state`                  enum('proposed','approved','in_progress','done','dismissed') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'proposed',
  `state_reason`           varchar(1000) DEFAULT NULL,
  `record_version`         int UNSIGNED NOT NULL DEFAULT 1,
  `created_datetime`       datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL CHECK (`created_datetime_epoch` >= 100000000000000),
  `created_by_sm_memb_id`  char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime`  datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL CHECK (`last_updated_datetime_epoch` >= 100000000000000),
  `last_updated_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  PRIMARY KEY (`action_id`),
  KEY `idx_cta_state_due` (`state`, `internal_due_date`),
  KEY `idx_cta_key` (`key_label`, `key_version`),
  CONSTRAINT `fk_cta_profile` FOREIGN KEY (`profile_id`) REFERENCES `crypto_policy_profiles` (`profile_id`),
  CONSTRAINT `fk_cta_pub` FOREIGN KEY (`publication_id`) REFERENCES `policy_publications` (`publication_id`),
  CONSTRAINT `fk_cta_rule` FOREIGN KEY (`rule_id`) REFERENCES `publication_algorithm_rules` (`rule_id`),
  CONSTRAINT `fk_cta_milestone` FOREIGN KEY (`milestone_id`) REFERENCES `publication_milestones` (`milestone_id`),
  CONSTRAINT `fk_cta_requirement` FOREIGN KEY (`requirement_id`) REFERENCES `publication_requirements` (`requirement_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
