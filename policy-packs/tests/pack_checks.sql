-- =============================================================================
-- PQC Agility — policy pack checks for pqca-core (state after 2026.12.6)
-- Run after schema/mysql/01-09 and either (a) 2026.12.6 alone or (b) 2026.12.0, 2026.12.1, 2026.12.2,
-- 2026.12.3, 2026.12.4, 2026.12.5, then 2026.12.6 (upgrade path). Importing any pack twice must not change any count.
-- Every row must show 'passed'.
-- =============================================================================
DROP DATABASE IF EXISTS `pqca_pack_tests`;
-- Explicit collations: the schema's tables use utf8mb4_0900_ai_ci, while MariaDB 12 defaults to
-- utf8mb4_uca1400_ai_ci for the server and the connection (comparing the two fails).
SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;
CREATE DATABASE `pqca_pack_tests` DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE `pqca_pack_tests`;
CREATE TABLE `results` (`test_name` varchar(200), `outcome` varchar(10));
DELIMITER //
CREATE PROCEDURE `expect_true`(IN tname VARCHAR(200), IN cond BOOLEAN)
BEGIN INSERT INTO `results` VALUES (tname, IF(cond, 'passed', 'failed')); END//
-- Applicable rule for a publication and algorithm on a date: the non-superseded rule with
-- the latest effective_from on or before that date (Blueprint Section 7.4).
CREATE FUNCTION `rule_on`(pub VARCHAR(100), alg VARCHAR(64), d DATE) RETURNS VARCHAR(30) READS SQL DATA
BEGIN
  RETURN (SELECT r.rule_status FROM security_keys.v_current_publication_algorithm_rules r
          JOIN security_keys.policy_publications p ON p.publication_id = r.publication_id
          JOIN security_keys.crypto_algorithm_registry a ON a.algorithm_id = r.algorithm_id
          WHERE p.short_ref = pub AND a.algorithm_name = alg AND r.effective_from <= d
          ORDER BY r.effective_from DESC LIMIT 1);
END//
CREATE FUNCTION `recommendation_on`(pub VARCHAR(100), alg VARCHAR(64), d DATE) RETURNS VARCHAR(30) READS SQL DATA
BEGIN
  RETURN (SELECT r.recommendation FROM security_keys.v_current_publication_algorithm_rules r
          JOIN security_keys.policy_publications p ON p.publication_id = r.publication_id
          JOIN security_keys.crypto_algorithm_registry a ON a.algorithm_id = r.algorithm_id
          WHERE p.short_ref = pub AND a.algorithm_name = alg AND r.effective_from <= d
          ORDER BY r.effective_from DESC LIMIT 1);
END//
DELIMITER ;

CALL expect_true('2026.12.6 recorded as a data pack', (SELECT COUNT(*) FROM security_keys.crypto_policy_data_packs WHERE pack_version = '2026.12.6') = 1);
CALL expect_true('Every preloaded profile has minimum security category 3, except AU_ASD at 5',
  (SELECT COUNT(*) FROM security_keys.crypto_policy_profiles WHERE is_preloaded = 1 AND profile_name <> 'AU_ASD' AND minimum_security_category <> 3) = 0
  AND (SELECT minimum_security_category FROM security_keys.crypto_policy_profiles WHERE profile_name = 'AU_ASD') = 5);
CALL expect_true('No enabled cipher, KEM, signature, or key wrap is below its profile minimum category',
  (SELECT COUNT(*) FROM security_keys.crypto_policy_profile_algorithm_settings s
     JOIN security_keys.crypto_policy_profiles p USING (profile_id) JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id)
     WHERE s.enabled = 1 AND a.algorithm_type IN ('cipher','kem','signature','key_wrap') AND a.nist_security_category < p.minimum_security_category) = 0);
CALL expect_true('SLH-DSA-SHA2-128s is disabled in every preloaded profile',
  (SELECT COUNT(*) FROM security_keys.crypto_policy_profile_algorithm_settings s JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id)
     WHERE a.algorithm_name = 'SLH-DSA-SHA2-128s' AND s.enabled = 1) = 0);
