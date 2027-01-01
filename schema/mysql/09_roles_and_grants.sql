-- =============================================================================
-- PQC Agility — Reference MySQL Schema (Blueprint v8.2)
-- 09: Roles and grants — the access model of Section 8.2 enforced by the database
-- =============================================================================
-- Append-only tables (policy facts, audit log, erasure events, *_history) are protected by
-- granting INSERT only: no role receives UPDATE or DELETE on them. Key metadata is never
-- deleted: no role receives DELETE on the key tables.
--
-- Create accounts per environment and grant ONE role each, for example:
--   CREATE USER 'svc_payments_rt'@'%' IDENTIFIED BY '...';
--   GRANT 'pqca_runtime' TO 'svc_payments_rt'@'%';
--   SET DEFAULT ROLE 'pqca_runtime' TO 'svc_payments_rt'@'%';
-- Prefer short-lived credentials (Vault database secrets engine, RDS IAM authentication).
-- Run after 08_history.sql (history tables must exist).
-- =============================================================================

CREATE ROLE IF NOT EXISTS 'pqca_runtime', 'pqca_provisioning', 'pqca_policy_admin', 'pqca_auditor', 'pqca_erasure_operator';

-- Runtime: read key metadata and policy; record provider observations (a new row when one
-- changes, else its time refreshed at most hourly); Mode C subject keys.
GRANT SELECT ON `security_keys`.* TO 'pqca_runtime';
GRANT INSERT, UPDATE (`observed_datetime`, `observed_datetime_epoch`) ON `security_keys`.`crypto_provider_inventory` TO 'pqca_runtime';
GRANT SELECT, INSERT ON `security_subject_keys`.`data_subject_keys` TO 'pqca_runtime';

-- Provisioning: key versions, lifecycle states, counterparty keys, field and wire policies,
-- rotation jobs; writes history snapshots and audit events in the same transaction.
GRANT SELECT ON `security_keys`.* TO 'pqca_provisioning';
GRANT INSERT, UPDATE ON `security_keys`.`message_encryption_keys` TO 'pqca_provisioning';
GRANT INSERT, UPDATE ON `security_keys`.`message_digital_signature_keys` TO 'pqca_provisioning';
GRANT INSERT, UPDATE ON `security_keys`.`message_blind_index_keys` TO 'pqca_provisioning';
GRANT INSERT, UPDATE ON `security_keys`.`counterparties` TO 'pqca_provisioning';
GRANT INSERT, UPDATE, DELETE ON `security_keys`.`field_crypto_policies` TO 'pqca_provisioning';
GRANT INSERT, UPDATE, DELETE ON `security_keys`.`wire_channel_policies` TO 'pqca_provisioning';
GRANT INSERT, UPDATE ON `security_keys`.`rotation_jobs` TO 'pqca_provisioning';
GRANT INSERT ON `security_keys`.`rotation_validation_results` TO 'pqca_provisioning';
GRANT INSERT ON `security_keys`.`message_encryption_keys_history` TO 'pqca_provisioning';
GRANT INSERT ON `security_keys`.`message_digital_signature_keys_history` TO 'pqca_provisioning';
GRANT INSERT ON `security_keys`.`message_blind_index_keys_history` TO 'pqca_provisioning';
GRANT INSERT ON `security_keys`.`counterparties_history` TO 'pqca_provisioning';
GRANT INSERT ON `security_keys`.`field_crypto_policies_history` TO 'pqca_provisioning';
GRANT INSERT ON `security_keys`.`wire_channel_policies_history` TO 'pqca_provisioning';
GRANT INSERT ON `security_keys`.`rotation_jobs_history` TO 'pqca_provisioning';
GRANT INSERT ON `security_keys`.`key_lifecycle_audit_log` TO 'pqca_provisioning';
GRANT INSERT, UPDATE ON `security_keys`.`audit_chain_head` TO 'pqca_provisioning';
GRANT SELECT, UPDATE ON `security_subject_keys`.`data_subject_keys` TO 'pqca_provisioning';

