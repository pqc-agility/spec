-- =============================================================================
-- PQC Agility — Reference MySQL Schema (Blueprint v8.2)
-- 05: Algorithm registry seed (library data, authority-neutral)
-- =============================================================================
-- Sizes are in bytes. Hybrid/composite components are listed in their fixed order.
-- Endorsement by authorities is NOT recorded here; it lives in publication_algorithm_rules.
-- Composite labels follow RFC 10073; verify against the published RFC text before release.
-- =============================================================================
USE `security_keys`;

INSERT INTO `crypto_algorithm_registry`
 (`algorithm_id`,`algorithm_type`,`pqc_mode`,`display_name`,`standard_reference`,`nist_security_category`,
  `key_bytes`,`public_key_bytes`,`ciphertext_bytes`,`shared_secret_bytes`,`signature_bytes`,`signature_max_bytes`,`iv_bytes`,`output_bytes`,
  `components_json`,`combiner`,`composite_label`,`required_capability`,`selectable_standalone`,`legacy_verify_only`,`registry_status`,`added_in_library_version`,`notes`)
VALUES
-- Ciphers (encryption step)
('AES-256-CTR','cipher','symmetric','AES-256 in CTR mode','FIPS 197; SP 800-38A',5, 32,NULL,NULL,NULL,NULL,NULL,16,NULL, NULL,NULL,NULL,'cipher:aes-256-ctr',1,0,'supported','1.0.0','Default cipher'),
('XCHACHA20','cipher','symmetric','XChaCha20 stream cipher','draft-irtf-cfrg-xchacha',NULL, 32,NULL,NULL,NULL,NULL,NULL,24,NULL, NULL,NULL,NULL,'cipher:xchacha20',1,0,'supported','1.0.0','Not endorsed by NIST or BSI baselines; disabled in every preloaded profile'),
-- Key encapsulation
('ML-KEM-768','kem','pure_pqc','ML-KEM-768','FIPS 203',3, NULL,1184,1088,32,NULL,NULL,NULL,NULL, NULL,'KEM_DEK:v1 (HKDF-SHA-256)',NULL,'kem:ml-kem-768',1,0,'supported','1.0.0','Default KEM'),
('ML-KEM-1024','kem','pure_pqc','ML-KEM-1024','FIPS 203',5, NULL,1568,1568,32,NULL,NULL,NULL,NULL, NULL,'KEM_DEK:v1 (HKDF-SHA-256)',NULL,'kem:ml-kem-1024',1,0,'supported','1.0.0',NULL),
('X25519','kem','classical','X25519 (component only)','RFC 7748',NULL, NULL,32,32,32,NULL,NULL,NULL,NULL, NULL,NULL,NULL,'kem:x25519',0,0,'supported','1.0.0','Usable only inside a hybrid KEM'),
('X25519MLKEM768','kem','hybrid','Hybrid X25519 + ML-KEM-768','FIPS 203; RFC 7748; NIST IR 8547 §3.2.1; SP 800-56C',3, NULL,1216,1120,32,NULL,NULL,NULL,NULL,
  JSON_ARRAY('ML-KEM-768','X25519'),'KEM_DEK:v1 (HKDF-SHA-256), Z'' = Z_MLKEM || Z_X25519',NULL,'kem:hybrid:x25519mlkem768',1,0,'supported','1.0.0','Ciphertext = ML-KEM ciphertext || X25519 ephemeral public key'),
('X-WING','kem','hybrid','X-Wing (ML-KEM-768 + X25519)','draft-connolly-cfrg-xwing-kem',3, NULL,1216,1120,32,NULL,NULL,NULL,NULL,
  JSON_ARRAY('ML-KEM-768','X25519'),'X-Wing combiner, then KEM_DEK:v1',NULL,'kem:hybrid:xwing',1,0,'candidate','1.0.0','Candidate until finalized'),
('HQC-KEM','kem','pure_pqc','HQC','Selected by NIST; FIPS pending',NULL, NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL, NULL,'KEM_DEK:v1 (HKDF-SHA-256)',NULL,'kem:hqc',1,0,'candidate','1.0.0','Sizes recorded when the FIPS is published'),
-- Signatures
('ML-DSA-65','signature','pure_pqc','ML-DSA-65','FIPS 204',3, NULL,1952,NULL,NULL,3309,NULL,NULL,NULL, NULL,NULL,NULL,'sig:ml-dsa-65',1,0,'supported','1.0.0','Default signature; context string empty'),
('ML-DSA-87','signature','pure_pqc','ML-DSA-87','FIPS 204',5, NULL,2592,NULL,NULL,4627,NULL,NULL,NULL, NULL,NULL,NULL,'sig:ml-dsa-87',1,0,'supported','1.0.0','Context string empty'),
('SLH-DSA-SHA2-128s','signature','pure_pqc','SLH-DSA-SHA2-128s','FIPS 205',1, NULL,32,NULL,NULL,7856,NULL,NULL,NULL, NULL,NULL,NULL,'sig:slh-dsa-sha2-128s',1,0,'supported','1.0.0',NULL),
('SLH-DSA-SHA2-192s','signature','pure_pqc','SLH-DSA-SHA2-192s','FIPS 205',3, NULL,48,NULL,NULL,16224,NULL,NULL,NULL, NULL,NULL,NULL,'sig:slh-dsa-sha2-192s',1,0,'supported','1.0.0',NULL),
('SLH-DSA-SHA2-256s','signature','pure_pqc','SLH-DSA-SHA2-256s','FIPS 205',5, NULL,64,NULL,NULL,29792,NULL,NULL,NULL, NULL,NULL,NULL,'sig:slh-dsa-sha2-256s',1,0,'supported','1.0.0',NULL),
('Ed25519','signature','classical','Ed25519','FIPS 186-5; RFC 8032',NULL, NULL,32,NULL,NULL,64,NULL,NULL,NULL, NULL,NULL,NULL,'sig:ed25519',1,0,'supported','1.0.0','Quantum-vulnerable; deprecated after 2030 under NIST IR 8547'),
('Ed448','signature','classical','Ed448 (component only)','FIPS 186-5; RFC 8032',NULL, NULL,57,NULL,NULL,114,NULL,NULL,NULL, NULL,NULL,NULL,'sig:ed448',0,0,'supported','1.0.0','Usable only inside a composite signature'),
('ECDSA-P384','signature','classical','ECDSA P-384 (component only)','FIPS 186-5',NULL, NULL,97,NULL,NULL,NULL,104,NULL,NULL, NULL,NULL,NULL,'sig:ecdsa-p384',0,0,'supported','1.0.0','Usable only inside a composite signature; DER-encoded'),
('RSA-4096','signature','classical','RSA-4096 (legacy verification)','FIPS 186-5',NULL, NULL,NULL,NULL,NULL,512,NULL,NULL,NULL, NULL,NULL,NULL,'sig:rsa-4096',1,1,'supported','1.0.0','Verify-only, for data signed before migration'),
('MLDSA65-Ed25519-SHA512','signature','hybrid','Composite ML-DSA-65 + Ed25519 (SHA-512)','RFC 10073',3, NULL,1984,NULL,NULL,3373,NULL,NULL,NULL,
  JSON_ARRAY('ML-DSA-65','Ed25519'),'RFC 10073; PH = SHA-512; ctx empty','COMPSIG-MLDSA65-Ed25519-SHA512','sig:composite:mldsa65-ed25519-sha512',1,0,'supported','1.0.0','Default hybrid signature'),