CALL expect_true('Hash categories follow NIST IR 8547 Table 8 (collision)',
  (SELECT COUNT(*) FROM security_keys.crypto_algorithm_registry WHERE algorithm_type = 'hash'
     AND ((algorithm_name, nist_security_category) IN (('SHA-256', 2), ('SHA-384', 4), ('SHA-512', 5)))) = 3);
CALL expect_true('Every enabled algorithm is permitted by a publication its profile follows',
  (SELECT COUNT(*) FROM security_keys.crypto_policy_profile_algorithm_settings s
   WHERE s.enabled = 1 AND NOT EXISTS (
     SELECT 1 FROM security_keys.v_current_publication_algorithm_rules r
     JOIN security_keys.crypto_policy_profile_publications pp ON pp.publication_id = r.publication_id AND pp.profile_id = s.profile_id
     WHERE r.algorithm_id = s.algorithm_id AND r.effective_from <= '2026-12-18'
       AND r.rule_status IN ('approved', 'acceptable', 'approved_hybrid_only'))) = 0);
CALL expect_true('EU_BSI_HYBRID follows NIST IR 8547',
  (SELECT COUNT(*) FROM security_keys.crypto_policy_profile_publications pp JOIN security_keys.crypto_policy_profiles p USING (profile_id)
   JOIN security_keys.policy_publications pub USING (publication_id) WHERE p.profile_name = 'EU_BSI_HYBRID' AND pub.short_ref = 'NIST IR 8547') = 1);
CALL expect_true('13 authorities', (SELECT COUNT(*) FROM security_keys.policy_authorities) = 13);
CALL expect_true('23 publications', (SELECT COUNT(*) FROM security_keys.policy_publications) = 23);
CALL expect_true('96 algorithm rules stored, 95 current (one superseded)',
  (SELECT COUNT(*) FROM security_keys.publication_algorithm_rules) = 96
  AND (SELECT COUNT(*) FROM security_keys.v_current_publication_algorithm_rules) = 95);
CALL expect_true('41 milestones stored, 39 current (two superseded)',
  (SELECT COUNT(*) FROM security_keys.publication_milestones) = 41
  AND (SELECT COUNT(*) FROM security_keys.v_current_publication_milestones) = 39);
CALL expect_true('19 requirements stored, 16 current (three superseded)',
  (SELECT COUNT(*) FROM security_keys.publication_requirements) = 19
  AND (SELECT COUNT(*) FROM security_keys.v_current_publication_requirements) = 16);
CALL expect_true('7 preloaded profiles', (SELECT COUNT(*) FROM security_keys.crypto_policy_profiles WHERE is_preloaded = 1) = 7);
CALL expect_true('Every profile has a setting for every registry algorithm',
  (SELECT COUNT(*) FROM security_keys.crypto_policy_profile_algorithm_settings) = 7 * (SELECT COUNT(*) FROM security_keys.crypto_algorithm_registry));
CALL expect_true('Every preloaded profile and every setting version has a history snapshot',
  (SELECT COUNT(*) FROM security_keys.crypto_policy_profiles_history) = 7
  AND (SELECT COUNT(*) FROM security_keys.crypto_policy_profile_algorithm_settings s WHERE NOT EXISTS (
    SELECT 1 FROM security_keys.crypto_policy_profile_algorithm_settings_history h
    WHERE h.profile_id = s.profile_id AND h.algorithm_id = s.algorithm_id AND h.record_version = s.record_version AND h.enabled = s.enabled)) = 0
  AND (SELECT COUNT(*) FROM security_keys.crypto_policy_profile_algorithm_settings_history) =
      (SELECT SUM(record_version) FROM security_keys.crypto_policy_profile_algorithm_settings));
