-- =============================================================================
-- PQC Agility — schema smoke tests (run after 01-09 on a disposable MySQL 8.4 instance)
-- Verifies constraints, foreign keys, collations, views, and history versioning.
-- Output: one summary row per outcome; every test must show 'passed'.
-- Role and grant behaviour is checked separately (see README.md).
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
CREATE PROCEDURE `expect_true`(IN tname VARCHAR(200), IN cond BOOLEAN)
BEGIN
  INSERT INTO `results` VALUES (tname, 'ok', IF(cond, 'passed', 'failed'), NULL);
END//
DELIMITER ;

-- Common values
SET @now = '2026-12-18 00:00:00.000000', @ep = 1766016000000, @actor = '0190f1a2-0000-7000-8000-000000000001';
SET @cp = '0190f1a2-0000-7000-8000-0000000000c1', @fp = REPEAT('a', 64);
SET @aud = CONCAT("'", @now, "',", @ep, ",'", @actor, "'");                 -- created_datetime, epoch, created_by
SELECT algorithm_id INTO @aes    FROM security_keys.crypto_algorithm_registry WHERE algorithm_name = 'AES-256-CTR';
SELECT algorithm_id INTO @mlkem  FROM security_keys.crypto_algorithm_registry WHERE algorithm_name = 'ML-KEM-768';
SELECT algorithm_id INTO @hybkem FROM security_keys.crypto_algorithm_registry WHERE algorithm_name = 'X25519MLKEM768';
SELECT algorithm_id INTO @mldsa  FROM security_keys.crypto_algorithm_registry WHERE algorithm_name = 'ML-DSA-65';
SELECT algorithm_id INTO @comp   FROM security_keys.crypto_algorithm_registry WHERE algorithm_name = 'MLDSA65-Ed25519-SHA512';
SELECT algorithm_id INTO @hmac   FROM security_keys.crypto_algorithm_registry WHERE algorithm_name = 'HMAC-SHA512';
SELECT algorithm_id INTO @ed     FROM security_keys.crypto_algorithm_registry WHERE algorithm_name = 'Ed25519';

-- ---------------- Registry ----------------
CALL expect_true('Registry seeded with 29 entries and unique names',
  (SELECT COUNT(*) FROM security_keys.crypto_algorithm_registry) = 29 AND (SELECT COUNT(DISTINCT algorithm_name) FROM security_keys.crypto_algorithm_registry) = 29);
CALL expect_fail('Registry rejects duplicate algorithm_name',
  "INSERT INTO security_keys.crypto_algorithm_registry (algorithm_id, algorithm_name, algorithm_type, pqc_mode, display_name, standard_reference, required_capability, added_in_library_version) VALUES ('0190f1a2-0000-7000-8000-0000000000e1','AES-256-CTR','cipher','symmetric','dup','x','x','1.0.0')");
CALL expect_fail('Registry rejects uppercase UUID',
  "INSERT INTO security_keys.crypto_algorithm_registry (algorithm_id, algorithm_name, algorithm_type, pqc_mode, display_name, standard_reference, required_capability, added_in_library_version) VALUES ('0190F1A2-0000-7000-8000-0000000000E2','NEW-ALG','cipher','symmetric','x','x','x','1.0.0')");

