-- =============================================================================
-- PQC Agility — schema smoke tests (run after 01-08 on a disposable MySQL 8.4 instance)
-- Verifies that constraints, foreign keys, triggers, and views behave as specified.
-- Output: one row per test; every row must show outcome = 'passed'.
-- =============================================================================
DROP DATABASE IF EXISTS `pqca_tests`;
CREATE DATABASE `pqca_tests`;
USE `pqca_tests`;

CREATE TABLE `results` (`test_name` varchar(200), `expected` varchar(10), `outcome` varchar(10), `message` varchar(500));

DELIMITER //
CREATE PROCEDURE `expect_ok`(IN tname VARCHAR(200), IN stmt TEXT)
BEGIN
  DECLARE msg TEXT DEFAULT NULL;
  DECLARE CONTINUE HANDLER FOR SQLEXCEPTION BEGIN GET DIAGNOSTICS CONDITION 1 msg = MESSAGE_TEXT; END;
  SET @s = stmt; PREPARE p FROM @s; EXECUTE p; DEALLOCATE PREPARE p;
  INSERT INTO `results` VALUES (tname, 'ok', IF(msg IS NULL, 'passed', 'failed'), msg);
END//
CREATE PROCEDURE `expect_fail`(IN tname VARCHAR(200), IN stmt TEXT)
BEGIN
  DECLARE msg TEXT DEFAULT NULL;
  DECLARE CONTINUE HANDLER FOR SQLEXCEPTION BEGIN GET DIAGNOSTICS CONDITION 1 msg = MESSAGE_TEXT; END;
  SET @s = stmt; PREPARE p FROM @s; EXECUTE p; DEALLOCATE PREPARE p;
  INSERT INTO `results` VALUES (tname, 'fail', IF(msg IS NULL, 'failed', 'passed'), msg);
END//
DELIMITER ;

SET @now = '2026-12-18 00:00:00.000000', @ep = 1766016000000, @actor = '0190f1a2-0000-7000-8000-000000000001';
SET @cp = '0190f1a2-0000-7000-8000-0000000000c1';
SET @fp = REPEAT('a', 64);