CALL expect_true('MLDSA87-ECDSA-P384-SHA512 is disabled in every preloaded profile',
  (SELECT COUNT(*) FROM security_keys.crypto_policy_profile_algorithm_settings s JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id)
   WHERE a.algorithm_name = 'MLDSA87-ECDSA-P384-SHA512' AND s.enabled = 1) = 0);
CALL expect_true('No component-only, verify-only, or non-supported algorithm is enabled',
  (SELECT COUNT(*) FROM security_keys.crypto_policy_profile_algorithm_settings s JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id)
   WHERE s.enabled = 1 AND (a.selectable_standalone = 0 OR a.legacy_verify_only = 1 OR a.registry_status <> 'supported')) = 0);
CALL expect_true('Standalone Ed25519 and RSA-4096 are verify-only',
  (SELECT COUNT(*) FROM security_keys.crypto_algorithm_registry WHERE algorithm_name IN ('Ed25519', 'RSA-4096') AND legacy_verify_only = 1) = 2);
CALL expect_true('Identifiers are lowercase UUIDv8',
  (SELECT COUNT(*) FROM security_keys.policy_publications WHERE NOT (publication_id REGEXP '^[0-9a-f]{8}-[0-9a-f]{4}-8[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')) = 0);
-- (publication_id is ascii_bin, so REGEXP is case-sensitive on MySQL and MariaDB alike.)
CALL expect_true('Every publication records provenance', (SELECT COUNT(*) FROM security_keys.policy_publications WHERE verification_status IS NULL) = 0);

-- Rule resolution over time (NIST IR 8547, Table 2)
CALL expect_true('Ed25519 acceptable on 2027-01-01', rule_on('NIST IR 8547', 'Ed25519', '2027-01-01') = 'acceptable');
CALL expect_true('Ed25519 deprecated on 2031-01-01', rule_on('NIST IR 8547', 'Ed25519', '2031-01-01') = 'deprecated');
CALL expect_true('Ed25519 disallowed on 2036-01-01', rule_on('NIST IR 8547', 'Ed25519', '2036-01-01') = 'disallowed');
CALL expect_true('RSA-4096 still acceptable on 2030-12-31', rule_on('NIST IR 8547', 'RSA-4096', '2030-12-31') = 'acceptable');
CALL expect_true('Hybrid KEM acceptable under NIST IR 8547', rule_on('NIST IR 8547', 'X25519MLKEM768', '2040-01-01') = 'acceptable');
CALL expect_true('ML-KEM-768 approved under FIPS 203', rule_on('FIPS 203', 'ML-KEM-768', '2026-12-18') = 'approved');
CALL expect_true('No rule for XChaCha20 in any publication', (SELECT COUNT(*) FROM security_keys.publication_algorithm_rules r JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id) WHERE a.algorithm_name = 'XCHACHA20') = 0);

-- Milestones and profiles
CALL expect_true('Earliest key-establishment deadline for NIST_FIPS is 2030-12-31',
  (SELECT MIN(m.due_date) FROM security_keys.v_current_publication_milestones m
   JOIN security_keys.crypto_policy_profile_publications pp ON pp.publication_id = m.publication_id
   JOIN security_keys.crypto_policy_profiles pr ON pr.profile_id = pp.profile_id
   WHERE pr.profile_name = 'NIST_FIPS' AND m.milestone_type = 'key_establishment_migrated') = '2030-12-31');
CALL expect_true('Year-precision milestones stored as 31 December',
  (SELECT COUNT(*) FROM security_keys.publication_milestones WHERE due_date_precision = 'year' AND DATE_FORMAT(due_date, '%m-%d') <> '12-31') = 0);
CALL expect_true('NIST_FIPS requires validated modules', (SELECT require_validated_module FROM security_keys.crypto_policy_profiles WHERE profile_name = 'NIST_FIPS') = 1);
CALL expect_true('XChaCha20 disabled in every preloaded profile',
  (SELECT COUNT(*) FROM security_keys.crypto_policy_profile_algorithm_settings s JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id) WHERE a.algorithm_name = 'XCHACHA20' AND s.enabled = 1) = 0);