('MLDSA87-ECDSA-P384-SHA512','signature','hybrid','Composite ML-DSA-87 + ECDSA P-384 (SHA-512)','RFC 10073',5, NULL,2689,NULL,NULL,NULL,4731,NULL,NULL,
  JSON_ARRAY('ML-DSA-87','ECDSA-P384'),'RFC 10073; PH = SHA-512; ctx empty','COMPSIG-MLDSA87-ECDSA-P384-SHA512','sig:composite:mldsa87-ecdsa-p384-sha512',1,0,'supported','1.0.0',NULL),
('MLDSA87-Ed448-SHAKE256','signature','hybrid','Composite ML-DSA-87 + Ed448 (SHAKE256)','RFC 10073',5, NULL,2649,NULL,NULL,4741,NULL,NULL,NULL,
  JSON_ARRAY('ML-DSA-87','Ed448'),'RFC 10073; PH = SHAKE256/64; ctx empty','COMPSIG-MLDSA87-Ed448-SHAKE256','sig:composite:mldsa87-ed448-shake256',1,0,'supported','1.0.0',NULL),
-- MACs (signature/MAC step and blind indexes)
('HMAC-SHA256','mac','symmetric','HMAC-SHA-256','FIPS 198-1; FIPS 180-4',NULL, 32,NULL,NULL,NULL,NULL,NULL,NULL,32, NULL,NULL,NULL,'mac:hmac-sha256',1,0,'supported','1.0.0',NULL),
('HMAC-SHA384','mac','symmetric','HMAC-SHA-384','FIPS 198-1; FIPS 180-4',NULL, 48,NULL,NULL,NULL,NULL,NULL,NULL,48, NULL,NULL,NULL,'mac:hmac-sha384',1,0,'supported','1.0.0',NULL),
('HMAC-SHA512','mac','symmetric','HMAC-SHA-512','FIPS 198-1; FIPS 180-4',NULL, 64,NULL,NULL,NULL,NULL,NULL,NULL,64, NULL,NULL,NULL,'mac:hmac-sha512',1,0,'supported','1.0.0','Default blind-index MAC'),
('KMAC256','mac','symmetric','KMAC256 (512-bit output)','SP 800-185',NULL, 32,NULL,NULL,NULL,NULL,NULL,NULL,64, NULL,NULL,NULL,'mac:kmac256',1,0,'supported','1.0.0',NULL),
-- Key derivation, key wrap, hashes
('HKDF-SHA-256','kdf','symmetric','HKDF with SHA-256','SP 800-56C; RFC 5869',NULL, NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL, NULL,NULL,NULL,'kdf:hkdf-sha256',1,0,'supported','1.0.0','Used by KEM_DEK:v1'),
('AES-256-KW','key_wrap','symmetric','AES-256 Key Wrap','SP 800-38F; RFC 3394',5, 32,NULL,NULL,NULL,NULL,NULL,NULL,40, NULL,NULL,NULL,'wrap:aes-256-kw',1,0,'supported','1.0.0','Wraps Mode C subject keys; 40-byte output for a 32-byte key'),
('SHA-512','hash','symmetric','SHA-512','FIPS 180-4',NULL, NULL,NULL,NULL,NULL,NULL,NULL,NULL,64, NULL,NULL,NULL,'hash:sha512',1,0,'supported','1.0.0','Fixed for FILE:v1'),
('SHA-384','hash','symmetric','SHA-384','FIPS 180-4',NULL, NULL,NULL,NULL,NULL,NULL,NULL,NULL,48, NULL,NULL,NULL,'hash:sha384',1,0,'supported','1.0.0',NULL),
('SHA-256','hash','symmetric','SHA-256','FIPS 180-4',NULL, NULL,NULL,NULL,NULL,NULL,NULL,NULL,32, NULL,NULL,NULL,'hash:sha256',1,0,'supported','1.0.0','Public-key fingerprints');