-- ---------------- Key metadata: valid rows ----------------
CALL expect_ok('counterparty inserted', CONCAT("INSERT INTO security_keys.counterparties (counterparty_id, display_name, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('", @cp, "','Acme Payments','", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_ok('Mode A self encryption key', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, encryption_algorithm, secret_store_provider, secret_key_ref, valid_from_date_time, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000101','customer-pii',1,'AES-256-CTR','hashicorp_vault','vault://kv/customer-pii/v1','", @now, "','", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_ok('Mode B self hybrid KEM key', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, encryption_algorithm, kem_algorithm, secret_store_provider, secret_key_ref, public_key_ref, public_key_fingerprint, valid_from_date_time, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000102','ingest',1,'AES-256-CTR','X25519MLKEM768','aws_secrets_manager','arn:aws:secretsmanager:x:dk','arn:aws:secretsmanager:x:ek','", @fp, "','", @now, "','", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_ok('Counterparty KEM public key', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, key_owner, counterparty_id, encryption_algorithm, kem_algorithm, secret_store_provider, public_key_ref, public_key_fingerprint, valid_from_date_time, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000103','acme-enc',1,'counterparty','", @cp, "','AES-256-CTR','ML-KEM-768','hashicorp_vault','vault://kv/acme/ek','", @fp, "','", @now, "','", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_ok('Self signature key', CONCAT("INSERT INTO security_keys.message_digital_signature_keys (mdsk_id, key_label, key_version, ds_algorithm, secret_store_provider, signing_key_ref, verification_key_ref, public_key_fingerprint, valid_from_date_time, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000201','customer-pii',1,'ML-DSA-65','hashicorp_vault','vault://kv/customer-pii/sk','vault://kv/customer-pii/vk','", @fp, "','", @now, "','", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_ok('Blind-index key', CONCAT("INSERT INTO security_keys.message_blind_index_keys (mbik_id, key_label, key_version, blind_index_algorithm, secret_store_provider, bi_key_ref, valid_from_date_time, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000251','customer-pii',1,'HMAC-SHA512','hashicorp_vault','vault://kv/customer-pii/bi','", @now, "','", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_ok('Counterparty composite verification key', CONCAT("INSERT INTO security_keys.message_digital_signature_keys (mdsk_id, key_label, key_version, key_owner, counterparty_id, ds_algorithm, secret_store_provider, verification_key_ref, public_key_fingerprint, valid_from_date_time, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000202','acme-sig',1,'counterparty','", @cp, "','MLDSA65-Ed25519-SHA512','hashicorp_vault','vault://kv/acme/vk','", @fp, "','", @now, "','", @now, "',", @ep, ",'", @actor, "')"));

-- ---------------- Key metadata: rejected rows ----------------
CALL expect_fail('Unknown algorithm rejected (FK)', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, encryption_algorithm, secret_store_provider, secret_key_ref, valid_from_date_time, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000110','x',1,'AES-128-ECB','hashicorp_vault','r','", @now, "','", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_fail('Counterparty key with secret ref rejected', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, key_owner, counterparty_id, encryption_algorithm, kem_algorithm, secret_store_provider, secret_key_ref, public_key_ref, public_key_fingerprint, valid_from_date_time, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000111','acme-enc',2,'counterparty','", @cp, "','AES-256-CTR','ML-KEM-768','hashicorp_vault','secret!','pk','", @fp, "','", @now, "','", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_fail('Mode A without secret ref rejected', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, encryption_algorithm, secret_store_provider, valid_from_date_time, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000112','y',1,'AES-256-CTR','hashicorp_vault','", @now, "','", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_fail('Mode B without fingerprint rejected', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, encryption_algorithm, kem_algorithm, secret_store_provider, secret_key_ref, public_key_ref, valid_from_date_time, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000113','z',1,'AES-256-CTR','ML-KEM-768','hashicorp_vault','dk','ek','", @now, "','", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_fail('key_version 0 rejected', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, encryption_algorithm, secret_store_provider, secret_key_ref, valid_from_date_time, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000114','v0',0,'AES-256-CTR','hashicorp_vault','r','", @now, "','", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_fail('Counterparty owner without counterparty_id rejected', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, key_owner, encryption_algorithm, kem_algorithm, secret_store_provider, public_key_ref, public_key_fingerprint, valid_from_date_time, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000115','q',1,'counterparty','AES-256-CTR','ML-KEM-768','hashicorp_vault','pk','", @fp, "','", @now, "','", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_fail('Self signature key without signing ref rejected', CONCAT("INSERT INTO security_keys.message_digital_signature_keys (mdsk_id, key_label, key_version, ds_algorithm, secret_store_provider, valid_from_date_time, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000210','s',1,'ML-DSA-65','hashicorp_vault','", @now, "','", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_fail('Blind-index key without key reference rejected', CONCAT("INSERT INTO security_keys.message_blind_index_keys (mbik_id, key_label, key_version, blind_index_algorithm, secret_store_provider, valid_from_date_time, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000252','b',1,'HMAC-SHA512','hashicorp_vault','", @now, "','", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_fail('Blind-index key with non-registry algorithm rejected', CONCAT("INSERT INTO security_keys.message_blind_index_keys (mbik_id, key_label, key_version, blind_index_algorithm, secret_store_provider, bi_key_ref, valid_from_date_time, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000253','b',1,'MD5','hashicorp_vault','r','", @now, "','", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_fail('Duplicate blind-index key version rejected', CONCAT("INSERT INTO security_keys.message_blind_index_keys (mbik_id, org_id, key_label, key_version, blind_index_algorithm, secret_store_provider, bi_key_ref, valid_from_date_time, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000254','0190f1a2-0000-7000-8000-0000000000aa','t',1,'HMAC-SHA512','hashicorp_vault','r','", @now, "','", @now, "',", @ep, ",'", @actor, "'),('0190f1a2-0000-7000-8000-000000000255','0190f1a2-0000-7000-8000-0000000000aa','t',1,'HMAC-SHA512','hashicorp_vault','r','", @now, "','", @now, "',", @ep, ",'", @actor, "')"));

-- ---------------- Audit log: append-only ----------------
CALL expect_ok('Audit event appended', CONCAT("INSERT INTO security_keys.key_lifecycle_audit_log (audit_event_id, event_type, key_label, key_version, actor_sm_memb_id, event_datetime, event_datetime_epoch, prev_row_hash, row_hash) VALUES ('0190f1a2-0000-7000-8000-000000000301','key_version_added','customer-pii',1,'", @actor, "','", @now, "',", @ep, ",'", REPEAT('0',64), "','", REPEAT('1',64), "')"));
CALL expect_fail('Audit log UPDATE rejected', "UPDATE security_keys.key_lifecycle_audit_log SET new_value = 'x'");
CALL expect_fail('Audit log DELETE rejected', "DELETE FROM security_keys.key_lifecycle_audit_log");

-- ---------------- Policy history ----------------
CALL expect_ok('Authority inserted', CONCAT("INSERT INTO security_keys.policy_authorities (authority_id, short_name, name, jurisdiction, authority_type, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000401','NIST','National Institute of Standards and Technology','United States','standards_body','", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_ok('Publication inserted', CONCAT("INSERT INTO security_keys.policy_publications (publication_id, authority_id, short_ref, title, publication_type, publication_category, legal_force, lifecycle_status, publication_date, recorded_at, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000402','0190f1a2-0000-7000-8000-000000000401','NIST IR 8547','Transition to Post-Quantum Cryptography Standards','report','transition_guidance','advisory','final','2026-10-27','", @now, "','", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_ok('Rule inserted', CONCAT("INSERT INTO security_keys.publication_algorithm_rules (rule_id, publication_id, algorithm_id, rule_status, effective_from, source_reference, recorded_at, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000403','0190f1a2-0000-7000-8000-000000000402','Ed25519','acceptable','2024-08-13','Table 2','", @now, "','", @actor, "')"));
CALL expect_ok('Superseding rule inserted', CONCAT("INSERT INTO security_keys.publication_algorithm_rules (rule_id, publication_id, algorithm_id, rule_status, effective_from, source_reference, supersedes_rule_id, recorded_at, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000404','0190f1a2-0000-7000-8000-000000000402','Ed25519','deprecated','2031-01-01','Table 2','0190f1a2-0000-7000-8000-000000000403','", @now, "','", @actor, "')"));
CALL expect_fail('Second superseding row for the same rule rejected', CONCAT("INSERT INTO security_keys.publication_algorithm_rules (rule_id, publication_id, algorithm_id, rule_status, effective_from, source_reference, supersedes_rule_id, recorded_at, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000405','0190f1a2-0000-7000-8000-000000000402','Ed25519','disallowed','2036-01-01','Table 2','0190f1a2-0000-7000-8000-000000000403','", @now, "','", @actor, "')"));
CALL expect_fail('Rule UPDATE rejected', "UPDATE security_keys.publication_algorithm_rules SET rule_status = 'approved'");
CALL expect_fail('Rule DELETE rejected', "DELETE FROM security_keys.publication_algorithm_rules");
INSERT INTO `results` SELECT 'Current-rules view shows only the superseding rule', 'ok',
  IF((SELECT COUNT(*) FROM security_keys.v_current_publication_algorithm_rules) = 1
     AND (SELECT rule_status FROM security_keys.v_current_publication_algorithm_rules) = 'deprecated', 'passed', 'failed'), NULL;
CALL expect_ok('Profile inserted', CONCAT("INSERT INTO security_keys.crypto_policy_profiles (profile_id, profile_name, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000502','NIST_FIPS','", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_fail('Tenant assignment without org_id rejected', CONCAT("INSERT INTO security_keys.crypto_policy_profile_assignments (assignment_id, profile_id, subject_type, effective_from, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000503','0190f1a2-0000-7000-8000-000000000502','tenant','", @now, "','", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_fail('Profile enabling a non-registry algorithm rejected', CONCAT("INSERT INTO security_keys.crypto_policy_profile_algorithm_settings (profile_id, algorithm_id, enabled, last_updated_datetime, last_updated_datetime_epoch, last_updated_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000502','MD5',1,'", @now, "',", @ep, ",'", @actor, "')"));

-- ---------------- Operations and erasure ----------------
CALL expect_fail('Searchable field without normalization rule rejected', CONCAT("INSERT INTO security_keys.field_crypto_policies (field_policy_id, service_name, table_name, column_name, classification, key_label, blind_index_mode, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000601','payments','customers','email','sensitive_searchable','customer-pii','standalone','", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_ok('Searchable field policy inserted', CONCAT("INSERT INTO security_keys.field_crypto_policies (field_policy_id, service_name, table_name, column_name, classification, key_label, blind_index_mode, normalization_rule, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000602','payments','customers','email','sensitive_searchable','customer-pii','standalone','nfc_trim_lower','", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_fail('Rotation to a lower version rejected', CONCAT("INSERT INTO security_keys.rotation_jobs (rotation_job_id, key_label, from_key_version, to_key_version, source_replica_ref, target_database_ref, triggered_by_sm_memb_id, created_datetime, created_datetime_epoch) VALUES ('0190f1a2-0000-7000-8000-000000000701','customer-pii',2,1,'replica','target','", @actor, "','", @now, "',", @ep, ")"));
CALL expect_fail('Legal hold without reason rejected', CONCAT("INSERT INTO security_subject_keys.data_subject_keys (subject_key_id, data_subject_id, key_label, wrapping_key_version, wrapped_key, legal_hold, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000801','0190f1a2-0000-7000-8000-0000000008ff','customer-pii',1,'AAAA',1,'", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_ok('Erasure event appended', CONCAT("INSERT INTO security_keys.data_subject_erasure_events (erasure_event_id, data_subject_id, outcome, request_ref, actor_sm_memb_id, event_datetime, event_datetime_epoch) VALUES ('0190f1a2-0000-7000-8000-000000000901','0190f1a2-0000-7000-8000-0000000008ff','executed','DSR-1','", @actor, "','", @now, "',", @ep, ")"));
CALL expect_fail('Erasure event DELETE rejected', "DELETE FROM security_keys.data_subject_erasure_events");

-- ---------------- Current state & history (09_history.sql) ----------------
CALL expect_fail('Active key with valid_to set rejected', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, encryption_algorithm, secret_store_provider, secret_key_ref, valid_from_date_time, valid_to_date_time, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000120','h',1,'AES-256-CTR','hashicorp_vault','r','", @now, "','2026-12-19 00:00:00','", @now, "',", @ep, ",'", @actor, "')"));
CALL expect_fail('Disabled key without valid_to rejected', "UPDATE security_keys.message_encryption_keys SET is_active_status = 'disabled' WHERE mek_id = '0190f1a2-0000-7000-8000-000000000101'");
SET @pqca_audit_event_id = '0190f1a2-0000-7000-8000-000000000302';
CALL expect_ok('Key retired with status disabled and valid_to', "UPDATE security_keys.message_encryption_keys SET is_active_status = 'disabled', valid_to_date_time = '2026-12-19 00:00:00' WHERE mek_id = '0190f1a2-0000-7000-8000-000000000101'");
SET @pqca_audit_event_id = NULL;
INSERT INTO `results` SELECT 'History holds insert and update snapshots', 'ok',
  IF((SELECT GROUP_CONCAT(CONCAT(change_type, ':', is_active_status) ORDER BY history_seq) FROM security_keys.message_encryption_keys_history WHERE mek_id = '0190f1a2-0000-7000-8000-000000000101') = 'insert:active,update:disabled', 'passed', 'failed'), NULL;
INSERT INTO `results` SELECT 'History row linked to audit event', 'ok',
  IF((SELECT audit_event_id FROM security_keys.message_encryption_keys_history WHERE mek_id = '0190f1a2-0000-7000-8000-000000000101' AND change_type = 'update') = '0190f1a2-0000-7000-8000-000000000302', 'passed', 'failed'), NULL;
CALL expect_fail('Key metadata DELETE rejected', "DELETE FROM security_keys.message_encryption_keys WHERE mek_id = '0190f1a2-0000-7000-8000-000000000101'");
CALL expect_fail('History UPDATE rejected', "UPDATE security_keys.message_encryption_keys_history SET key_label = 'x'");
CALL expect_fail('History DELETE rejected', "DELETE FROM security_keys.message_encryption_keys_history");
CALL expect_ok('Field policy deleted', "DELETE FROM security_keys.field_crypto_policies WHERE field_policy_id = '0190f1a2-0000-7000-8000-000000000602'");
INSERT INTO `results` SELECT 'Delete snapshot recorded for non-key table', 'ok',
  IF((SELECT COUNT(*) FROM security_keys.field_crypto_policies_history WHERE field_policy_id = '0190f1a2-0000-7000-8000-000000000602' AND change_type = 'delete') = 1, 'passed', 'failed'), NULL;
INSERT INTO `results` SELECT 'No history table for data_subject_keys', 'ok',
  IF((SELECT COUNT(*) FROM information_schema.tables WHERE table_name LIKE 'data_subject_keys%history%') = 0, 'passed', 'failed'), NULL;

SELECT `outcome`, COUNT(*) AS tests FROM `results` GROUP BY `outcome`;
SELECT `test_name`, `expected`, `outcome`, `message` FROM `results` WHERE `outcome` <> 'passed';