CALL expect_true('EU_BSI_HYBRID disables standalone ML-KEM and enables the hybrid KEM',
  (SELECT s.enabled FROM security_keys.crypto_policy_profile_algorithm_settings s JOIN security_keys.crypto_policy_profiles p USING (profile_id) JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id) WHERE p.profile_name = 'EU_BSI_HYBRID' AND a.algorithm_name = 'ML-KEM-768') = 0
  AND (SELECT s.enabled FROM security_keys.crypto_policy_profile_algorithm_settings s JOIN security_keys.crypto_policy_profiles p USING (profile_id) JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id) WHERE p.profile_name = 'EU_BSI_HYBRID' AND a.algorithm_name = 'X25519MLKEM768') = 1);
CALL expect_true('RBI profile follows the proposed Q-SAFE report as not yet in force',
  (SELECT p.legal_force FROM security_keys.policy_publications p JOIN security_keys.crypto_policy_profile_publications pp USING (publication_id) JOIN security_keys.crypto_policy_profiles pr USING (profile_id) WHERE pr.profile_name = 'RBI' AND p.short_ref = 'RBI Q-SAFE Report') = 'not_yet_in_force');

-- India (2026.12.5)
CALL expect_true('The corrected Q-SAFE entry supersedes the first one',
  (SELECT COUNT(*) FROM security_keys.policy_publications n JOIN security_keys.policy_publications o ON n.supersedes_publication_id = o.publication_id
   WHERE n.short_ref = 'RBI Q-SAFE Report' AND o.short_ref = 'RBI Q-SAFE') = 1);
CALL expect_true('No current milestone or requirement belongs to the superseded Q-SAFE entry',
  (SELECT COUNT(*) FROM security_keys.v_current_publication_milestones m JOIN security_keys.policy_publications p USING (publication_id) WHERE p.short_ref = 'RBI Q-SAFE') = 0
  AND (SELECT COUNT(*) FROM security_keys.v_current_publication_requirements q JOIN security_keys.policy_publications p USING (publication_id) WHERE p.short_ref = 'RBI Q-SAFE') = 0);
CALL expect_true('DST roadmap: critical infrastructure by 2029, other enterprises by 2033, advisory',
  (SELECT MAX(m.due_date) FROM security_keys.v_current_publication_milestones m JOIN security_keys.policy_publications p USING (publication_id) WHERE p.short_ref = 'DST Quantum-Safe Roadmap' AND m.milestone_id IN
     (SELECT milestone_id FROM security_keys.publication_milestones WHERE scope LIKE 'Critical information infrastructure%')) = '2029-12-31'
  AND (SELECT MAX(m.due_date) FROM security_keys.v_current_publication_milestones m JOIN security_keys.policy_publications p USING (publication_id) WHERE p.short_ref = 'DST Quantum-Safe Roadmap') = '2033-12-31'
  AND (SELECT COUNT(*) FROM security_keys.v_current_publication_milestones m JOIN security_keys.policy_publications p USING (publication_id) WHERE p.short_ref = 'DST Quantum-Safe Roadmap') = 6
  AND (SELECT legal_force FROM security_keys.policy_publications WHERE short_ref = 'DST Quantum-Safe Roadmap') = 'advisory');
CALL expect_true('CERT-In CIAD-2026-0063 recommends ML-KEM-1024 and ML-DSA-87',
  recommendation_on('CERT-In CIAD-2026-0063', 'ML-KEM-1024', '2026-12-23') = 'recommended' AND recommendation_on('CERT-In CIAD-2026-0063', 'ML-DSA-87', '2026-12-23') = 'recommended');
CALL expect_true('RBI profile follows the DST roadmap and the CERT-In advisory',
  (SELECT COUNT(*) FROM security_keys.policy_publications p JOIN security_keys.crypto_policy_profile_publications pp USING (publication_id) JOIN security_keys.crypto_policy_profiles pr USING (profile_id) WHERE pr.profile_name = 'RBI' AND p.short_ref IN ('DST Quantum-Safe Roadmap', 'CERT-In CIAD-2026-0063')) = 2);
