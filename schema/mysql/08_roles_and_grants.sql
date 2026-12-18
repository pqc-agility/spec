-- =============================================================================
-- PQC Agility — Reference MySQL Schema (Blueprint v8.2)
-- 08: Roles and grants — the access model of Section 8.2 enforced by the database
-- =============================================================================
-- Create accounts per environment and grant ONE role each, for example:
--   CREATE USER 'svc_payments_rt'@'%' IDENTIFIED BY '...';
--   GRANT 'pqca_runtime' TO 'svc_payments_rt'@'%';
--   SET DEFAULT ROLE 'pqca_runtime' TO 'svc_payments_rt'@'%';
-- Prefer short-lived credentials (Vault database secrets engine, RDS IAM authentication).
-- =============================================================================

CREATE ROLE IF NOT EXISTS 'pqca_runtime', 'pqca_provisioning', 'pqca_policy_admin', 'pqca_auditor', 'pqca_erasure_operator';

-- Runtime: read key metadata and policy; record provider observations; Mode C subject keys.
GRANT SELECT ON `security_keys`.* TO 'pqca_runtime';
GRANT INSERT ON `security_keys`.`crypto_provider_inventory` TO 'pqca_runtime';
GRANT SELECT, INSERT ON `security_subject_keys`.`data_subject_keys` TO 'pqca_runtime';

-- Provisioning: add key versions, change lifecycle states, import counterparty keys,
-- manage rotation jobs; every change is also written to the audit log.
GRANT SELECT ON `security_keys`.* TO 'pqca_provisioning';
GRANT INSERT, UPDATE ON `security_keys`.`message_encryption_keys` TO 'pqca_provisioning';
GRANT INSERT, UPDATE ON `security_keys`.`message_digital_signature_keys` TO 'pqca_provisioning';
GRANT INSERT, UPDATE ON `security_keys`.`message_blind_index_keys` TO 'pqca_provisioning';
GRANT INSERT, UPDATE ON `security_keys`.`counterparties` TO 'pqca_provisioning';
GRANT INSERT, UPDATE ON `security_keys`.`field_crypto_policies` TO 'pqca_provisioning';
GRANT INSERT, UPDATE ON `security_keys`.`wire_channel_policies` TO 'pqca_provisioning';
GRANT INSERT, UPDATE ON `security_keys`.`rotation_jobs` TO 'pqca_provisioning';
GRANT INSERT ON `security_keys`.`rotation_validation_results` TO 'pqca_provisioning';
GRANT INSERT ON `security_keys`.`key_lifecycle_audit_log` TO 'pqca_provisioning';
GRANT SELECT, UPDATE ON `security_subject_keys`.`data_subject_keys` TO 'pqca_provisioning';

-- Policy administration: import data packs, manage profiles and transition actions.
GRANT SELECT ON `security_keys`.* TO 'pqca_policy_admin';
GRANT INSERT ON `security_keys`.`crypto_policy_data_packs` TO 'pqca_policy_admin';
GRANT INSERT ON `security_keys`.`policy_authorities` TO 'pqca_policy_admin';
GRANT INSERT ON `security_keys`.`policy_publications` TO 'pqca_policy_admin';
GRANT INSERT ON `security_keys`.`publication_algorithm_rules` TO 'pqca_policy_admin';
GRANT INSERT ON `security_keys`.`publication_milestones` TO 'pqca_policy_admin';
GRANT INSERT ON `security_keys`.`publication_requirements` TO 'pqca_policy_admin';
GRANT INSERT, UPDATE ON `security_keys`.`crypto_policy_profiles` TO 'pqca_policy_admin';
GRANT INSERT, DELETE ON `security_keys`.`crypto_policy_profile_publications` TO 'pqca_policy_admin';
GRANT INSERT, UPDATE ON `security_keys`.`crypto_policy_profile_algorithm_settings` TO 'pqca_policy_admin';
GRANT INSERT ON `security_keys`.`crypto_policy_profile_assignments` TO 'pqca_policy_admin';
GRANT INSERT, UPDATE ON `security_keys`.`crypto_transition_actions` TO 'pqca_policy_admin';
GRANT INSERT ON `security_keys`.`key_lifecycle_audit_log` TO 'pqca_policy_admin';

-- Erasure operator: execute data-subject erasure (delete the wrapped key, record the event).
GRANT SELECT, DELETE, UPDATE ON `security_subject_keys`.`data_subject_keys` TO 'pqca_erasure_operator';
GRANT SELECT, INSERT ON `security_keys`.`data_subject_erasure_events` TO 'pqca_erasure_operator';

-- Auditor: read-only evidence (no access to subject keys).
GRANT SELECT ON `security_keys`.* TO 'pqca_auditor';