-- ---------------- Key metadata: valid rows ----------------
CALL expect_ok('Counterparty inserted', CONCAT("INSERT INTO security_keys.counterparties (counterparty_id, partner_org_id, display_name, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('", @cp, "','0190f1a2-7e00-7c44-9d55-0123456789ab','Acme Payments',", @aud, ")"));
CALL expect_fail('Counterparty partner_org_id must be a lowercase UUID', CONCAT("INSERT INTO security_keys.counterparties (counterparty_id, partner_org_id, display_name, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-0000000000c2','0190F1A2-7E00-7C44-9D55-0123456789AB','Upper',", @aud, ")"));
CALL expect_fail('Counterparty partner_org_id unique per holding organization', CONCAT("INSERT INTO security_keys.counterparties (counterparty_id, org_id, partner_org_id, display_name, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-0000000000c3','0190f1a2-7b3c-7d4e-8f50-123456789abc','0190f1a2-7e00-7c44-9d55-0123456789ac','A',", @aud, "), ('0190f1a2-0000-7000-8000-0000000000c4','0190f1a2-7b3c-7d4e-8f50-123456789abc','0190f1a2-7e00-7c44-9d55-0123456789ac','B',", @aud, ")"));
CALL expect_ok('Mode A self encryption key', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, encryption_algorithm_id, secret_store_provider, secret_key_ref, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000101','customer-pii',1,'", @aes, "','hashicorp_vault','vault://kv/customer-pii/v1',", @aud, ")"));
CALL expect_ok('Mode A key with a subject KEK (Mode C)', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, encryption_algorithm_id, secret_store_provider, secret_key_ref, subject_kek_ref, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000104','patient-pii',1,'", @aes, "','openbao','vault://kv/patient-pii/v1/dek','vault://kv/patient-pii/v1/kek',", @aud, ")"));
CALL expect_fail('Subject KEK equal to the data key rejected', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, encryption_algorithm_id, secret_store_provider, secret_key_ref, subject_kek_ref, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000105','patient-pii',2,'", @aes, "','openbao','vault://kv/same','vault://kv/same',", @aud, ")"));
CALL expect_fail('Subject KEK on a Mode B key rejected', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, encryption_algorithm_id, kem_algorithm_id, secret_store_provider, secret_key_ref, public_key_ref, public_key_fingerprint, subject_kek_ref, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000106','ingest',2,'", @aes, "','", @hybkem, "','aws_secrets_manager','arn:dk2','arn:ek2','", @fp, "','arn:kek2',", @aud, ")"));
CALL expect_ok('Mode B self hybrid KEM key', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, encryption_algorithm_id, kem_algorithm_id, secret_store_provider, secret_key_ref, public_key_ref, public_key_fingerprint, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000102','ingest',1,'", @aes, "','", @hybkem, "','aws_secrets_manager','arn:dk','arn:ek','", @fp, "',", @aud, ")"));
CALL expect_ok('Counterparty KEM public key', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, key_owner, counterparty_id, encryption_algorithm_id, kem_algorithm_id, secret_store_provider, public_key_ref, public_key_fingerprint, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000103','acme-enc',1,'counterparty','", @cp, "','", @aes, "','", @mlkem, "','hashicorp_vault','vault://kv/acme/ek','", @fp, "',", @aud, ")"));
CALL expect_ok('Self signature key', CONCAT("INSERT INTO security_keys.message_digital_signature_keys (mdsk_id, key_label, key_version, ds_algorithm_id, secret_store_provider, signing_key_ref, verification_key_ref, public_key_fingerprint, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000201','customer-pii',1,'", @mldsa, "','hashicorp_vault','vault://kv/customer-pii/sk','vault://kv/customer-pii/vk','", @fp, "',", @aud, ")"));
CALL expect_ok('Blind-index key', CONCAT("INSERT INTO security_keys.message_blind_index_keys (mbik_id, key_label, key_version, blind_index_algorithm_id, secret_store_provider, bi_key_ref, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000251','customer-pii',1,'", @hmac, "','hashicorp_vault','vault://kv/customer-pii/bi',", @aud, ")"));
CALL expect_ok('Counterparty composite verification key', CONCAT("INSERT INTO security_keys.message_digital_signature_keys (mdsk_id, key_label, key_version, key_owner, counterparty_id, ds_algorithm_id, secret_store_provider, verification_key_ref, public_key_fingerprint, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000202','acme-sig',1,'counterparty','", @cp, "','", @comp, "','hashicorp_vault','vault://kv/acme/vk','", @fp, "',", @aud, ")"));

-- ---------------- Key metadata: rejected rows ----------------
CALL expect_fail('Unknown algorithm id rejected (FK)', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, encryption_algorithm_id, secret_store_provider, secret_key_ref, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000110','x',1,'0190f1a2-0000-7000-8000-0000000000ff','hashicorp_vault','r',", @aud, ")"));
CALL expect_fail('Algorithm name instead of id rejected', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, encryption_algorithm_id, secret_store_provider, secret_key_ref, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000111','x',1,'AES-256-CTR','hashicorp_vault','r',", @aud, ")"));
CALL expect_fail('Uppercase row UUID rejected', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, encryption_algorithm_id, secret_store_provider, secret_key_ref, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190F1A2-0000-7000-8000-000000000112','x',1,'", @aes, "','hashicorp_vault','r',", @aud, ")"));
CALL expect_fail('Uppercase key_label rejected', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, encryption_algorithm_id, secret_store_provider, secret_key_ref, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000113','Customer-PII',1,'", @aes, "','hashicorp_vault','r',", @aud, ")"));
CALL expect_fail('key_label with spaces rejected', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, encryption_algorithm_id, secret_store_provider, secret_key_ref, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000114','customer pii',1,'", @aes, "','hashicorp_vault','r',", @aud, ")"));
CALL expect_fail('Uppercase fingerprint rejected', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, encryption_algorithm_id, kem_algorithm_id, secret_store_provider, secret_key_ref, public_key_ref, public_key_fingerprint, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000115','fp',1,'", @aes, "','", @mlkem, "','hashicorp_vault','dk','ek','", REPEAT('A', 64), "',", @aud, ")"));
CALL expect_fail('Counterparty key with secret ref rejected', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, key_owner, counterparty_id, encryption_algorithm_id, kem_algorithm_id, secret_store_provider, secret_key_ref, public_key_ref, public_key_fingerprint, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000116','acme-enc',2,'counterparty','", @cp, "','", @aes, "','", @mlkem, "','hashicorp_vault','secret','pk','", @fp, "',", @aud, ")"));
CALL expect_fail('Mode A without secret ref rejected', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, encryption_algorithm_id, secret_store_provider, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000117','y',1,'", @aes, "','hashicorp_vault',", @aud, ")"));
CALL expect_fail('Mode B without fingerprint rejected', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, encryption_algorithm_id, kem_algorithm_id, secret_store_provider, secret_key_ref, public_key_ref, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000118','z',1,'", @aes, "','", @mlkem, "','hashicorp_vault','dk','ek',", @aud, ")"));
CALL expect_fail('key_version 0 rejected', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, encryption_algorithm_id, secret_store_provider, secret_key_ref, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000119','v0',0,'", @aes, "','hashicorp_vault','r',", @aud, ")"));
CALL expect_fail('Duplicate key_label/key_version for one tenant rejected', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, org_id, key_label, key_version, encryption_algorithm_id, secret_store_provider, secret_key_ref, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000120','0190f1a2-0000-7000-8000-0000000000aa','t',1,'", @aes, "','hashicorp_vault','r',", @aud, "),('0190f1a2-0000-7000-8000-000000000121','0190f1a2-0000-7000-8000-0000000000aa','t',1,'", @aes, "','hashicorp_vault','r',", @aud, ")"));
CALL expect_fail('Counterparty owner without counterparty_id rejected', CONCAT("INSERT INTO security_keys.message_encryption_keys (mek_id, key_label, key_version, key_owner, encryption_algorithm_id, kem_algorithm_id, secret_store_provider, public_key_ref, public_key_fingerprint, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000122','q',1,'counterparty','", @aes, "','", @mlkem, "','hashicorp_vault','pk','", @fp, "',", @aud, ")"));
CALL expect_fail('Self signature key without signing ref rejected', CONCAT("INSERT INTO security_keys.message_digital_signature_keys (mdsk_id, key_label, key_version, ds_algorithm_id, secret_store_provider, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000210','s',1,'", @mldsa, "','hashicorp_vault',", @aud, ")"));
CALL expect_fail('Blind-index key without key reference rejected', CONCAT("INSERT INTO security_keys.message_blind_index_keys (mbik_id, key_label, key_version, blind_index_algorithm_id, secret_store_provider, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000252','b',1,'", @hmac, "','hashicorp_vault',", @aud, ")"));

-- ---------------- Collation behaviour ----------------
CALL expect_true('key_label lookup is case-sensitive (ascii_bin)',
  (SELECT COUNT(*) FROM security_keys.message_encryption_keys WHERE key_label = 'CUSTOMER-PII') = 0
  AND (SELECT COUNT(*) FROM security_keys.message_encryption_keys WHERE key_label = 'customer-pii') = 1);
CALL expect_ok('Sidecar envelope with Base64 blind index', CONCAT("INSERT INTO app_service_example.crypto_envelopes (envelope_id, service_name, table_name, record_pk, column_name, key_label, key_version, value_ds, value_bi, created_datetime, created_datetime_epoch) VALUES ('0190f1a2-0000-7000-8000-000000000a01','payments','customers','1001','email','customer-pii',1,'sig','aBcD==','", @now, "',", @ep, ")"));
CALL expect_true('Base64 blind-index lookup is case-sensitive (ascii_bin)',
  (SELECT COUNT(*) FROM app_service_example.crypto_envelopes WHERE value_bi = 'AbCd==') = 0
  AND (SELECT COUNT(*) FROM app_service_example.crypto_envelopes WHERE value_bi = 'aBcD==') = 1);
CALL expect_true('Human-readable text uses utf8mb4_0900_ai_ci',
  (SELECT collation_name FROM information_schema.columns WHERE table_schema = 'security_keys' AND table_name = 'counterparties' AND column_name = 'display_name') = 'utf8mb4_0900_ai_ci');

-- ---------------- Current state & history ----------------
CALL expect_ok('History snapshot v1 written by application', CONCAT("INSERT INTO security_keys.message_encryption_keys_history (history_id, change_type, changed_datetime, changed_datetime_epoch, changed_by_sm_memb_id, mek_id, key_label, key_version, encryption_algorithm_id, secret_store_provider, secret_key_ref, is_active_status, record_version, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000b01','insert','", @now, "',", @ep, ",'", @actor, "','0190f1a2-0000-7000-8000-000000000101','customer-pii',1,'", @aes, "','hashicorp_vault','vault://kv/customer-pii/v1','active',1,", @aud, ")"));
CALL expect_ok('Key retired: status change increments record_version', "UPDATE security_keys.message_encryption_keys SET is_active_status = 'disabled', record_version = record_version + 1 WHERE mek_id = '0190f1a2-0000-7000-8000-000000000101'");
CALL expect_ok('History snapshot v2 written by application', CONCAT("INSERT INTO security_keys.message_encryption_keys_history (history_id, change_type, changed_datetime, changed_datetime_epoch, changed_by_sm_memb_id, mek_id, key_label, key_version, encryption_algorithm_id, secret_store_provider, secret_key_ref, is_active_status, record_version, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000b02','update','", @now, "',", @ep, ",'", @actor, "','0190f1a2-0000-7000-8000-000000000101','customer-pii',1,'", @aes, "','hashicorp_vault','vault://kv/customer-pii/v1','disabled',2,", @aud, ")"));
CALL expect_fail('Second snapshot for the same record_version rejected', CONCAT("INSERT INTO security_keys.message_encryption_keys_history (history_id, change_type, changed_datetime, changed_datetime_epoch, changed_by_sm_memb_id, mek_id, key_label, key_version, encryption_algorithm_id, secret_store_provider, secret_key_ref, is_active_status, record_version, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000b03','update','", @now, "',", @ep, ",'", @actor, "','0190f1a2-0000-7000-8000-000000000101','customer-pii',1,'", @aes, "','hashicorp_vault','vault://kv/customer-pii/v1','disabled',2,", @aud, ")"));
CALL expect_true('Current row matches its latest snapshot',
  (SELECT k.record_version = h.record_version AND k.is_active_status = h.is_active_status
   FROM security_keys.message_encryption_keys k
   JOIN security_keys.message_encryption_keys_history h ON h.mek_id = k.mek_id
   WHERE k.mek_id = '0190f1a2-0000-7000-8000-000000000101' ORDER BY h.record_version DESC LIMIT 1));
CALL expect_true('Key tables carry no validity-period columns',
  (SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = 'security_keys' AND table_name IN ('message_encryption_keys','message_digital_signature_keys','message_blind_index_keys') AND column_name IN ('valid_from_date_time','valid_to_date_time')) = 0);
CALL expect_true('No triggers in any schema database',
  (SELECT COUNT(*) FROM information_schema.triggers WHERE trigger_schema IN ('security_keys','security_subject_keys','security_keys_dev','app_service_example')) = 0);
CALL expect_true('No history table for data_subject_keys',
  (SELECT COUNT(*) FROM information_schema.tables WHERE table_name LIKE 'data_subject_keys%history%') = 0);

-- ---------------- Audit chain ----------------
CALL expect_ok('First audit event appended', CONCAT("INSERT INTO security_keys.key_lifecycle_audit_log (audit_event_id, event_type, key_label, key_version, actor_sm_memb_id, event_datetime, event_datetime_epoch, prev_row_hash, row_hash) VALUES ('0190f1a2-0000-7000-8000-000000000301','key_version_added','customer-pii',1,'", @actor, "','", @now, "',", @ep, ",'", REPEAT('0',64), "','", REPEAT('1',64), "')"));
CALL expect_fail('Fork in audit chain rejected (same predecessor)', CONCAT("INSERT INTO security_keys.key_lifecycle_audit_log (audit_event_id, event_type, actor_sm_memb_id, event_datetime, event_datetime_epoch, prev_row_hash, row_hash) VALUES ('0190f1a2-0000-7000-8000-000000000302','status_changed','", @actor, "','", @now, "',", @ep, ",'", REPEAT('0',64), "','", REPEAT('2',64), "')"));
CALL expect_ok('Second audit event chained to the first', CONCAT("INSERT INTO security_keys.key_lifecycle_audit_log (audit_event_id, event_type, actor_sm_memb_id, event_datetime, event_datetime_epoch, prev_row_hash, row_hash) VALUES ('0190f1a2-0000-7000-8000-000000000303','status_changed','", @actor, "','", @now, "',", @ep, ",'", REPEAT('1',64), "','", REPEAT('3',64), "')"));
CALL expect_true('Chain head initialised', (SELECT last_row_hash FROM security_keys.audit_chain_head WHERE chain_name = 'key_lifecycle_audit_log') = REPEAT('0', 64));

-- ---------------- Policy history ----------------
CALL expect_ok('Authority inserted', CONCAT("INSERT INTO security_keys.policy_authorities (authority_id, short_name, name, jurisdiction, authority_type, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000401','NIST','National Institute of Standards and Technology','United States','standards_body',", @aud, ")"));
CALL expect_ok('Publication inserted', CONCAT("INSERT INTO security_keys.policy_publications (publication_id, authority_id, short_ref, title, publication_type, publication_category, legal_force, lifecycle_status, publication_date, recorded_at, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000402','0190f1a2-0000-7000-8000-000000000401','NIST IR 8547','Transition to Post-Quantum Cryptography Standards','report','transition_guidance','advisory','final','2026-10-27','", @now, "',", @aud, ")"));
CALL expect_ok('Rule inserted', CONCAT("INSERT INTO security_keys.publication_algorithm_rules (rule_id, publication_id, algorithm_id, rule_status, effective_from, source_reference, recorded_at, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000403','0190f1a2-0000-7000-8000-000000000402','", @ed, "','acceptable','2024-08-13','Table 2','", @now, "','", @actor, "')"));
CALL expect_ok('Superseding rule inserted', CONCAT("INSERT INTO security_keys.publication_algorithm_rules (rule_id, publication_id, algorithm_id, rule_status, effective_from, source_reference, supersedes_rule_id, recorded_at, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000404','0190f1a2-0000-7000-8000-000000000402','", @ed, "','deprecated','2031-01-01','Table 2','0190f1a2-0000-7000-8000-000000000403','", @now, "','", @actor, "')"));
CALL expect_fail('Second superseding row for the same rule rejected', CONCAT("INSERT INTO security_keys.publication_algorithm_rules (rule_id, publication_id, algorithm_id, rule_status, effective_from, source_reference, supersedes_rule_id, recorded_at, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000405','0190f1a2-0000-7000-8000-000000000402','", @ed, "','disallowed','2036-01-01','Table 2','0190f1a2-0000-7000-8000-000000000403','", @now, "','", @actor, "')"));
CALL expect_true('Current-rules view shows only the superseding rule',
  (SELECT COUNT(*) FROM security_keys.v_current_publication_algorithm_rules) = 1
  AND (SELECT rule_status FROM security_keys.v_current_publication_algorithm_rules) = 'deprecated');
CALL expect_ok('Profile inserted', CONCAT("INSERT INTO security_keys.crypto_policy_profiles (profile_id, profile_name, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000502','NIST_FIPS',", @aud, ")"));
CALL expect_fail('Tenant assignment without org_id rejected', CONCAT("INSERT INTO security_keys.crypto_policy_profile_assignments (assignment_id, profile_id, subject_type, effective_from, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000503','0190f1a2-0000-7000-8000-000000000502','tenant','", @now, "',", @aud, ")"));
CALL expect_fail('Profile enabling a non-registry algorithm rejected', CONCAT("INSERT INTO security_keys.crypto_policy_profile_algorithm_settings (profile_id, algorithm_id, enabled, last_updated_datetime, last_updated_datetime_epoch, last_updated_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000502','0190f1a2-0000-7000-8000-0000000000ff',1,", @aud, ")"));

-- ---------------- Operations and erasure ----------------
CALL expect_fail('Searchable field without normalization rule rejected', CONCAT("INSERT INTO security_keys.field_crypto_policies (field_policy_id, service_name, table_name, column_name, classification, key_label, blind_index_mode, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000601','payments','customers','email','sensitive_searchable','customer-pii','standalone',", @aud, ")"));
CALL expect_ok('Searchable field policy inserted', CONCAT("INSERT INTO security_keys.field_crypto_policies (field_policy_id, service_name, table_name, column_name, classification, key_label, blind_index_mode, normalization_rule, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000602','payments','customers','email','sensitive_searchable','customer-pii','standalone','nfc_trim_lower',", @aud, ")"));
CALL expect_fail('Rotation to a lower version rejected', CONCAT("INSERT INTO security_keys.rotation_jobs (rotation_job_id, key_label, from_key_version, to_key_version, source_replica_ref, target_database_ref, triggered_by_sm_memb_id, created_datetime, created_datetime_epoch) VALUES ('0190f1a2-0000-7000-8000-000000000701','customer-pii',2,1,'replica','target','", @actor, "','", @now, "',", @ep, ")"));
CALL expect_fail('Legal hold without reason rejected', CONCAT("INSERT INTO security_subject_keys.data_subject_keys (subject_key_id, data_subject_id, key_label, wrapping_key_version, wrapped_key, legal_hold, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000801','0190f1a2-0000-7000-8000-0000000008ff','customer-pii',1,'AAAA',1,", @aud, ")"));
CALL expect_ok('KMS-wrapped subject key (Transit ciphertext) stored', CONCAT("INSERT INTO security_subject_keys.data_subject_keys (subject_key_id, data_subject_id, key_label, wrapping_key_version, wrap_algorithm_name, wrapped_key, created_datetime, created_datetime_epoch, created_by_sm_memb_id) VALUES ('0190f1a2-0000-7000-8000-000000000802','0190f1a2-0000-7000-8000-0000000008fe','patient-pii',1,'KMS-TRANSIT','dmF1bHQ6djE6AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',", @aud, ")"));
CALL expect_ok('Erasure event appended', CONCAT("INSERT INTO security_keys.data_subject_erasure_events (erasure_event_id, data_subject_id, outcome, request_ref, actor_sm_memb_id, event_datetime, event_datetime_epoch) VALUES ('0190f1a2-0000-7000-8000-000000000901','0190f1a2-0000-7000-8000-0000000008ff','executed','DSR-1','", @actor, "','", @now, "',", @ep, ")"));
CALL expect_fail('Duplicate erasure event id rejected', CONCAT("INSERT INTO security_keys.data_subject_erasure_events (erasure_event_id, data_subject_id, outcome, request_ref, actor_sm_memb_id, event_datetime, event_datetime_epoch) VALUES ('0190f1a2-0000-7000-8000-000000000901','0190f1a2-0000-7000-8000-0000000008ff','executed','DSR-1','", @actor, "','", @now, "',", @ep, ")"));

SELECT `outcome`, COUNT(*) AS tests FROM `results` GROUP BY `outcome`;
SELECT `test_name`, `expected`, `outcome`, `message` FROM `results` WHERE `outcome` <> 'passed';