CALL expect_true('RBI defaults unchanged: ML-KEM-768 and ML-DSA-65',
  (SELECT a.algorithm_name FROM security_keys.crypto_policy_profile_defaults d JOIN security_keys.crypto_policy_profiles p USING (profile_id) JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id) WHERE p.profile_name = 'RBI' AND d.purpose = 'kem') = 'ML-KEM-768'
  AND (SELECT a.algorithm_name FROM security_keys.crypto_policy_profile_defaults d JOIN security_keys.crypto_policy_profiles p USING (profile_id) JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id) WHERE p.profile_name = 'RBI' AND d.purpose = 'signature') = 'ML-DSA-65');

-- Australia, Canada and TLS (2026.12.6)
CALL expect_true('AU_ASD defaults: ML-KEM-1024, ML-DSA-87, SHA-512',
  (SELECT a.algorithm_name FROM security_keys.crypto_policy_profile_defaults d JOIN security_keys.crypto_policy_profiles p USING (profile_id) JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id) WHERE p.profile_name = 'AU_ASD' AND d.purpose = 'kem') = 'ML-KEM-1024'
  AND (SELECT a.algorithm_name FROM security_keys.crypto_policy_profile_defaults d JOIN security_keys.crypto_policy_profiles p USING (profile_id) JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id) WHERE p.profile_name = 'AU_ASD' AND d.purpose = 'signature') = 'ML-DSA-87'
  AND (SELECT a.algorithm_name FROM security_keys.crypto_policy_profile_defaults d JOIN security_keys.crypto_policy_profiles p USING (profile_id) JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id) WHERE p.profile_name = 'AU_ASD' AND d.purpose = 'file_hash') = 'SHA-512');
CALL expect_true('AU_ASD disables ML-KEM-768, ML-DSA-65, the hybrid KEM, SHA-256 and KMAC256',
  (SELECT s.enabled FROM security_keys.crypto_policy_profile_algorithm_settings s JOIN security_keys.crypto_policy_profiles p USING (profile_id) JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id) WHERE p.profile_name = 'AU_ASD' AND a.algorithm_name = 'ML-KEM-768') = 0 AND (SELECT s.enabled FROM security_keys.crypto_policy_profile_algorithm_settings s JOIN security_keys.crypto_policy_profiles p USING (profile_id) JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id) WHERE p.profile_name = 'AU_ASD' AND a.algorithm_name = 'ML-DSA-65') = 0
  AND (SELECT s.enabled FROM security_keys.crypto_policy_profile_algorithm_settings s JOIN security_keys.crypto_policy_profiles p USING (profile_id) JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id) WHERE p.profile_name = 'AU_ASD' AND a.algorithm_name = 'X25519MLKEM768') = 0 AND (SELECT s.enabled FROM security_keys.crypto_policy_profile_algorithm_settings s JOIN security_keys.crypto_policy_profiles p USING (profile_id) JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id) WHERE p.profile_name = 'AU_ASD' AND a.algorithm_name = 'SHA-256') = 0
  AND (SELECT s.enabled FROM security_keys.crypto_policy_profile_algorithm_settings s JOIN security_keys.crypto_policy_profiles p USING (profile_id) JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id) WHERE p.profile_name = 'AU_ASD' AND a.algorithm_name = 'KMAC256') = 0);
CALL expect_true('ASD: ML-KEM-768 approved through 2030, disallowed from 2031',
  rule_on('ASD ISM Cryptography', 'ML-KEM-768', '2030-12-31') = 'approved' AND rule_on('ASD ISM Cryptography', 'ML-KEM-768', '2031-01-01') = 'disallowed');
CALL expect_true('ASD prefers ML-KEM-1024 and ML-DSA-87',
  recommendation_on('ASD ISM Cryptography', 'ML-KEM-1024', '2026-12-28') = 'recommended_default' AND recommendation_on('ASD ISM Cryptography', 'ML-DSA-87', '2026-12-28') = 'recommended_default');