-- Policy administration: data packs, profiles, algorithm settings, transition actions.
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
GRANT INSERT, UPDATE ON `security_keys`.`crypto_policy_profile_defaults` TO 'pqca_policy_admin';
GRANT INSERT ON `security_keys`.`crypto_policy_profile_assignments` TO 'pqca_policy_admin';
GRANT INSERT, UPDATE ON `security_keys`.`crypto_transition_actions` TO 'pqca_policy_admin';
GRANT INSERT ON `security_keys`.`crypto_policy_profiles_history` TO 'pqca_policy_admin';
GRANT INSERT ON `security_keys`.`crypto_policy_profile_algorithm_settings_history` TO 'pqca_policy_admin';
GRANT INSERT ON `security_keys`.`crypto_policy_profile_defaults_history` TO 'pqca_policy_admin';
GRANT INSERT ON `security_keys`.`crypto_transition_actions_history` TO 'pqca_policy_admin';
GRANT INSERT ON `security_keys`.`key_lifecycle_audit_log` TO 'pqca_policy_admin';
GRANT INSERT, UPDATE ON `security_keys`.`audit_chain_head` TO 'pqca_policy_admin';
GRANT INSERT ON `security_keys`.`audit_checkpoints` TO 'pqca_policy_admin';
-- Provisioning and the audit chain record their providers and connections, as engines do.
GRANT INSERT, UPDATE (`observed_datetime`, `observed_datetime_epoch`) ON `security_keys`.`crypto_provider_inventory` TO 'pqca_provisioning';
GRANT INSERT, UPDATE (`observed_datetime`, `observed_datetime_epoch`) ON `security_keys`.`crypto_provider_inventory` TO 'pqca_policy_admin';

-- Erasure operator: execute data-subject erasure (delete the wrapped key, record the event).
GRANT SELECT, DELETE, UPDATE ON `security_subject_keys`.`data_subject_keys` TO 'pqca_erasure_operator';
GRANT SELECT ON `security_keys`.`schema_versions` TO 'pqca_erasure_operator';
GRANT SELECT, INSERT ON `security_keys`.`data_subject_erasure_events` TO 'pqca_erasure_operator';
GRANT SELECT, INSERT ON `security_keys`.`data_subject_erasure_checkpoints` TO 'pqca_erasure_operator';
GRANT SELECT, INSERT, UPDATE ON `security_keys`.`data_subject_erasure_head` TO 'pqca_erasure_operator';
-- The chain head and the hold records: UPDATE only on the columns the library changes, so the
-- record of where the chain began, and who placed a hold and why, stay as written.
GRANT SELECT, INSERT, UPDATE (`last_erasure_event_id`, `last_row_hash`, `updated_datetime`) ON `security_keys`.`data_subject_erasure_chain_head` TO 'pqca_erasure_operator';
GRANT SELECT, INSERT, UPDATE ON `security_keys`.`data_subject_retention` TO 'pqca_erasure_operator';
GRANT SELECT, INSERT, UPDATE ON `security_keys`.`data_subject_erasure_requests` TO 'pqca_erasure_operator';
GRANT SELECT, INSERT, UPDATE ON `security_keys`.`data_subject_tombstones` TO 'pqca_erasure_operator';
GRANT SELECT, INSERT, UPDATE (`released_datetime`, `released_datetime_epoch`, `released_by_sm_memb_id`, `release_ref`) ON `security_keys`.`data_subject_legal_holds` TO 'pqca_erasure_operator';
-- Its providers and connections (the checkpoint signer's among them), as engines record theirs;
-- SELECT only on the two columns the hourly refresh compares.
GRANT SELECT (`content_sha256`, `observed_datetime`, `observed_datetime_epoch`), INSERT, UPDATE (`observed_datetime`, `observed_datetime_epoch`) ON `security_keys`.`crypto_provider_inventory` TO 'pqca_erasure_operator';

-- Auditor: read-only evidence (no access to subject keys).
GRANT SELECT ON `security_keys`.* TO 'pqca_auditor';