CALL expect_true('ASD: HKDF-SHA-256 needs verification and has no end date',
  rule_on('ASD ISM Cryptography', 'HKDF-SHA-256', '2040-01-01') = 'approved'
  AND (SELECT r.verification_status FROM security_keys.v_current_publication_algorithm_rules r JOIN security_keys.policy_publications p USING (publication_id) JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id) WHERE p.short_ref = 'ASD ISM Cryptography' AND a.algorithm_name = 'HKDF-SHA-256') = 'needs_verification');
CALL expect_true('CCCS: ECDSA-P384 approved, then hybrid-only from 2036',
  rule_on('CCCS ITSP.40.111', 'ECDSA-P384', '2035-12-31') = 'approved' AND rule_on('CCCS ITSP.40.111', 'ECDSA-P384', '2036-01-01') = 'approved_hybrid_only');
CALL expect_true('Canada roadmap: high-priority systems by 2031, the rest by 2035',
  (SELECT due_date FROM security_keys.v_current_publication_milestones m JOIN security_keys.policy_publications p USING (publication_id) WHERE p.short_ref = 'CCCS ITSM.40.001' AND m.milestone_type = 'migration_completed' ORDER BY due_date LIMIT 1) = '2031-12-31'
  AND (SELECT MAX(m.due_date) FROM security_keys.v_current_publication_milestones m JOIN security_keys.policy_publications p USING (publication_id) WHERE p.short_ref = 'CCCS ITSM.40.001') = '2035-12-31');
CALL expect_true('CA_CCCS follows ITSP.40.111, the roadmap and NIST IR 8547, with NIST defaults',
  (SELECT COUNT(*) FROM security_keys.policy_publications p JOIN security_keys.crypto_policy_profile_publications pp USING (publication_id) JOIN security_keys.crypto_policy_profiles pr USING (profile_id) WHERE pr.profile_name = 'CA_CCCS' AND p.short_ref = 'CCCS ITSP.40.111') = 1 AND (SELECT COUNT(*) FROM security_keys.policy_publications p JOIN security_keys.crypto_policy_profile_publications pp USING (publication_id) JOIN security_keys.crypto_policy_profiles pr USING (profile_id) WHERE pr.profile_name = 'CA_CCCS' AND p.short_ref = 'CCCS ITSM.40.001') = 1
  AND (SELECT COUNT(*) FROM security_keys.policy_publications p JOIN security_keys.crypto_policy_profile_publications pp USING (publication_id) JOIN security_keys.crypto_policy_profiles pr USING (profile_id) WHERE pr.profile_name = 'CA_CCCS' AND p.short_ref = 'NIST IR 8547') = 1 AND (SELECT a.algorithm_name FROM security_keys.crypto_policy_profile_defaults d JOIN security_keys.crypto_policy_profiles p USING (profile_id) JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id) WHERE p.profile_name = 'CA_CCCS' AND d.purpose = 'kem') = 'ML-KEM-768');
CALL expect_true('BSI: TLS 1.2 until the end of 2031, followed by EU_BSI_HYBRID',
  (SELECT MAX(m.due_date) FROM security_keys.v_current_publication_milestones m JOIN security_keys.policy_publications p USING (publication_id) WHERE p.short_ref = 'BSI TR-02102-2') = '2031-12-31' AND (SELECT COUNT(*) FROM security_keys.policy_publications p JOIN security_keys.crypto_policy_profile_publications pp USING (publication_id) JOIN security_keys.crypto_policy_profiles pr USING (profile_id) WHERE pr.profile_name = 'EU_BSI_HYBRID' AND p.short_ref = 'BSI TR-02102-2') = 1);
CALL expect_true('NIST_FIPS follows SP 800-52r2 and UK_NCSC follows the NCSC TLS guidance',
  (SELECT COUNT(*) FROM security_keys.policy_publications p JOIN security_keys.crypto_policy_profile_publications pp USING (publication_id) JOIN security_keys.crypto_policy_profiles pr USING (profile_id) WHERE pr.profile_name = 'NIST_FIPS' AND p.short_ref = 'NIST SP 800-52r2') = 1 AND (SELECT COUNT(*) FROM security_keys.policy_publications p JOIN security_keys.crypto_policy_profile_publications pp USING (publication_id) JOIN security_keys.crypto_policy_profiles pr USING (profile_id) WHERE pr.profile_name = 'UK_NCSC' AND p.short_ref = 'NCSC Using TLS') = 1);

-- Recommendations (2026.12.1)
CALL expect_true('NIST IR 8547 recommends ML-KEM-768 as the default', recommendation_on('NIST IR 8547', 'ML-KEM-768', '2026-12-18') = 'recommended_default');
CALL expect_true('Recommendation does not change approval status', rule_on('NIST IR 8547', 'ML-KEM-768', '2026-12-18') = 'acceptable');
CALL expect_true('No recommendation recorded where a publication makes none', recommendation_on('NIST IR 8547', 'ML-KEM-1024', '2026-12-18') = 'none');
CALL expect_true('Superseding rule points at the rule it replaces',
  (SELECT COUNT(*) FROM security_keys.publication_algorithm_rules WHERE supersedes_rule_id IS NOT NULL) = 1);

-- Profile defaults (2026.12.1)
CALL expect_true('Every profile has a default for each of the 8 purposes', (SELECT COUNT(*) FROM security_keys.crypto_policy_profile_defaults) = 56);
CALL expect_true('Every default has a history snapshot', (SELECT COUNT(*) FROM security_keys.crypto_policy_profile_defaults_history) = 56);
CALL expect_true('Every default is enabled in its profile',
  (SELECT COUNT(*) FROM security_keys.crypto_policy_profile_defaults d JOIN security_keys.crypto_policy_profile_algorithm_settings s USING (profile_id, algorithm_id) WHERE s.enabled = 0) = 0);
CALL expect_true('Every default matches its purpose',
  (SELECT COUNT(*) FROM security_keys.crypto_policy_profile_defaults d JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id)
   WHERE a.algorithm_type <> CASE d.purpose WHEN 'blind_index' THEN 'mac' WHEN 'file_hash' THEN 'hash' ELSE d.purpose END) = 0);
CALL expect_true('NIST_FIPS defaults: ML-KEM-768 and ML-DSA-65',
  (SELECT a.algorithm_name FROM security_keys.crypto_policy_profile_defaults d JOIN security_keys.crypto_policy_profiles p USING (profile_id) JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id) WHERE p.profile_name = 'NIST_FIPS' AND d.purpose = 'kem') = 'ML-KEM-768'
  AND (SELECT a.algorithm_name FROM security_keys.crypto_policy_profile_defaults d JOIN security_keys.crypto_policy_profiles p USING (profile_id) JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id) WHERE p.profile_name = 'NIST_FIPS' AND d.purpose = 'signature') = 'ML-DSA-65');
CALL expect_true('EU_BSI_HYBRID defaults: hybrid KEM and composite signature',
  (SELECT a.algorithm_name FROM security_keys.crypto_policy_profile_defaults d JOIN security_keys.crypto_policy_profiles p USING (profile_id) JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id) WHERE p.profile_name = 'EU_BSI_HYBRID' AND d.purpose = 'kem') = 'X25519MLKEM768'
  AND (SELECT a.algorithm_name FROM security_keys.crypto_policy_profile_defaults d JOIN security_keys.crypto_policy_profiles p USING (profile_id) JOIN security_keys.crypto_algorithm_registry a USING (algorithm_id) WHERE p.profile_name = 'EU_BSI_HYBRID' AND d.purpose = 'signature') = 'MLDSA65-Ed25519-SHA512');

SELECT `outcome`, COUNT(*) AS tests FROM `results` GROUP BY `outcome`;
SELECT `test_name` FROM `results` WHERE `outcome` <> 'passed';
