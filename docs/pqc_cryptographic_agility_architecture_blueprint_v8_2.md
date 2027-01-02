# From Classical Authenticated Encryption to Post-Quantum Cryptographic Agility: A Reference Architecture & Polyglot Library Blueprint (v8.2)

---

### What Changed in v8.2
v8.2 tightens the v8.1 blueprint after a design review. The architecture is unchanged; the changes make implementations interoperable and close gaps in the signed inputs, key lifecycle, and configuration defaults.

| # | Change | Section |
| :--- | :--- | :--- |
| 1 | **Canonical byte encoding (normative):** all cryptographic operations work on raw bytes; `HEX`/`BASE64` applies only at the storage/transport boundary. Signed and MAC'd inputs use length-prefixed fields, with test vectors. | 9.1, Appendix B |
| 2 | **`record_pk` bound into the DB-field `SigInput`**, preventing ciphertext/signature swaps between rows; optional `row_version` against stale-value rollback. | 9.3 |
| 3 | **IV scope restricted to `per_message`**; `iv` and `auth_tag` columns removed from key metadata tables; IV length defined per algorithm (16 bytes for `AES-256-CTR`, 24 bytes for `XCHACHA20`). | 8.2, 9.4, Appendix A |
| 4 | **Encryption step uses stream cipher modes only:** `AES-256-CTR` (default); `XCHACHA20` (24-byte nonce, replacing `ChaCha20`) is supported but disabled in every preloaded policy profile; single-step AEAD modes removed to match the two-step design. | 2, 8.2, 9.2 |
| 5 | **Header algorithm identifiers are a cross-check only**; any mismatch with the metadata store is rejected. | 2, 9.4 |
| 6 | **Per-chunk file MACs / Merkle leaves bind chunk index and a final-chunk flag** against reordering and truncation. | 9.4 |
| 7 | **Key retention:** keys are retained in `disabled` by default; an optional, configuration-gated `destroyed` state is reachable only from `disabled`. | 8.2, 11, Appendix A |
| 8 | **Raw key columns and `database_table` storage are dev/test only.** | 8.2, Appendix A |
| 9 | **Encryption key modes:** a per-purpose symmetric key (database, logs, files…) is the default; a KEM envelope with a per-record data key is optional for cases where the writer must not read. "Forward secrecy" wording corrected. | 8.3, 9.2 |
| 10 | **Signature rationale stated:** auditability — verifiers hold only public keys and cannot forge records. | 2 |
| 11 | **Verification keys resolve only from the metadata store** via `key_label`/`key_version` inside `SigInput`. | 2, 9.3 |
| 12 | **Blind-index field classification** and the value-distribution caveat. | 8.4 |
| 13 | **Access model:** platform-admin key provisioning, read-only runtime access, optional short-lived credentials. | 8.2 |
| 14 | **Pure PQC (recommended default) and hybrid modes** for public-key algorithms (signatures and KEM envelopes), selected per key by configuration to serve different regulatory regimes. | 9.2 |
| 15 | **Rotation onto a separate target database with programmatic validation.** | 11 |
| 16 | **Error handling:** uniform user-facing errors; detailed, secret-free logs with correlation IDs. | 9.6 |
| 17 | **Regulatory references corrected:** TLS 1.3 deadline attributed to EO 14306; Singapore CSA/MAS dates updated; RBI Q-SAFE status clarified as committee recommendations; exact dates and URLs added. | 4.1, 12 |
| 18 | **Lock-step key versions:** encryption, signature, and blind-index keys share one `key_version` per `key_label`; a new version is added to both metadata tables in one transaction. | 2, 8.2, 11 |
| 19 | **Runtime vs. provisioning methods:** the library separates runtime operations from provisioning operations, which use a separate database credential; `compromised_revoked` semantics and key-cache lifetime defined. | 8.2 |
| 20 | **Counterparty (partner) public keys** registered in both metadata tables (`key_owner`, `counterparty_id`, `public_key_fingerprint`); key material held in the secrets store. | 8.2, 9.5, Appendix A |
| 21 | **File encryption format closed out:** header, encrypted chunks, footer with per-chunk hashes and one signature; independent of the storage backend's physical layout. | 9.4 |
| 22 | **Wire channels enabled by configuration** per tenant or partner; envelopes apply to server-to-server traffic. | 5, 9.5 |
| 23 | **Sensitive data in logs** follows the DB-field pattern with a `LOG_FIELD:v1` domain. | 9.7 |
| 24 | **Capability-gated algorithms:** the library checks installed providers at startup and refuses to start if the metadata store references an unavailable algorithm; provider requirements matrix added. | 6.1 |
| 25 | **Sidecar consistency** (same transaction or transactional outbox) and **non-UUID primary keys** for brownfield tables. | 9.1, 10 |
| 26 | **Rotation renamed and clarified:** manually triggered, replica-based, with a controlled (short, planned) cutover window. | 11 |
| 27 | **Zero Trust recommended as the target architecture**; `Cache-Control: no-store` for on-demand sensitive fields. | 5 |
| 28 | **Three-layer algorithm model:** a fixed denylist in code, an authority-neutral algorithm registry, and per-deployment enablement through policy profiles. | 2, 7 |
| 29 | **Data-key derivation for KEM envelopes (`KEM_DEK:v1`):** HKDF-SHA-256 (SP 800-56C two-step KDF) over the shared secret, with a fixed component order for hybrid KEMs; test vector added. | 9.2, Appendix B |
| 30 | **Hybrid scope clarified per NIST IR 8547:** hybrid applies only to key establishment and digital signatures; it is allowed, not required, and is expected to be temporary. AES, HMAC, and KMAC keys have no hybrid form. | 9.2 |
| 31 | **Regulatory mandates, cryptographic baselines & transition guidance:** policy authorities, policy publications classified by category and legal force, dated rules and milestones kept as history, policy profiles, a policy evaluator, transition actions, and versioned policy data packs. | 7 |
| 32 | **Composite signatures per RFC 10073:** hybrid signatures adopt Composite ML-DSA unchanged (`MLDSA65-Ed25519-SHA512` and others), replacing the earlier `HYBRID-ED25519-MLDSA65` name. | 8.2, 9.2 |
| 33 | **Signature construction rules:** the ML-DSA context string is empty; signature bytes are never used as identifiers. | 9.2 |
| 34 | **FIPS-validated deployments:** `require_validated_module` profile setting; the CBOM records the module and its CMVP certificate. | 6.2 |
| 35 | **Compatibility data moved to companion documents:** runtime & provider matrix and FIPS module list, maintained separately as dated reference data. | 6.1, 6.2 |
| 36 | **Sector applicability:** payments, banking and finance, healthcare, government, and personal-data regimes, separating what the blueprint provides from what each organization owns. | 4.2 |
| 37 | **Right to erasure & immutable stores:** immutable stores hold only ciphertext, signatures over ciphertext, and key references; erasure by key version, tenant, or data subject; optional Mode C per-data-subject keys wrapped with AES Key Wrap; legal holds; backup handling. | 9.2, 9.8 |
| 38 | **Choosing a deployment architecture:** criteria for a shared Rust core with FFI bindings versus single-language native implementations. | 6.3 |
| 39 | **Document restructured into three parts:** Part I (architecture & rationale), Part II (normative specification), Part III (reference material); sections renumbered. | All |
| 40 | **Threat model** added. | 3 |
| 41 | **Language scoping:** native and Rust core backends per language, selectable by configuration through a provider chain. | 6.4 |
| 42 | **Wire envelope (`WIRE:v1`) normative:** field order and types for every channel, JSON envelope representation, transport mapping, and receiver verification order; WebTransport datagrams excluded from v1. | 9.5, Appendix B |
| 43 | **File format byte layout normative:** object layout, `FILE_HEADER:v1` and `FILE_FOOTER:v1`; test vectors for files and log fields. | 9.1, 9.4, Appendix B |
| 44 | **Key metadata tables re-validated for PQC agility:** algorithm columns become registry foreign keys; derived and RSA/ECC-era columns removed (`algorithm_type`, `kem_mode`, `pqc_mode`, `key_strength`, `iv_usage_definition_scope`); no secret material in production tables; secrets-store references renamed; database-level `CHECK` constraints for counterparty keys and Modes A/B. | 8.2, Appendix A |
| 45 | **Reference MySQL schema and interface contracts published** as companion files (`schema/mysql/`, `interfaces/`), validated on MySQL 8.4 with behavioural tests; Appendix A now summarizes them. | 7.3, 8.2, Appendix A |
| 46 | **Append-only history uses `supersedes_*_id` on the new row**, so existing rows are never updated; hash-chained key lifecycle audit log (`AUDIT_EVENT:v1`). | 7.3, 9.1 |
| 47 | **Three-table key metadata:** blind-index keys move from the signature table to a dedicated `message_blind_index_keys` table (self keys only, rows only for searchable purposes), completing three-way key isolation at the table level. | 8.2, 11, Appendix A |
| 48 | **Current state & history:** key and configuration tables hold current state, updated in place with stable row identifiers; every change is captured as a full snapshot in an append-only `*_history` table; key tables carry no validity-period columns (state timing comes from history); key metadata is never deleted. | 8.2, Appendix A |
| 49 | **Registry identifiers:** `algorithm_id` is a fixed UUID shipped with the library (identical in every installation); `algorithm_name` is unique and immutable once released, and is the value used in canonical byte formats, configuration, and data packs. | 7.3, 9.2 |
| 50 | **Application-owned identifiers and history:** a pluggable ID generator (UUIDv7 by default, UUIDv8 optional); history snapshots, audit events, and erasure events use application-generated UUID primary keys; history is written by the provisioning layer with a per-row `record_version`; no database triggers; append-only and no-delete rules enforced through grants; out-of-band changes detected by the policy evaluator. | 7.5, 8.1, 8.2 |
| 51 | **Collations:** `ascii_bin` for UUIDs, codes, signed-input identifiers (`key_label` restricted to a lowercase ASCII pattern), and encoded values; `utf8mb4_0900_ai_ci` for human-readable text; porting guide for MariaDB, PostgreSQL, and SQL Server. | Appendix A |
| 52 | **First policy data pack (`pqca-core` 2026.12.0):** canonical JSON with a JSON Schema, generated idempotent MySQL import with deterministic UUIDv8 identifiers, per-fact provenance (`verification_status`) and date precision, rule resolution over time, and five preloaded profiles. | 7.3, 7.4, 7.6 |
| 53 | **Recommendations and profile defaults (`pqca-core` 2026.12.1):** algorithm rules record an authority's own recommendation separately from approval status (NIST IR 8547 recommends ML-KEM-768 as the default); each profile names a default algorithm per purpose for new key versions. | 7.3, 7.4, 9.2 |
| 54 | **Machine-readable conformance vectors and CI:** canonical, identifier, wire-envelope, and policy-resolution suites in `conformance/`, verified by an independent implementation that also cross-checks Appendix B; a CI workflow runs the vectors and the full MySQL suite on every change. | 7.4, Appendix B |
| 55 | **Policy pack 2026.12.2:** `EU_BSI_HYBRID` also follows NIST IR 8547, so its hybrid, composite, and symmetric algorithms are permitted by a followed publication; pack validation checks that every enabled algorithm is permitted. | 7.4 |
| 56 | **Opaque key handles and composed hybrids in the provider contract:** providers hold secret and private keys as handles bound to one algorithm and one provider, offer incremental hashing for streamed files, and take an explicit ML-DSA context; hybrid KEMs and composite signatures are composed by the library, with the validated-module requirement applying to the post-quantum component; the ML-DSA context rule now distinguishes the empty application context from the `Label` that RFC 10073 places inside composites. | 6.2, 9.2; interface contracts 4.2 |
| 57 | **Portable stored-key formats and KMAC256 parameters:** one stored private-key format per algorithm (FIPS 203 expanded ML-KEM keys with the hash check, ML-DSA seeds, FIPS 205 SLH-DSA keys, RFC 8032 seeds, P-384 scalars, and composite and hybrid concatenations), so keys move between cryptographic providers without re-keying; `KMAC256` blind indexes use a 512-bit output and an empty customization string. | 9.2, 9.3 |
| 58 | **Classical algorithms only as hybrid components; registry lifecycle:** new key versions use pure post-quantum or hybrid algorithms; standalone `Ed25519` becomes verify-only like `RSA-4096`; `MLDSA87-ECDSA-P384-SHA512` is opt-in (disabled in every preloaded profile from pack 2026.12.3); `registry_status` gains `deprecated` (no new key versions in any role) before `withdrawn` (removed in a later major release); packs revise preloaded defaults through `setting_revisions`, which never override an organization's own settings. | 7.2, 7.3, 7.6, 9.2 |
| 59 | **RFC 10073 test vectors adopted:** the published vectors for the three registry composites and for ML-DSA-65/87 are part of the conformance suite (`conformance/vectors/external/rfc10073/`); the ECDSA P-384 component private key is stored as the RFC 10073 DER `ECPrivateKey` instead of a raw scalar. | 9.2; conformance |
| 60 | **Sans-I/O execution model:** a synchronous cryptographic core with no I/O (the FFI surface), a cached key resolver, and persistence adapters in synchronous and asynchronous forms; the library never owns or nests an async runtime; business data is persisted by the host. PHP gains native `ML-KEM-768` through `sodium_compat` 2.6. | 6.4; contracts (Execution Model) |
| 61 | **NIST ACVP vectors adopted:** trimmed ACVP vectors for ML-KEM, ML-DSA, and SLH-DSA at the registry's parameter sets join the conformance suite (`conformance/vectors/external/acvp/`). | Conformance |
| 62 | **Blind-index normalization rules defined:** `exact`, `nfc`, `nfc_trim`, `nfc_trim_lower` (NFC, trim, locale-independent Unicode lowercase); unknown rules are rejected. | 8.4 |
| 63 | **`counterparties.partner_org_id`:** the partner's organization identifier on the wire, unique per holding tenant, so `sender_org_id` maps to a registered counterparty (Section 9.5, receiver step 3). | 8.2, 9.5 |
| 64 | **Compound blind index defined:** `BLIND_INDEX_COMPOUND:v1` over the policy's ordered columns, each normalized with the field's rule; conformance vector `blind-index-compound-001`. | 8.4, 9.1, 9.3 |
| 65 | **Mode C key-encryption key:** subject keys are wrapped under a dedicated per-version KEK (`message_encryption_keys.subject_kek_ref`), never under the data key (SP 800-57 key separation); Mode C requires a Mode A label; `IKeyWrapper` port with local and KMS-held adapters. Mode C values are signed as `DB_FIELD_SUBJECT:v1` (binds `data_subject_id` and `subject_key_id`; vector `db-field-subject-001`). | 9.1, 9.2, 9.8 |
| 66 | **KMS-held KEKs:** HashiCorp Vault / OpenBao Transit adapter (`KMS-TRANSIT`) with associated data `SUBJECT_KEK:v1`; `data_subject_keys.wrapped_key` widened to 512 characters for KMS ciphertexts; blocking and asynchronous forms of the ports described in the contracts' Execution Model. | 9.1, 9.2 |
| 67 | **Database-independent audit hashes:** `details_json` is hashed in its RFC 8785 canonical form (integers only) and canonicalized again on verification, so the audit chain verifies on any database and across database versions; vector `audit-details-jcs-001`. | 9.1; contracts 4.4 |
| 68 | **AWS KMS key-encryption keys:** `KMS-AWS` adapter binding wrapped subject keys through the KMS encryption context; FIPS endpoints supported. | 9.2 |
| 69 | **Object-storage range reads:** S3-compatible reader for `FILE:v1` objects, pinned to the object version (`If-Match`), exact-range responses; SigV4 signing shared by the AWS adapters. | 9.4 |
| 70 | **Profile assignment semantics and evaluator findings:** the assignments sharing the latest `effective_from` form a subject's active profile set (tenant over default); new key versions need algorithms enabled and `approved` or `acceptable` under every assigned profile; finding types and de-duplication of open actions specified. | 7.4, 7.5 |
| 71 | **Retention-aware erasure:** application-supplied retention constraints (fixed date, or days after an application-reported trigger, with a basis reference), deferred and scheduled erasure per key label, tombstones that refuse new subject keys until reinstated, and new erasure-event outcomes (`data_subject_retention`, `data_subject_erasure_requests`, `data_subject_tombstones`). | 9.8 |
| 72 | **Storage binding adapters:** values cross the storage port in stored text form, encoded per key version (`output_encoding`, `ds_output_encoding`, `bi_output_encoding`); blind-index lookups use the encoded indexes of every usable version; writes name the row's data subject, so blind indexes can be cleared per erased key label (labels under retention stay searchable); the scheduled erasure job reports erased labels; inline fields may use their own key columns; the inline example keeps `email_bi` nullable. | 9.8, 10 |
| 73 | **Rotation batch reads:** `IRotationSource` reads values of one field still under an older key version in record-key order (keyset paging, normally on a read replica); the engine's `rotateBatch` verifies, decrypts, re-protects under the active target version, checks the new value opens to the same plaintext, and writes to the target binding; failures (erased subjects, altered values) are reported per record; inline tables with a row version counter return the row's current counter. | 10, 11 |
| 74 | **Rotation validation:** the engine validates a rotated field in batches—every target value under the target version, verifying, and opening to the source plaintext (SHA-256 digests compared in memory), and stored blind indexes consistent with a lookup on both sides (a cleared index stays cleared)—and counts values on both sides; the report yields the `rotation_validation_results` rows; rotation keeps blind indexes cleared on erasure cleared. | 9.8, 11 |
| 75 | **Validated-module findings:** each node records what each provider serves after the startup capability check (`crypto_provider_inventory.algorithms_json`: algorithm, role—direct, post-quantum component, classical component—and whether it runs inside a validated module); for profiles with `require_validated_module`, the policy evaluator reports services serving algorithms (or post-quantum components) outside a validated module and key versions using algorithms no observed validated module serves (`validated_module_required`, severity violation). | 6.2, 7.5 |
| 76 | **Identifier generation and representation:** generation is database-independent and storage representation is chosen per adapter (`CHAR(36)`, native `uuid`, `BINARY(16)` in RFC 9562 byte order, BSON `Binary` subtype 4), while every signed and derived input uses the canonical lowercase string; the monotonic UUIDv7 algorithm (RFC 9562 Method 1 with a 26-bit counter across `rand_a` and `rand_b`, 48 random bits, overflow and clock-regression rules; layout vectors); what UUIDv7/UUIDv8 reveal; range-sharded databases use database-side hashing or a bucketed UUIDv8 layout, never UUIDv4. | 8.1 |
| 77 | **Size limits:** normative maximum sizes for plaintext, stored values, signatures, blind indexes, encoded forms, names, record keys, `key_label`, compound indexes, lookups, batches, wire envelopes and payloads, file chunks and footers, and policy packs, checked before decoding, parsing, or cryptographic work. | 9.9 |
| 78 | **Structured security events:** every failure is recorded with its reason code under the correlation ID returned to the caller; successes of protection changes (erasure, legal holds, reinstatement, rewrapping, rotation, validation) are recorded; events never carry plaintext, key material, ciphertext, signatures, blind indexes, or record keys; reason codes aligned across contracts and implementations. | 9.6 |
| 79 | **MariaDB 12.3 LTS:** a schema variant generated from the MySQL reference (format checks with `REGEXP`, `SET DEFAULT ROLE … FOR`), the same smoke tests, grant checks, and pack imports; the MySQL store adapter passes all of its tests, including the adapter conformance scenarios, on MariaDB; explicit collations required because MariaDB 12 defaults to `utf8mb4_uca1400_ai_ci`. | 8 |
| 80 | **PostgreSQL 19:** a schema generated from the MySQL reference (schemas for databases, native `uuid`, `COLLATE "C"` and an ICU case- and accent-insensitive collation, `jsonb`, `UNIQUE NULLS NOT DISTINCT` for application-scope keys), policy-pack imports with typed literals, ported smoke tests, grant checks, and pack checks; a Rust store adapter (prepared statements only, `INSERT … ON CONFLICT` for first writers and sequence advances, TLS with the hybrid X25519MLKEM768 key exchange preferred) passing the adapter conformance scenarios. | 8, 10 |
| 81 | **Adoption paths:** a comparison of the transport baseline (TLS), the storage baseline (TDE, storage and backup encryption), and application-layer protection—what each protects and does not, post-quantum relevance, integrity, erasure, application changes, effort, and owner—and a phased path from configuration-only short-gap measures to long-term protection within modernization programs; TLS 1.2 as a time-limited fallback without post-quantum key exchange. | 1.1, 5 |
| 82 | **Industry practice and readiness levels:** where practice stands (TLS 1.2 legacy without post-quantum key exchange; hybrid TLS 1.3 key exchange as the first step; certificates later; data at rest keeps AES-256; hybrid versus pure by jurisdiction), how this blueprint relates (same algorithms and direction, adds the data layer), and readiness levels 0–4 with completion criteria from configuration-only baselines to long-term agility. | 1.1 |
| 83 | **Industry practice sources and planning:** Section 1.1 statements checked against primary sources and cited in the new Section 12.1 (RFC 9851, RFC 10024, RFC 9954, NSA CNSA 2.0, BSI TR-02102-1, ANSSI, CISA, Microsoft, AWS, Cloudflare, Google Cloud); provider timelines (AWS March 2027, Cloudflare mid-2027 and 2029, Microsoft end of 2027); client-side hybrid support; post-quantum keys in cloud KMS; quarter-by-quarter plans for mid-2027 and end-of-2027 targets; scope by organization size; systems that cannot be upgraded in time; Section 5 names the RFC 10024 groups. | 1.1, 5, 12.1 |
| 84 | **Security categories:** NIST IR 8547 categories explained and mapped to the registry (hashes by collision category; hybrids and composites by their post-quantum component); the weakest public-key algorithm sets a value's category; choosing Category 3 or 5 by protection lifetime and jurisdiction; Mode A's exposure is the key-delivery channel; `minimum_security_category` per profile (default 3) refuses new key versions below it and reports existing ones (`below_minimum_security_category`); policy pack 2026.12.4 sets 3 in every preloaded profile and disables `SLH-DSA-SHA2-128s` by default; conformance vectors list each algorithm's category. | 7.3, 7.4, 7.5, 7.7, 9.2 |
| 85 | **C ABI and the first language binding:** the Rust core's C ABI (`include/pqc_agility.h`) exposes an engine handle (protect and open fields, blind-index queries) and a provisioning handle (key versions, status changes, field policies, profile assignment, policy evaluation, audit-chain verification), each driven by named operations with JSON requests, over the blocking engine and the Rust store adapters; database credentials come only from the environment; returned strings are wiped on free. Python is the first binding, through `cffi` over the C ABI (previously listed as PyO3). | 6.4 |
| 86 | **Language packages:** PQC Agility for \<language\> is a library with one API; *native* and *core* name its backends. Ways to consume (Rust crates directly, language packages, integrations built on them, operating-system distributions). Three layers (formats and rules, cryptography, I/O) and two settings (`crypto.backend` with provider order and per-algorithm pins; `io`). Installation tiers: native-only base install, core as an optional component. Defaults `auto` over what is installed and `io = native`; overrides choose who runs an allowed algorithm and never widen the effective set (registry ∩ profiles ∩ installed backends); fail closed; reported at startup. C ABI forms: engine (available), sans-I/O, provider. Section 6.1 bindings all load the one C ABI; PHP note corrected (X-Wing is in the registry, disabled in preloaded profiles). | 6.1, 6.4 |
| 88 | **C ABI forms available:** sans-I/O (`pqca_core_*`: key sets imported once under an opaque `keys_id`; fields, blind indexes, log fields, Mode C subject fields with verification before the subject key is unwrapped, wire envelopes) and provider (single primitives at security category 3 or above; classical algorithms only inside hybrids and composites; hybrid shared secret in `KEM_DEK:v1` order). Files in the sans-I/O form (sealing, progressive and ranged opening, stream verification); Mode C subject fields and wire envelopes in the engine form, with `key_wrapping` local, Vault Transit, or AWS KMS. | 6.4; contracts (Execution Model) |
| 87 | **Deployment configuration schema** (`interfaces/schemas/deployment-config-v1.schema.json`): one format for the C ABI and every language package (profile, crypto backend, provider order and pins, Rust core providers, required algorithms, validated modules, I/O, database kind and authentication, secrets store, key wrapping, cache, provisioning); environment-specific and secret values only from environment variables named by `env_prefix`; the development store only with the development profile; valid and invalid examples checked in CI. | 6.4 |
| 89 | **CBOM discovery tools re-checked:** language coverage, licensing, and project status of each tool from its own documentation (21 December 2026); scanner validation; the runtime CBOM's scope and what it must not contain. | 4.3 |
| 90 | **Terminology:** cryptographic terms defined in Section 7.1 and used throughout: each algorithm named by its job (encryption, message authentication code, digital signature, key encapsulation, key exchange); "post-quantum hybrid" (the IETF PQ/T hybrid, RFC 9794) instead of "hybrid" alone; Mode B named the public-key envelope. Configuration values are unchanged. | 7.1, 9.2 |
| 91 | **Key encapsulation and authentication are independent choices:** Mode B with a MAC, and Mode A with a signature, are allowed; what each choice provides. | 9.2 |
| 92 | **Store error kinds:** store adapters report each failure by what the caller should do (invalid input, conflict, busy, unavailable, refused, unreadable data), mapped from SQLSTATE, vendor error numbers, and HTTP status; each kind has its own reason code. | contracts 6.1 |
| 93 | **Subject key commitment (Mode C):** each value carries a 32-byte commitment to the subject key, signed in `DB_FIELD_SUBJECT:v2`; a wrong subject key (for example, a swapped wrapped-key row) is refused before decryption instead of producing wrong plaintext. `v1` values still open (setting `subject_values.accept_v1`) and are rewritten as `v2` by the next rotation. | 9.2 |
| 94 | **Signed audit checkpoints:** the audit chain head is signed (`AUDIT_CHECKPOINT:v1`, ML-DSA-65) with a key held in AWS KMS, OpenBao Transit, or a key file kept outside the database, stored append-only in `audit_checkpoints` and copied outside the database; chain verification checks the chain against the checkpoints, so a rebuilt chain is detected. Configured in `audit_checkpoints` (signer and trusted keys). | contracts 4.5 |
| 95 | **Backend support matrix** (`docs/compatibility/backend-support.md`): each feature against each backend, with the status (supported, supported from a version, paid edition only, not supported, not tested) and the evidence; an adapter that meets an unsupported backend fails with an error naming the requirement. Reviewed at each release. | 6.1 |
| 96 | **Counting old Mode C values:** `count_subject_values` counts a Mode C column's values by format (`v2`, `v1`, unverifiable), checking signatures only and unwrapping no subject key, so an operator knows when `subject_values.accept_v1` can be set to `false`. | 9.2 |
| 97 | **The Rust core is installed with every language package and is the default backend** (`crypto.backend` default `core`): the most algorithms and, in most workloads, the highest throughput. A native implementation of an algorithm is offered where the runtime has it and is enabled by configuration, per algorithm or for all; it gives the core's output for the same input and steps (byte for byte with the same randomness, conformance vectors `core-operations-v1`) and each opens what the other produces, so switching backend needs no migration. Replaces the native-only base install. | 6.4 |
| 98 | **Key labels and per-field settings defined:** labels by purpose (one per kind of store first, split by readers, rules, rotation or mode; never per column); three independent settings per field (who decrypts, key scope, storage binding); values store only the key binding, so mode and algorithm changes are new key versions. | 8.5 |
| 99 | **Revocation reaches running engines sooner, and failures are counted:** an application drops cached keys at once (`invalidate_keys`) when it learns of a change, and every engine checks for key changes before each operation (`cache.key_change_check`, on by default): it reads the audit chain head and an erasure counter, and drops the keys changed since, so a change committed before an operation starts is seen by it; the key cache lifetime becomes a security setting, per label if needed (`cache.key_ttl_seconds_by_label`); each engine counts failures by reason and operation (`security_counts`) for the application's monitoring. | 8.2, 9.6 |
| 100 | **Identifiers: UUIDv7 only, stored readable:** every identifier the library creates is a UUIDv7 (the pluggable UUIDv8 generator of change 50 is withdrawn; it was never built). RFC 9562 leaves a UUIDv8 layout to its designer, so its time order cannot be relied on, and finer timestamps would not order identifiers across nodes. Identifiers the application supplies may be any canonical UUID. Storage keeps the identifier readable in consoles and logs: `CHAR(36)` or a native UUID type, never `BINARY(16)` (superseding change 76 on that point). Range-sharded databases distribute UUIDv7 keys by hashing (the bucketed UUIDv8 option is withdrawn). The library creates head rows (audit chain, erasure chain, erasure counter) at first use with surrogate UUID keys; the schema seeds none. | 8.1 |
| 101 | **Erasure event hash chain (`ERASURE_EVENT:v1`):** data-subject erasure events form a second hash chain with the construction of the key lifecycle audit chain: `row_hash = SHA-256(prev_row_hash || canonical event)`, 32 zero bytes before the first event, `UNIQUE (prev_row_hash)` keeping the chain linear, and the last hash kept in `data_subject_erasure_chain_head`. The input carries the event identifier, tenant, data subject, key label, legal hold identifier, outcome, request reference, actor, and event time (vector `erasure-chain-001`). Verification follows the links, recomputes every hash, and requires the last to match the head. Events written before the upgrade that added the chain are counted and not checked; the head records their number and the newest one's time when the library creates it, and verification fails if either changes (an older library writing after the chain began, or a hash removed), or if hashed events exist with no head. The result returns the last hash and event identifier (the head's identifier must be the last event's), to be kept outside the database: removing the newest events and setting the head back to match is visible only against such a copy, whose hash must still be in the chain at its position. | 9.1, 9.8 |
| 102 | **Legal hold records:** each legal hold is a record of its own (`data_subject_legal_holds`) with a library-created UUIDv7, its reason, and who placed and released it and when; a data subject may have several. Its keys stay held while any hold is open, with the reason of the latest open hold. A hold is released by its identifier, or every open hold of the subject at once; each placement and release writes an erasure event naming the hold, so the chain covers which hold each event placed or released. Releasing every hold also releases keys held without a record (placed before the records existed, or through the deprecated engine method), with one event naming no hold. | 9.8 |
| 103 | **Restore replay as an operation:** `replayErasureEvents(since, actor)` verifies the erasure event chain first and replays nothing if it fails; it then deletes again every subject key erased since the backup was taken (a key created after its erasure event is kept) and every key that still has a tombstone, sets legal holds again from the open hold records, and releases keys whose holds were all released since. `since` is Unix microseconds and not later than now; anything else is refused, so a time in milliseconds (as before 0.2.0) or seconds cannot replay nothing or everything. Each data subject whose keys changed gets a `replayed` event under `actor`. Safe to repeat; available in Rust, the C library, and every language package. | 9.8 |
| 104 | **Chain and counter heads, and lock order:** the three head tables (`audit_chain_head`, `data_subject_erasure_chain_head`, `data_subject_erasure_head`) have surrogate UUID keys and unique names; no row is seeded, and the library creates each at first use with its own UUIDv7 (a missing row means an empty chain or no erasure yet). Every transaction that writes an erasure event, the replay included, locks the erasure chain head first, before the request, tombstone, or subject-key rows it changes, so concurrent erasures, hold changes, retention changes, cancellations, reinstatements, and the replay neither deadlock nor interleave. No correctness depends on identifier order: the latest hold and the order of events are taken from stored times, with the identifier only breaking ties. | 8.2, 9.8 |
| 105 | **What a native backend replaces:** a native backend in a language package replaces only the cryptographic primitives of the data operations; provisioning, the audit chain and checkpoints, erasure, legal holds, the replay, the erasure event chain, the key change check, and identifier generation stay in the Rust core in every language. An implementation of any of these elsewhere must reproduce the published vectors byte for byte. | 6.4 |
| 106 | **Legal hold records govern erasure:** an erasure request defers while any hold record of the data subject is open, whatever the keys' flags say; a subject key created while a hold is open starts out held, with the reason of the latest open hold; and the engine's own deletion of subject keys skips held keys and keys of a subject with an open hold, checked on the locked row so that a hold placed concurrently wins. Placing a hold on a subject whose keys are held without a record first records that hold (its reason, time and actor taken from the keys) with its own `hold_placed` event, so a release by identifier never releases a hold that had no record. | 9.8 |
| 107 | **Erasure requests are idempotent and honest:** a request with the same tenant, data subject, label scope and request reference as an earlier pending or completed one returns that request (processed again while pending) instead of creating a second; a completed one counts only while the subject has no keys in that scope, so after a reinstatement and new keys the same reference starts a new request. A request for every label of a data subject with no subject keys and no tombstones erases nothing: it is closed as cancelled, with a `cancelled` event, and reported as not completed. | 9.8 |
| 108 | **The erasure service is the only way to hold, erase and reinstate:** the engine's own `setLegalHold`, `releaseLegalHold`, `eraseDataSubject` and `reinstateDataSubject` wrote no erasure event and applied no retention constraint, and are removed in 0.1.0-beta.14. The replay's tombstone sweep still covers keys that earlier versions erased through them. | 9.8 |
| 109 | **Erasure evidence checked further:** `verifyEventChainWith(previous)` (in Rust `verify_event_chain_with`) takes a report saved from an earlier verification and fails unless its last hash is still the hash of the event at its count, which shows events removed with the head set back. Verification also fails on a hold record with no `hold_placed` event for its tenant and data subject, a closed one with no `hold_released` event with its releasing actor and reference, or an open one with a `hold_released` event; a matching event appended by someone with write access still passes until signed checkpoints. Events after the saved position can be removed without trace. The erasure operator role may update only the columns the library changes: the chain head's last event, last hash and update time, and a hold record's release columns; the record of where the chain began, and who placed a hold, when and why, stay as written. | 9.8 |
| 110 | **"All" is a method of its own in the language packages:** `releaseLegalHold` needs a hold id and `requestErasure` a key label; releasing every hold and erasing every label are `releaseAllLegalHolds` and `requestErasureAllLabels`; `releaseRetention` needs a label, and the rule set without one is released by `releaseSubjectRetention`; `verifyEventChain` takes no report and `verifyEventChainWith` needs one. A missing value (a misspelt key, a failed lookup) is refused with `invalid_request` instead of widening the call, which neither a release of every hold nor an erasure could undo. The index `idx_dsee_legal_hold` (`legal_hold_id`, `outcome`) on the erasure events serves the hold-record check of change 109. | 9.8 |
| 111 | **Signed checkpoints of the erasure event chain:** the erasure operator writes `AUDIT_CHECKPOINT:v1` checkpoints of the erasure event chain (chain name `data_subject_erasure_events`; the last-event field, `last_event_id` from 0.2.0-beta.1, carries the last erasure event; `event_count` counts the chained events) into `data_subject_erasure_checkpoints` (INSERT and SELECT only), signed by the signer of the `audit_checkpoints` configuration, which serves both chains. `verifyEventChain` with checkpoints checks every signature under the trusted keys from configuration, then the chain's hash and last event at each checkpoint's count; a checkpoint of the audit chain, one past the end, or one under an unknown key fails. A removal, addition or rebuild up to the latest checkpoint is caught; events after it are checked only by the hash chain until the next checkpoint (vector `erasure-checkpoint-001`; contracts Section 4.5). | 9.8 |
| 112 | **Checkpoints settled before the native backends (0.2.0-beta.1):** the checkpoint field and both table columns are `last_event_id` for both chains (the signed bytes are unchanged: field names are not signed); the JSON form has exactly ten keys, with `event_count` and `created_datetime_epoch` as JSON integers, and a reader refuses unknown keys and malformed fields, naming the field only. Each trusted key carries one of the five key statuses (`active`, `verify_decrypt_only`, `disabled`, `compromised_revoked`, `destroyed`) and may be limited to one chain; only an active trusted key writes, checked before writing. An optional `erasure_checkpoints` section gives the erasure chain its own signer and keys. A verification can require coverage (`min_checkpoints`, `min_covered_events`), reports the checkpoints checked, the events covered, the checkpoints skipped and the stored checkpoints missing from the copies, and fails on a chain with a second branch; the replay after a restore verifies against checkpoints first. The schema checks the chain name and the signer key id of each checkpoint row. The provisioning and erasure parts record their provider inventory at startup, with the checkpoint signer's connection, so every connection that accepts TLS 1.2 is in the CBOM; a part without a `time_zone` writes a `time_zone_not_set` warning line, and `recordTrigger` refuses an `occurred_on` after today (contracts Section 4.5). |
| 113 | **The same backend settings in every language (0.2.0-beta.2):** `crypto.backend`, `provider_order` and `algorithm_backends` are read, checked and refused the same way everywhere, with the same messages (vectors `backend-map-v1`); in a Rust application the core is the native backend; packages report `backends()` and `providers()` (C ABI operation `providers`); a `native` that reaches the C ABI is refused; `native` does not select a cryptographic module (`core_providers` and `require_validated_module` do). | 6.4 |

### How to Read This Document
* **Part I — Architecture & Rationale (Sections 1–6):** the problem, design principles, threat model, regulatory and sector context, and deployment choices.
* **Part II — Normative Specification (Sections 7–11):** what every implementation must do—policy model, metadata store, canonical byte formats, workflows, storage binding, and rotation.
* **Part III — Reference Material (Section 12 and Appendices):** bibliography, reference DDL, and conformance test vectors.
* Fast-changing reference data (runtime support, FIPS-validated modules) is maintained in companion documents under `docs/compatibility/`.


---

# Part I — Architecture & Rationale

*For enterprise architects, security leaders, and decision makers: why the blueprint is designed as it is, what it protects against, and how it is deployed.*

## 1. Executive Summary & Evolution of the Pattern

In distributed commerce and regulated data exchange—such as transaction workflows between a **Payment Gateway and a Merchant**—**two-step Authenticated Encryption (`Encrypt-then-Sign` / `Encrypt-then-MAC`)** using **strictly separated encryption and signature key pairs** has long served as the gold standard for confidentiality, integrity, and non-repudiation.

Today, organizations face a structural shift: **NIST IR 8547 (October 2026)** (*Transition to Post-Quantum Cryptography Standards*), **Executive Order 14412**, **OMB Memorandum M-26-15**, **India's Reserve Bank of India (RBI) Q-SAFE / SETU framework (December 2026)**, and **European Union** mandates (**Coordinated PQC Roadmap**, **GDPR Art. 32**, **DORA**, **NIS2**, **Cyber Resilience Act**) establish concrete deadlines for cryptographic inventories (CBOM) and migrating away from quantum-vulnerable public-key algorithms (`RSA`, `ECDSA`, `EdDSA`, `DH`, `ECDH`) to protect sensitive data against both immediate breaches and **Harvest Now, Decrypt Later (HNDL)** attacks.

In practice, development and operations teams frequently resist sweeping architectural overhauls—and rightly so when modernization is framed as an all-or-nothing rewrite. Enterprise architects evaluate modernization strategies across multiple dimensions—such as **Domain-Driven Design (DDD)**, **service-oriented or event-driven architectures**, **modularization**, **operational risk reduction**, and **measurable business outcomes**—rather than defaulting to a single architectural style. Organizations need a practical, incremental mechanism to eliminate PQC and data-exposure risks from their **enterprise risk register** *today*, without destabilizing existing core workflows or delaying multi-year modernization programs.

This blueprint defines a **topology-agnostic (Monoliths, Modular Monoliths, Microservices & B2B Gateways), 100% algorithm-agnostic, vendor-agnostic, PQC-ready security architecture** and **reusable polyglot library design** built for seamless adoption from startups and non-profits to regulated global enterprises.

### 1.1 Adoption Paths: Baseline Controls Now, Application-Layer Protection Over Time

Infrastructure controls and application-layer protection solve different problems. The baseline can be raised quickly through configuration; application-layer protection is added service by service, ideally inside modernization programs that are already planned. Neither replaces the other: TLS and storage encryption stay in place after application-layer protection is added.

| | Transport baseline (TLS) | Storage baseline (TDE, storage and backup encryption) | Application-layer protection (this blueprint) |
| :--- | :--- | :--- | :--- |
| **Protects** | Data on the wire between hops; with post-quantum hybrid `X25519MLKEM768` key exchange, against recorded traffic being decrypted later ("harvest now, decrypt later") | Data files, volumes, snapshots, and backup media against theft or loss of the storage itself | Sensitive fields, files, log fields, and partner payloads end to end: ciphertext and signatures wherever the data is copied—tables, replicas, backups, exports, logs, queues, immutable stores |
| **Does not protect** | Data once it reaches an endpoint: databases, logs, caches, message brokers, terminating proxies | Anyone who can query the running database—DBAs, support consoles, diagnostic tools, stolen credentials, SQL injection—or data exported or copied out of it | Data shown to an authorized user through the application (by design); metadata such as row counts and access patterns |
| **Post-quantum relevance** | Key exchange is the exposed part: post-quantum hybrid key exchange exists only in TLS 1.3. TLS 1.2 has no post-quantum key exchange | Bulk encryption is symmetric (AES-256 remains adequate); the protection depends on the key hierarchy and on who can read decrypted data | Post-quantum signatures (ML-DSA, SLH-DSA, RFC 10073 composites) and key encapsulation (ML-KEM, post-quantum hybrid) per field and channel; algorithms change by configuration and controlled rotation (Sections 7, 11) |
| **Integrity and accountability** | Per connection only | None for individual records | Every value signed or MACed and verified before decryption; signatures survive copying and prove a record was not altered (Section 9) |
| **Erasure of one person's data** | Not applicable | Not possible for one person (whole volumes or keys only) | Per-data-subject keys, retention-aware erasure, restore replay (Section 9.8) |
| **Changes to applications** | None (configuration of terminators, clients, and drivers) | None (database or storage configuration) | Code changes per protected field or channel; schema changes for inline binding, none for sidecar binding (Section 10) |
| **Typical effort** | Days to weeks per environment | Days to weeks per database or storage service | Weeks per service for the first fields and channels; full coverage within modernization programs |
| **Owner** | Platform, network, security operations | Database and platform operations | Application teams with security architecture |

**Where industry practice stands (December 2026).** Sources are listed in Section 12.1; provider and government dates change, so check the linked originals before planning against them.
* **TLS 1.2 is legacy, not yet removed.** RFC 9851 (July 2026) puts TLS 1.2 in feature freeze and states that post-quantum cryptography will not be specified for it. TLS 1.2 is not formally deprecated and no major browser or cloud provider has announced a shutdown date; providers are retiring TLS 1.0 and 1.1. US federal direction is TLS 1.3 everywhere (Executive Order 14306: by January 2, 2030; NIST SP 800-52 Rev. 2, with Rev. 3 in preparation). Treat every TLS 1.2 connection as exposed to harvest-now-decrypt-later.
* **Post-quantum hybrid key exchange in TLS 1.3 is the common first step.** RFC 10024 (August 2026, Proposed Standard) defines `X25519MLKEM768`, `SecP256r1MLKEM768`, and `SecP384r1MLKEM1024`; RFC 9954 describes the post-quantum hybrid design. `X25519MLKEM768` is the default in major browsers and current TLS libraries, and it works with existing RSA or ECDSA certificates, so it needs no PKI change. Cloud edges and services support it (AWS reports about 90% of services on public endpoints; Cloudflare reports roughly two-thirds of browser traffic, but only a minority of origin servers). Clients must also offer it: an up-to-date server does not help a client or SDK that only offers classical groups.
* **Certificates and signatures move later.** Authentication cannot be broken retroactively by recording traffic, so providers schedule it after key exchange: Cloudflare plans post-quantum authentication for visitor connections in mid-2027 (Merkle Tree Certificates) and full post-quantum security by 2029; AWS plans to show post-quantum certificate authentication interoperating in the first half of 2027. CISA lists cloud services, browsers and web servers, collaboration software, and disk encryption as product categories where post-quantum key establishment is widely available, and signatures as not yet widely available.
* **Data at rest keeps AES-256; the work is in the key hierarchy.** Bulk encryption (TDE, storage, backups) stays symmetric. Cloud key-management services now offer post-quantum keys: AWS KMS has ML-DSA-44/65/87 and ML-KEM-512/768/1024 (since October 2026) in FIPS 140-3 Level 3 HSMs; Google Cloud KMS has ML-DSA, SLH-DSA, ML-KEM-768/1024, and the X-Wing post-quantum hybrid KEM (check its release notes for preview or general availability). Azure is enabling post-quantum hybrid TLS 1.3 at Azure Front Door; check Azure Key Vault documentation for post-quantum key types.
* **Post-quantum hybrid or pure post-quantum is a jurisdictional choice.** NSA CNSA 2.0 (US national security systems) specifies ML-KEM-1024 and ML-DSA-87, does not require post-quantum hybrids, accepts them during the transition, and requires exclusive CNSA 2.0 use for web, cloud, and most other categories by 2033. BSI TR-02102-1 (Germany, version 2026-01) recommends post-quantum key establishment only in post-quantum hybrid mode and classical signatures only until the end of 2035. ANSSI (France) requires hybridation in its first two transition phases, with standalone post-quantum use optional only from about 2030; hash-based signatures (SLH-DSA, XMSS, LMS) are exempt from hybridation for both. NIST permits pure and post-quantum hybrid. NIST IR 8547 deprecates quantum-vulnerable public-key algorithms after 2030 and disallows them after 2035.
* **Timelines are accelerating, citing AI-assisted cryptanalysis as well as quantum progress.** Microsoft moved its target for critical products and services to "hybrid cryptography", classical with post-quantum algorithms, from 2029 to the end of 2027 (December 18, 2026), with a roadmap promised for late January 2027. AWS expects post-quantum key exchange on all public service endpoints, across all protocols, by March 2027.
* **Cryptographic agility is the stated long-term goal.** Microsoft and the Linux Foundation's Post-Quantum Cryptography Alliance aim for algorithm changes through configuration rather than application rewrites—the model of this blueprint.

**How this blueprint relates to that practice.** It uses the same algorithms, the same post-quantum hybrid group (`X25519MLKEM768`), and RFC 10073 composite signatures, and it selects post-quantum hybrid or pure per key through policy profiles (`EU_BSI_HYBRID` post-quantum hybrid; `NIST_FIPS` either; a pure ML-KEM-1024 / ML-DSA-87 profile for CNSA 2.0 is planned for the policy packs). It does not take a different direction: it adds the layer that transport and storage hardening leave uncovered—sensitive data inside running systems and everywhere it is copied—and makes later algorithm changes a matter of configuration and controlled rotation.

| Common short-term practice | What it leaves open | What this blueprint adds |
| :--- | :--- | :--- |
| Post-quantum hybrid TLS 1.3 at edges and between services | TLS 1.2 fallbacks; clients and SDKs that do not offer post-quantum hybrid groups; data at endpoints, in logs, queues, exports | TLS 1.2 retirement plan; field, file, log, and payload protection that travels with the data |
| TDE and storage encryption with KMS keys | Insiders and stolen credentials querying the live database; copies outside the database | Field-level encryption with verify-before-decrypt; DBAs see ciphertext |
| Inventory and CBOM scans | Inventory goes stale | Runtime CBOM from the metadata store; policy evaluator raising dated transition actions (Section 7.5) |
| One-time algorithm migration | The next migration is as hard as this one | Algorithm selection by metadata; replica-based rotation with validation (Section 11) |

**Readiness levels.** Each level reduces risk on its own and does not need the next one; later levels add to earlier ones and never remove them. Many organizations will stop at level 2 for now; levels 3 and 4 are best scheduled into modernization programs that are already planned.

| Level | Scope | Done when | Typical time | Covered by |
| :--- | :--- | :--- | :--- | :--- |
| **0 — Inventory** | Cryptography and sensitive data | Every protocol endpoint, key, certificate, and sensitive data store is listed with its algorithms and owner, including partners' and suppliers' dependencies (current-state CBOM, Section 4.3) | Weeks | CBOM tooling |
| **1 — Transport baseline** | All network hops, including database and broker connections | TLS 1.3 everywhere with a post-quantum hybrid group (`X25519MLKEM768`, or `SecP256r1MLKEM768` / `SecP384r1MLKEM1024` where a profile requires NIST curves) wherever both sides support it; clients and SDKs updated to offer it; TLS 1.2 only as a fallback with forward-secret AEAD suites, its remaining clients listed with retirement dates, and fallback traffic measured (Section 5) | Weeks to a few months | Configuration and client updates |
| **2 — Storage baseline** | Databases, volumes, object stores, backups | TDE or storage encryption on every store and backup; keys in a KMS or HSM; decryption limited to the owning service | Weeks to a few months | Configuration |
| **3 — Targeted application-layer protection** | Most sensitive fields and partner channels | High-sensitivity fields encrypted and signed in the application (sidecar binding where schemas cannot change, Section 10); payload envelopes on partner channels (Section 9.5); runtime CBOM from the metadata store | Months, service by service | This library |
| **4 — Long-term agility** | New and modernized services | Inline binding by default; per-data-subject keys and retention-aware erasure (Section 9.8); rotation with validation (Section 11); policy-driven transitions (Section 7.5); validated modules where required (Section 6.2); post-quantum certificates as providers support them; TLS 1.2 retired | Within modernization programs | This library |

Systems that cannot be upgraded, replaced, or retired in time are segmented, given restricted access, and monitored closely, and are listed in the inventory with an owner and an exit date.

**Planning for mid-2027 or end of 2027.** Two common targets, starting in January 2027. Both keep levels 0–2 as the minimum; the difference is how far level 3 reaches.

| Quarter | Target mid-2027 (about six months) | Target end of 2027 (about twelve months) |
| :--- | :--- | :--- |
| **Q1 2027** | Level 0 inventory; post-quantum hybrid TLS 1.3 at internet-facing edges; TLS 1.2 fallback measured; TDE and backup encryption gaps listed | Level 0 inventory, including partners; post-quantum hybrid TLS 1.3 at edges; priorities for level 3 agreed (data classes, partner channels) |
| **Q2 2027** | Level 1 on internal hops and database connections; level 2 complete; level 3 for the few most sensitive fields of one service (sidecar binding, no schema change) | Levels 1 and 2 complete; level 3 pilot on one service and one partner channel; TLS 1.2 client retirement dates set |
| **Q3 2027** | — | Level 3 extended to every high-sensitivity field and partner channel; runtime CBOM from the metadata store |
| **Q4 2027** | — | Rotation with validation exercised once; level 4 written into the modernization roadmap; TLS 1.2 fallback reduced to listed exceptions |

| Organization | Realistic scope by end of 2027 |
| :--- | :--- |
| **Startup or small team** (managed cloud, few services) | Levels 0–2 through provider settings (managed TLS at the edge, managed database encryption, KMS keys); level 3 for the most sensitive fields, often across the whole product because it is small; inline binding from the start for new tables |
| **Mid-size organization** | Levels 0–2 across all environments; level 3 for regulated data and partner channels in the main services |
| **Large or regulated enterprise** | Levels 0–2 across all environments, with documented exceptions; level 3 for the highest-risk services and partner channels; level 4 tied to modernization programs; profiles chosen per jurisdiction (post-quantum hybrid for BSI or ANSSI, CNSA 2.0 levels for US national security systems) |

## 2. Core Architectural Principles

1. **Topology Agnosticism (Monoliths, Modular Monoliths & Microservices):**
   * Operates identically inside a single monolithic application, a modular monolith, a multi-tenant SaaS microservice (`org_id` scoped), or a B2B gateway exchange—allowing teams to mitigate PQC and data-exposure risks immediately while pacing broader modernization according to business priorities.
2. **Complete Algorithm, Encoding & Mode Agnosticism:**
   * Business logic never hardcodes ciphers, KEMs, signature schemes, hash functions, or encodings (`HEX` vs. `BASE64`). New algorithms (`ML-KEM-768/1024`, `ML-DSA-65/87`, `SLH-DSA`, `HQC-KEM`, `HMAC-SHA256/384/512`) are registered dynamically and driven by metadata. Which algorithms can be enabled depends on the cryptographic providers available to the chosen language and deployment; the library checks this at startup (Section 6.1). Supported algorithms are listed in an authority-neutral **algorithm registry**, and which of them are enabled is decided per deployment through policy profiles (Section 7).
3. **Opinionated Policy Guardrails (Agility Without Downgrade):**
   * Cryptographic agility must never allow insecure defaults or algorithm-downgrade attacks. Incoming payloads carry *only* key reference identifiers (`org_id`, `key_label`, `key_version`)—never trusted algorithm headers. The library resolves authoritative algorithm policies exclusively from the metadata store and enforces a hard denylist against broken or disallowed primitives (`none`, `MD5`, `SHA-1`, `DES`, `3DES`, `RC4`, `AES-ECB`, or static IV reuse on stream/counter ciphers). The denylist is fixed in library code and is never configurable.
   * Algorithm identifiers that appear in file headers or wire envelopes are a **cross-check only**: the library compares them with the metadata store's policy for the referenced key and rejects any mismatch. They are never used to select an algorithm.
   * Verification keys are resolved **only** from the metadata store using the `key_label` / `key_version` carried inside the signed input—never from a key, certificate, or algorithm supplied in the payload. An attacker who strips a signature and re-signs with their own key therefore fails verification.
4. **Strict Cryptographic Separation of Duties & Protection Against Insider / Ops Exposure:**
   * **Encryption / KEM Keys** are isolated from **Signature / Authentication Keys**.
   * **Digital Signature Keys (`*_ds`)** and **Blind-Index Keys (`*_bi`)** use **separate, independent key material**, eliminating cross-protocol key reuse, so a compromise of one key does not expose the others. The three keys of a `key_label` share **one `key_version`** and are rotated together (Section 11).
   * **Application-Layer Cryptography vs. Infrastructure TDE:** Database administrators (DBAs) and database operations teams routinely query production databases through SQL consoles, diagnostic tools, and backup pipelines. Encrypting sensitive fields at the application layer ensures DB operations personnel see only opaque ciphertext—while **authorized end-users view decrypted plaintext strictly through RBAC-controlled application UIs and APIs**.
5. **Two-Step `Encrypt-then-Sign` / `Encrypt-then-MAC`:**
   * Sensitive database fields, streaming files, B2B payloads, and real-time wire messages (`WebSockets`, `WebTransport`, `Webhooks`) are encrypted first, then authenticated. Signature/MAC verification *always* precedes decryption.
   * **Why two steps rather than a single-step AEAD:** separate encryption and signature keys with independent lifecycles, and **auditability**. Asymmetric `*_ds` signatures let auditors and downstream verifiers hold only the public key, so they can verify records but cannot create or alter them. The encryption step therefore uses a stream cipher mode (`AES-256-CTR` by default), and authentication is always the separate `*_ds` step.
6. **Reusable Wrapper Library (Monolithic Native & Polyglot Rust FFI):**
   * Organizations can deploy the reusable wrapper library either as a **monolithic native implementation** in a single programming language (leveraging OS-installed C/C++ cryptographic libraries such as OpenSSL, libsodium, or `liboqs` where appropriate) or as a **polyglot library backed by a shared Rust cryptographic core and Rust FFI** consumed natively across languages such as **Node.js/TypeScript, .NET, Java and other JVM languages, Python, Go, PHP, and Ruby** (Sections 6.1 and 6.3).

## 3. Threat Model

This section states what the blueprint protects, against whom, and what lies outside its scope, so that adopters know exactly which risks it removes from their risk register and which remain with other controls.

### 3.1 Assets
* **Sensitive data:** plaintext of protected database fields, files, log fields, and wire payloads.
* **Key material:** per-purpose keys, per-data-subject keys, KEM private keys, signing keys, MAC keys, and blind-index keys.
* **Policy and metadata:** the key metadata tables, the algorithm registry, and policy profiles—whose **integrity** decides which keys and algorithms are trusted.
* **Evidence:** audit logs, runtime CBOM, and transition-action records.

### 3.2 Trust Boundaries
| Component | Trusted for | Not trusted for |
| :--- | :--- | :--- |
| Application runtime using the library | Holding keys in memory, enforcing RBAC, calling the library correctly | — (its compromise is out of scope; see Section 3.4) |
| Secrets store (AWS Secrets Manager, HashiCorp Vault, or equivalent) and KMS | Custody of key material | — (root of trust) |
| Key metadata store | Availability of key references and policy | Unverified integrity: provisioning is separated and audited (Section 8.2) |
| Databases, object storage, logs, event streams, backups, replicas | Availability and durability | Confidentiality and integrity of protected data |
| Networks, proxies, CDNs, load balancers | Delivery | Confidentiality and integrity beyond the protection TLS 1.3 provides |
| Counterparties (partners) | Acting within their registered keys | Anything not signed by a registered, active key |

### 3.3 Adversaries and Mitigations
| Adversary | Capability | Mitigations | Residual risk |
| :--- | :--- | :--- | :--- |
| **Database administrator or operator; backup or replica holder** | Reads tables, consoles, backups; may write rows | Field-level encryption; signatures bound to `record_pk` and optional `row_version`; verify-before-decrypt | Blind indexes reveal equality and value distribution (Section 8.4); deleting rows (availability) is not prevented |
| **Storage or cloud-provider insider** | Reads or alters objects, volumes, snapshots | Application-layer encryption on top of TDE / storage encryption; file signatures and per-chunk hashes (Section 9.4) | Object sizes and access patterns remain visible |
| **Network attacker, including "harvest now, decrypt later"** | Records or modifies traffic | TLS 1.3 with post-quantum hybrid `X25519MLKEM768`; optional payload envelopes with PQC key encapsulation and signatures; replay binding (Section 9.5) | Traffic metadata (timing, sizes, endpoints) |
| **Future quantum adversary** | Breaks RSA, ECC, finite-field DH | ML-KEM, ML-DSA, SLH-DSA; AES-256 (Category 5); post-quantum hybrid modes as a hedge; crypto-agility for further transitions | Data protected only by classical public-key algorithms before migration |
| **Attacker with metadata-store write access** | Inserts key versions, changes algorithms or references | Runtime credential is `SELECT`-only; provisioning uses a separate credential; hard denylist in code; registry-constrained algorithm values; counterparty key fingerprints; audit log; policy evaluator findings | A compromised provisioning credential can still register attacker-controlled keys; detected through audit and evaluation, not prevented |
| **Log-pipeline or observability staff** | Reads application logs | Sensitive log fields encrypted before logging (Section 9.7); no secrets in logs | Plaintext non-sensitive fields remain readable by design |
| **Malicious or compromised counterparty** | Sends crafted messages | Verification only against registered keys; sender/receiver binding; timestamps and sequence numbers; de-duplication; lifecycle revocation | Abuse within the counterparty's legitimate authority |
| **End user or browser client** | Calls application APIs | RBAC-gated, on-demand field APIs; no keys delivered to browsers; `Cache-Control: no-store` | Data an authorized user is entitled to see |
| **Algorithm or implementation weakness** | Exploits a cryptanalytic break or a provider bug | Vetted or FIPS-validated providers; post-quantum hybrid modes; algorithm registry and rotation; conformance test vectors | Undiscovered flaws until patched or rotated |

### 3.4 Out of Scope
* **A compromised application runtime** that holds decryption keys. The blueprint limits the damage—least privilege per `key_label`, key-cache lifetime, short-lived credentials, Mode B writers that cannot read—but cannot protect data from code that is authorized to decrypt it.
* **A compromised secrets store or KMS**, which is the root of trust.
* **Privileged insiders acting within their granted authority** (e.g., a platform administrator provisioning keys); the blueprint makes such actions auditable, not impossible.
* **Denial of service**, traffic analysis, and side channels outside the cryptographic providers.
* **Endpoint compromise** (user devices, browsers) and legal compulsion.

### 3.5 Security Properties Provided
* **Confidentiality** of protected data against database, storage, backup, log, and network observers—including future quantum adversaries.
* **Integrity and origin authentication** of every protected value, file, and message, verified before decryption.
* **Non-repudiation and auditability** where asymmetric signatures are used: verifiers hold only public keys.
* **Replay and substitution resistance** through record, sender/receiver, sequence, and timestamp binding.
* **Downgrade resistance:** algorithms come only from the metadata store and registry, never from payloads.
* **Agility:** algorithms, keys, and policies change through configuration and rotation, not code.

## 4. Regulatory & Sector Context

### 4.1 Regulatory & Standards Alignment (US NIST, India RBI, EU & Global)

The table below is an **informative snapshot** of publications as of December 2026. Deadlines and algorithm rules change over time, so the library tracks them as dated data with full history rather than as fixed text (Section 7).

| Jurisdiction / Standard | CBOM & Cryptographic Inventory Deadlines | PQC Migration & Disallowance Deadlines | Architectural Enforcement |
| :--- | :--- | :--- | :--- |
| **United States — NIST IR 8547 (Oct 2026)**, **EO 14412 (June 2026)**, **OMB M-26-15 (June 2026)** | • **Oct 2026:** Initial agency PQC migration plans.<br>• **~Mar 2027 (270 days post-EO 14412):** Minimum CBOM elements published by CISA/NIST.<br>• **Through 2027:** Cryptographic inventory & CBOM population across systems. | • **Jan 2, 2030:** Agencies support TLS 1.3 or a successor (EO 14306, June 2025, amending EO 14144).<br>• **Dec 31, 2030:** PQC key establishment (`ML-KEM`) for High Value Assets / High Impact Systems.<br>• **Dec 31, 2031:** PQC digital signatures (`ML-DSA` / `SLH-DSA`) for High Value Assets.<br>• **After 2030 / 2035:** Classical RSA/ECC/EdDSA **deprecated after 2030** and **disallowed after 2035**. | Native `ML-KEM-768` (Cat 3 default), `ML-KEM-1024` (Cat 5), `ML-DSA-65/87`, `SLH-DSA`, `AES-256` (Cat 5), and `SHA-384/512`; lifecycle state `verify_decrypt_only` maps directly to NIST SP 800-131A *"Legacy use"*. |
| **India — RBI Q-SAFE / SETU Framework (Dec 2026)** & **CERT-In BOM Guidelines** *(Q-SAFE is an expert committee report published Dec 9, 2026 for public comment; its timelines are recommendations, not yet binding RBI directions)* | • **July 9, 2025 (CERT-In v2.0):** Technical Guidelines on SBOM, QBOM & CBOM, AIBOM, HBOM formally define Cryptographic BOM (CBOM) minimum elements.<br>• **Dec 2027 (RBI Q-SAFE Milestone 1):** Foundational PQC governance, cryptographic inventory/CBOM baseline of critical banking systems, and vendor PQC disclosures (FY 2027–28). | • **Dec 2028:** High-priority banking and payment systems transition to PQC.<br>• **Dec 2029:** Full PQC transition proposed under the RBI Q-SAFE / SETU roadmap for RBI-regulated financial institutions. | Separation of TDE (KMS) vs. application keys (Vault/HSM); dual-control audit trails (`created_by`, `last_updated_by`); non-repudiable `*_ds` signatures; live CBOM export. |
| **European Union — Coordinated PQC Roadmap (June 2025)**, **DORA**, **NIS2** & **CRA** | • **Dec 31, 2026 (Milestone 1):** Initial national transition plans, cryptographic dependency mapping, and standardized **CBOM** inventories. | • **Dec 11, 2027:** EU Cyber Resilience Act (CRA) main obligations take effect.<br>• **Dec 31, 2030:** PQC migration completed for high-risk use cases (critical infrastructure, DORA financial entities, HNDL-sensitive data).<br>• **Dec 31, 2035:** Medium-risk systems transition completed. | Per-message IV `AES-256-CTR` + `HMAC-SHA256/384/512` blind indexes; replica-based key rotation without locking production tables, with a short planned cutover. |
| **UK (NCSC)**, **Singapore (MAS / CSA)** & **G7 Cyber Expert Group** | • **2028 (UK NCSC):** Complete cryptographic discovery & inventory.<br>• **Mar 2027 (Singapore CSA):** CII owners submit migration plans.<br>• **Jun 30, 2027 / Dec 31, 2027 (Singapore MAS, proposed):** Migration plans from CIIOs/D-SIBs and from all FIs respectively.<br>• **G7 CEG:** Coordinated financial-sector inventory & vendor readiness. | • **2028 (Singapore CSA):** New digital systems support quantum-safe cryptography.<br>• **Dec 31, 2029 (Singapore MAS, proposed):** Financial-sector CII systems migrated; remaining FI systems by Dec 31, 2034.<br>• **Dec 31, 2031 (Singapore CSA):** CII systems migrated; other organisations encouraged by 2035.<br>• **2031 / 2035 (UK NCSC):** High-priority migration by 2031; full PQC transition by 2035. | Topology- and vendor-agnostic key store adapters supporting multi-region compliance profiles. |

### 4.2 Sector Applicability

The blueprint uses only standardized algorithms that sector regulations themselves reference, so the cryptographic design is **sector-neutral** and applies to financial services, healthcare, government, and any other sector that processes sensitive or personal data. Sector rules also impose organizational, procedural, and assessment requirements that no library can satisfy alone. The library makes compliance achievable; each organization's own assessment establishes it.

| Sector | Typical publications | What the blueprint provides | What remains with the organization |
| :--- | :--- | :--- | :--- |
| **Payments** | PCI DSS v4.x | Primary account numbers unreadable at rest; blind indexes built as **keyed** cryptographic hashes, as PCI DSS requires for hashed account numbers; a runtime CBOM that supports the periodic review of cryptographic cipher suites and protocols in use | Key-custody procedures (split knowledge, dual control), scoping, and the assessment itself |
| **Banking & financial services** | RBI directions, DORA, MAS Notices and Guidelines, and equivalents | Crypto-agility, runtime CBOM, policy profiles, audit trails, legal holds on erasure (Section 9.8) | ICT risk-management frameworks, incident reporting, third-party risk oversight |
| **Healthcare** | HIPAA Security Rule (US); health data as a special category under GDPR (EU) | Encryption at rest and in transit aligned with NIST guidance; FIPS-validated deployments (Section 6.2) where breach-notification safe harbours expect validated cryptography | Access policies, business-associate agreements, retention schedules |
| **Government & public sector** | FIPS 140-3, EO 14412 and OMB M-26-15 (US federal), national equivalents | NIST policy profile, FIPS-validated deployments, CBOM evidence | System authorization (e.g., FedRAMP or national equivalents) |
| **Any sector processing personal data** | EU GDPR, India's Digital Personal Data Protection Act 2023, and similar laws | Field-level encryption, per-data-subject erasure (Section 9.8), immutable-store rule | Lawful basis, data-protection officer decisions, data-subject request handling |

### 4.3 Current-State CBOM Discovery vs. Target-State Runtime CBOM

Full cryptographic visibility needs both: **discovering** the cryptography in existing systems, and **maintaining a live record** of what the library protects. Neither replaces the other.

1. **Current-State Discovery (scanning existing applications and infrastructure).** Coverage below follows each project's own documentation, checked on 21 December 2026. It changes quickly; check it again before choosing.

   | Tool | Kind | Source languages | Beyond source code |
   | :--- | :--- | :--- | :--- |
   | **[CBOMkit](https://github.com/cbomkit/cbomkit)** (Post-Quantum Cryptography Alliance, Linux Foundation; began at IBM) | Open source (Apache-2.0) | Java, Python, C#; Go and C/C++ need a custom build, and C/C++ covers only part of OpenSSL | Container images, certificates, keys, and OpenSSL settings through **[CBOMkit-theia](https://github.com/cbomkit/cbomkit-theia)**, which is moving into the CBOMkit 3 command line |
   | **[cdxgen](https://cdxgen.github.io/cdxgen/)** (began in OWASP CycloneDX) | Open source (Apache-2.0) | JavaScript/TypeScript, .NET, Go (data flow); for other languages mainly cryptographic libraries | Certificates, keys, keystores; full SBOM |
   | **[Cryptarium](https://cryptarium.dev/)** | Open source (Apache-2.0), young project | Go, Python, JavaScript/TypeScript, Java, C/C++ | Certificates and keys; nginx, SSH, and JWT configuration |
   | **[qScan](https://quantakrypto.com/tools/qscan)** | Open source (Apache-2.0), young project | 14 language families, including PHP, Ruby, Rust, Kotlin, Scala, Swift, Dart, and Elixir | TLS, key, and signing configuration; dependency manifests; live TLS and SSH through its companion qProbe |
   | **[xgrep](https://mondoo.com/xgrep/cbom)** (Mondoo) | Vendor product | 15 languages, including PHP, Ruby, and Rust; separates production from test cryptography | — |
   | **[Cryptagion](https://www.cryptagion.io/)** (KOR IT) | Commercial, public pricing | Python, JavaScript/TypeScript, Java, Go, C/C++, C# | Certificates, keystores, live TLS, cloud KMS; on-premises or air-gapped |
   | **[Qelens](https://qelens.com/)** | Commercial | Not published at the time of checking | Keys, certificates, and migration automation, according to the vendor |

   * **Start with what needs no code scan:** public endpoints, certificates, and the key lists of the cloud provider. Cloud posture services (for example AWS Config, Azure Policy, or Google Security Command Center) can report on key rotation and TLS settings; check what each one covers for post-quantum groups.
   * **Prove the scanner before trusting it.** An empty report may mean "nothing found" or "nothing understood". Scan a file with known cryptography first, use two tools for critical systems, and read the scanner's warnings. Static analysis does not see algorithms chosen by configuration at run time.
   * **Add what no scanner knows:** the owner, how long the data must stay secret, exposure, and the difficulty of change. The RBI Q-SAFE report's CBOM annex is a useful field list in any sector.
   * **Combine and repeat:** merge CycloneDX files with `cyclonedx merge`, and run the scans in CI so the inventory stays current.

2. **Target-State Runtime CBOM (for data protected by this library).**
   * The metadata store already records the algorithms, status, and dates of every key version, and `crypto_provider_inventory` records which cryptographic modules each service uses. `ICbomExporter` (contracts) renders them as a **CycloneDX CBOM** at any time, without scanning.
   * **It never contains key material**, secret-store references, or tenant and partner names unless the operator asks for them.
   * **Scope:** it covers only what goes through the library. TLS, other libraries, and purchased products still need discovery as above.

## 5. Budget-Tiered Zero Trust, On-Demand API Exposure & Data in Transit

**Zero Trust is the recommended target architecture.** Maturity varies across organizations based on infrastructure budget and operational complexity—many monoliths and lean startups do not operate Kubernetes with an mTLS service mesh—so the tiers below are paths toward Zero Trust that fit different budgets without weakening the overall security baseline:

* **Tier 1 — End-to-End Transport Baseline (All Budgets & Multi-Cloud / On-Premises):**
  * Enforce **TLS 1.3** across CDNs, edge proxies, load balancers (**AWS CloudFront/ALB/NLB/API Gateway, Azure Front Door/Application Gateway, Google Cloud Load Balancing, Cloudflare, Nginx/Envoy**), and database connections (`require_secure_transport=ON` in MySQL, `sslmode=verify-full` in PostgreSQL).
  * Enable **post-quantum hybrid TLS 1.3 key exchange (`X25519MLKEM768`; `SecP256r1MLKEM768` or `SecP384r1MLKEM1024` where a profile requires NIST curves; RFC 10024)** at edge terminators, and in clients and SDKs that connect out, to mitigate HNDL network capture, and enforce TLS re-encryption between load balancers and backend application hosts rather than terminating to plaintext HTTP.
  * **TLS 1.2 is a time-limited fallback only**, for clients that cannot negotiate TLS 1.3, with forward-secret AEAD cipher suites (ECDHE with AES-GCM or ChaCha20-Poly1305). It has no post-quantum key exchange, so fallen-back traffic stays exposed to HNDL capture; record which clients still use it and retire them on a set date (Section 1.1).
* **Tier 2 — Service Mesh & Workload Identity (Kubernetes / High-Budget Zero Trust):**
  * Where infrastructure budget supports service meshes (Istio, Linkerd, Consul) or SPIFFE/SPIRE, enforce **mutual TLS (mTLS)** across internal service-to-service hops.
* **Application-Layer Decryption, RBAC & On-Demand UI Fetching (Avoiding Security Through Obscurity):**
  * Even when end-to-end TLS 1.3 is enforced across every network hop, transport encryption only protects bytes *on the wire*. Decrypting sensitive fields strictly inside the application layer for **RBAC-authorized requests** and returning plaintext over HTTPS closes the gap between storage security and user delivery.
  * **On-Demand Sensitive Field Pattern (SPAs & Ajax):** Rather than relying on UI masking ("security through obscurity") or eagerly returning high-sensitivity fields in bulk page-load payloads, applications should omit or redact sensitive attributes by default and expose a **dedicated, RBAC-gated API endpoint** (called on demand by an SPA or via Ajax in server-rendered apps) that decrypts and returns the specific field over HTTPS only when explicitly requested by an authorized user. Such responses set `Cache-Control: no-store` so decrypted values are not retained by browser or intermediary caches.
  * **Optional Two-Way Wire Authenticated Encryption:** In addition to application-layer encryption at rest, regulated B2B gateways and high-assurance environments (where mTLS/service meshes are absent or insufficient) can layer **two-way payload-level `Encrypt-then-Sign`** directly on top of TLS 1.3—acting as a compensating Zero Trust control across unmeshed internal hops and intermediaries. Payload-level envelopes are **enabled by configuration** per channel and per tenant or partner (Section 9.5) and apply to **server-to-server** traffic. Where a browser is one end of the connection, TLS 1.3 is the protection: any key delivered to a browser is visible to its user.

## 6. Deployment Architectures

### 6.1 Reusable Library Deployment Architectures (Single-Language Native & Polyglot Rust FFI)

The wrapper library exposes a uniform, algorithm-agnostic interface contract (`ICryptoAgilityEngine`, `ISecretKeyStore`, `IKeyMetadataRepository`, `IStorageBindingAdapter`) and supports two deployment architectures:

1. **Monolithic Single-Language Native Implementation:**
   * Teams standardized on a single language runtime can implement the interface contract directly in that language, delegating low-level primitives to vetted cryptographic libraries (e.g., OpenSSL 3.5+, which includes `ML-KEM`, `ML-DSA`, and `SLH-DSA` natively; libsodium; or `liboqs` / `oqsprovider` for algorithms not yet in OpenSSL), or to the language runtime's own PQC support where available.
2. **Polyglot Shared Rust Core (`crypto-agility-core`) + FFI Bindings:**
   * For multi-language organizations (e.g., **Node.js/TypeScript, .NET, Java and other JVM languages, Python, Go, PHP, Ruby**), all cryptographic primitives, policy guardrails, `HEX`/`BASE64` codecs, the `UUIDv7` generator, CBOM JSON exporters, and lock-free key caches (`DashMap`/`ArcSwap` with Rayon worker offloading) live in a single memory-safe **Rust core**, exposed through **one C ABI** (`include/pqc_agility.h`) that every language loads with its own foreign-function mechanism (the Foreign Function & Memory API for Java 22+ or JNI for earlier JDKs, P/Invoke for .NET, `cffi` for Python, cgo for Go, PHP FFI, Ruby FFI, Swift C interop, and an N-API addon or FFI library for Node.js). Rust applications and libraries use the Rust crates directly, without the C ABI.

**Capability-Gated Algorithms:** which algorithms can be enabled depends on the language, the cryptographic libraries installed, and their versions. At startup the library detects the available providers and builds a capability list. If the metadata store references an algorithm that is not available, the library **refuses to start** rather than failing on the first request. Each deployment documents its providers so the matching configuration can be enabled.

**Compatibility reference data:** support for each algorithm differs by language, runtime, and library, and changes every few months, so it is maintained outside this specification as dated reference data:
* [Runtime & Provider Compatibility Matrix](compatibility/runtime-and-provider-matrix.md) — Java and other JVM languages, .NET, Node.js, Python, Go, Rust, PHP, Ruby, Swift, and C/C++, with minimum versions, backends, and suggested integration paths; plus support for each algorithm across OpenSSL, AWS-LC, libsodium, liboqs, and RustCrypto.
* [FIPS 140-3 Validated Modules](compatibility/fips-modules.md) — validated modules that include post-quantum algorithms.
* [Backend Support Matrix](compatibility/backend-support.md) — each library feature against each database, pooler, secrets store, key-management service, and cryptographic provider: supported, supported from a version, paid edition only, not supported, or not tested, with the evidence.

In summary (December 2026): Java, .NET, Node.js, and Go provide native ML-KEM and ML-DSA; PHP and Ruby rely on the Rust core or third-party extensions; SLH-DSA is absent from the Python and Go standard offerings; and composite ML-DSA is built in only to .NET (experimental) and Bouncy Castle. This uneven support is the reason the blueprint offers both deployment architectures.

### 6.2 FIPS-Validated Deployments

Some deployments—for example, US federal systems and many regulated financial and healthcare environments—require cryptography to run inside a **FIPS 140-3 validated module**. Validation applies to a specific module build, not to a programming language: a Rust, Java, or Go application is compliant when its cryptographic operations run inside a validated module.

* **Profile setting:** a policy profile may set `require_validated_module = true`. The library then accepts only providers backed by a validated module and only algorithms inside that module's approved list; any other configuration causes it to refuse to start.
* **Validated backends for the Rust core:** `aws-lc-rs` with its `fips` feature (AWS-LC FIPS module) or the `openssl` crate with the OpenSSL FIPS provider. RustCrypto crates and libsodium are not validated and are used only when the profile does not require a validated module.
* **Native paths:** the OpenSSL FIPS provider (C/C++, Node.js, Python, .NET on Linux), the Go Cryptographic Module (Go), and Bouncy Castle FIPS (Java).
* **Post-quantum hybrid schemes:** permitted in FIPS mode when the ML-KEM or ML-DSA component runs inside the validated module (NIST IR 8547 §3.2). The library composes post-quantum hybrid KEMs and composite signatures from their components, and the startup capability check applies the validated-module requirement to the post-quantum component only. The classical component (X25519, Ed25519, ECDSA, Ed448) may run outside the module: for key establishment, SP 800-56C allows the auxiliary secret `T` in `Z' = Z || T` to come from any source, even a non-approved one, and the key derivation runs inside the module (IR 8547 §3.2.1); for dual signatures, existing NIST guidance requires at least one component to be NIST-approved (IR 8547 §3.2.2).
* **ML-DSA context strings:** RFC 10073 composites need a non-empty ML-DSA context (the combination's `Label`). Some validated modules reject non-empty contexts—the AWS-LC FIPS module is one—so composites are unavailable on them, and the startup capability check reports the composite as unresolved rather than falling back.
* **CBOM evidence:** the runtime CBOM records the module name, version, and CMVP certificate number in use, alongside each key version's algorithms.
* **Findings:** startup enforcement covers each process configured with the requirement. To catch deployments that started without it, or nodes that drifted, each node records what each provider serves (directly, or as the post-quantum or classical component of a post-quantum hybrid or composite) and whether it runs inside a validated module. For profiles that require a validated module, the policy evaluator raises `validated_module_required` findings for services serving algorithms or post-quantum components outside one, and for key versions whose algorithms no observed validated module serves.
* As of December 2026, the OpenSSL FIPS Provider 3.5.9 (CMVP #5586) covers the full NIST profile used by this blueprint (ML-KEM, ML-DSA, SLH-DSA, AES-256-CTR, HMAC, HKDF, KMAC). Current certificates are listed in the [FIPS module reference](compatibility/fips-modules.md) and must be confirmed on the NIST CMVP site.

### 6.3 Choosing a Deployment Architecture

Both architectures implement the **same interface contracts** and must pass the **same conformance test vectors** (Appendix B), so they are interchangeable per deployment and per language. One organization can mix them—for example, native Go services alongside PHP applications that use the Rust core—sharing one metadata store, because every implementation produces byte-identical results.

| Consideration | Shared Rust core via FFI bindings | Single-language native implementation |
| :--- | :--- | :--- |
| **Languages in use** | Best fit for several languages: one implementation serves Node.js, .NET, JVM languages, Python, Go, PHP, Ruby, and others | Practical when one language dominates |
| **Native PQC availability** | Required where a runtime lacks native PQC (currently PHP and Ruby; SLH-DSA and composite signatures in Python and Go) | Possible where the runtime provides the needed algorithms (see the [compatibility matrix](compatibility/runtime-and-provider-matrix.md)) |
| **Validated (FIPS) cryptography** | Available through `aws-lc-rs` (`fips`) or the OpenSSL FIPS provider | Depends on the runtime: e.g., the Go Cryptographic Module, OpenSSL-backed runtimes with the FIPS provider; for JVM languages the built-in JDK providers are not validated, so a validated provider is required |
| **Consistency** | One implementation of canonical encoding, policy guardrails, and the denylist | One implementation per language, kept aligned by the conformance test vectors |
| **Packaging** | Native libraries per platform (Linux x64/arm64, glibc/musl, Windows, macOS) in every build and container image | No native libraries beyond the runtime's own |
| **Failure isolation** | A native fault can terminate the host process (rare, given Rust's memory safety) | Errors stay within the managed runtime |
| **Performance** | Per-call FFI overhead is small relative to PQC operations; batching removes it for very many small operations; optimized native backends (AWS-LC, OpenSSL) may outperform managed implementations | No FFI overhead; performance depends on the runtime's implementation |

* **Compliance depends on the cryptographic module, not the language:** a deployment is FIPS-compliant when its cryptographic operations run inside a validated module, whichever architecture calls it.
* **Benchmark before deciding:** capacity and latency should be measured for the actual workload (as RBI Q-SAFE recommends benchmarking before switching), including FFI overhead, ML-DSA signing and verification, and per-field AES operations.

### 6.4 Language Packages: Layers, Backends, and Installation

**PQC Agility for \<language\>** is the library an application uses in that language (for example, the Python package `pqc-agility`). It is a library, never the application: the same API whatever runs underneath. *Native* and *core* name backends inside that library.

**Ways to consume PQC Agility:**
1. **Rust applications and libraries** depend on the Rust crates directly (`pqc-agility-core` and the adapter crates they need).
2. **Applications in other languages** use PQC Agility for their language.
3. **Libraries and frameworks** build integrations on the language package (for example, a Django or SQLAlchemy field type, a Spring Boot starter, a Laravel package, an ORM plugin), in their own repositories.
4. **Operating-system distributions** may package stable releases later (for example, `python3-pqc-agility`, `libpqc-agility0` and `libpqc-agility-dev` for the C library and header, and the Rust crates), which requires stable versioned releases, a versioned shared library, signed source releases, and clear licensing.

**Three layers, two settings.** What can be chosen per deployment is separated into layers:

| Layer | Contents | Who provides it |
| :--- | :--- | :--- |
| **Formats and rules** | Canonical encoding, envelopes, signed inputs, denylist, policy guardrails, identifier layout (UUIDv7) | Whichever backend performs the cryptography. Every native implementation gives the Rust core's output for the same input and steps (byte for byte with the same randomness, [`core-operations-v1`](../conformance/vectors/core-operations-v1.json)), and what either produces the other opens or verifies with the same content |
| **Cryptography** | ML-KEM, ML-DSA, SLH-DSA, composites, AES, HMAC, KMAC, key derivation | Setting **`crypto.backend`**: `native` (the language runtime and its libraries), `core` (the Rust core through the C ABI), or `auto` (per algorithm, in a provider order) |
| **I/O** | Metadata store, secrets store, key wrapping, field policies, concurrency model (synchronous, event loop, virtual threads), connection pools | Setting **`io`**: `native` (the language's own drivers and SDKs) or `rust` (the Rust adapters behind the C ABI) |

**Installation.** Every language package installs with the Rust core: the package and the core's C library for the platform, so every registry algorithm is available from the start, with FIPS-validated cryptography through AWS-LC (Section 6.2) and, in most workloads, the highest throughput. The core is the default backend. Where the language's runtime implements an algorithm, the package may also offer a native implementation of it, which the application developer enables per algorithm, or for every algorithm the runtime has, in the configuration. Which backend runs an algorithm is a configuration choice, never in application code; switching it needs no data migration, because the two produce values that each opens. Native coverage differs by language (Java's is the widest, PHP's the narrowest); the core covers what a runtime lacks.

**Defaults and overrides.** Every setting has a library default that a deployment may override in its configuration ([deployment configuration schema](../interfaces/schemas/deployment-config-v1.schema.json), with [examples](../interfaces/examples/deployment/); precedence: library default, then the deployment configuration, then the environment variable `PQCA_CRYPTO_BACKEND`):

| Setting | Values | Default |
| :--- | :--- | :--- |
| `crypto.backend` | `native`, `core`, `auto` | `core` |
| `crypto.provider_order` | the order in which `auto` tries backends | `["core", "native"]` |
| `crypto.algorithm_backends` | pins an algorithm to one backend (for example, `{"SLH-DSA-SHA2-192s": "core"}`) | none |
| `io` | `native`, `rust` | `native` where the package provides native I/O, otherwise `rust` |

```json
"crypto": { "backend": "core",
            "algorithm_backends": { "ML-KEM-768": "native", "ML-DSA-65": "native" } },
"io": "native"
```

Overrides choose **who** runs an allowed algorithm; they never widen what is allowed:
* **The effective algorithm set** is always the algorithm registry ∩ the assigned policy profiles (including the minimum security category, Section 7.7) ∩ the algorithms the installed backends serve. For example, PHP's runtime has no ML-DSA, so a PHP deployment always signs with ML-DSA-65 through the core, and a pin of ML-DSA-65 to `native` in PHP is refused at startup.
* **Fail closed:** if a pinned or required backend is not installed, startup refuses with a message naming the algorithm and the missing component; there is no silent fallback.
* **Visible:** at startup the library reports which backend serves each enabled algorithm and records it in the provider inventory, where the policy evaluator sees it (Section 6.2).
* **Validated modules:** when a profile sets `require_validated_module`, only backends running inside a validated module are eligible, whatever the override says (Section 6.2).
* **Configuration, never code:** backends, I/O adapters, databases, secrets stores, and key wrapping are chosen in the deployment configuration, so moving between cloud services, self-managed servers, and on-premises installations requires no application change.
* **The same in every language:** the three settings are read, checked and refused the same way in every language, with the same messages ([`backend-map-v1`](../conformance/vectors/backend-map-v1.json)). `algorithm_backends` lists exceptions only: an algorithm not named follows `crypto.backend`. Each package reports the map (`backends()`, algorithm → `core`, `native` or `none`) and the provider serving each algorithm (`providers()`).
* **What `native` means per language:** the language's own runtime cryptography. Node.js: `node:crypto` on its OpenSSL. **Rust:** the Rust core is the runtime, so `native` and `core` are served by the same providers, the map reports `core`, and one line at startup says so. Java, .NET, Go, PHP and Python: as each native backend is built (table below). The choice inside the Rust core is `crypto.core_providers` (aws-lc, then RustCrypto, by default), each algorithm running in the first provider that offers it.
* **Key generation stays in the Rust core** for every language package: a native backend imports keys only in the core's stored forms and refuses any other form, so every key has one canonical stored form whichever backend later uses it. Seed and expanded private-key forms, and classical key encodings, are where libraries implementing the same standards differ most. (For independent implementations, Spec 1.0 fixes the stored key forms by vectors.)
* **`native` does not select a cryptographic module:** a deployment that must use a particular module sets `crypto.core_providers` and `require_validated_module`, and checks the provider inventory, which records what ran (backend and provider), not the word in the configuration.
* **Through the C ABI** the language package serves `native` and reads `PQCA_CRYPTO_BACKEND`; it passes the core only what the core serves. A `native` that reaches the C ABI (`crypto.backend native`, a pin to `native`, or `auto` without `core`) is refused: in a package without a native backend, every algorithm runs in the core.

**The C ABI** (`include/pqc_agility.h`) serves every language: opaque handles driven by named operations with JSON requests and responses, so new operations never change the ABI. It is offered in three forms, all available: the **engine** form (key resolution and I/O by the Rust adapters), the **sans-I/O** form (the language performs I/O and passes resolved keys, imported once under an opaque identifier; for `io = native` over the core), and the **provider** form (single primitive operations, so a native implementation running `auto` can delegate individual algorithms to the core; post-quantum, post-quantum hybrid, and composite algorithms at security category 3 or above, never a classical algorithm on its own). Fields, blind indexes, log fields, Mode C subject fields, wire envelopes, and files are available in the engine and sans-I/O forms. Details: [interface contracts, Execution Model](../interfaces/contracts.md#execution-model-sans-io-core).

| Language / runtime | Native backend | Core through the C ABI | Notes |
| :--- | :--- | :--- | :--- |
| **Java and other JVM languages** (Kotlin, Scala) | JDK 24+ (ML-KEM, ML-DSA); Bouncy Castle for SLH-DSA and composite | Foreign Function & Memory API (JDK 22+); JNI for earlier JDKs | Built-in JDK providers are not FIPS-validated |
| **.NET** (C#, F#, VB.NET) | .NET 10 (`MLKem`, `MLDsa`, `SlhDsa`, `CompositeMLDsa`) on Windows CNG or Linux OpenSSL 3.5+ | P/Invoke | Core needed on macOS; several .NET PQC classes are experimental |
| **Node.js / TypeScript** | `node:crypto` (24.7+, OpenSSL 3.5): ML-KEM, ML-DSA, SLH-DSA, the hybrid and the composites from their parts (0.2.0-beta.2, preview) | FFI library (Koffi) | Core for KMAC256 (no KMAC in `node:crypto`) |
| **Python** | `cryptography` 48+ (ML-KEM, ML-DSA) | `cffi` (package `pqc-agility`, the first binding) | Core for SLH-DSA and composite |
| **Go** | `crypto/mlkem` (1.24+), `crypto/mldsa` (1.26+) | cgo | Core for SLH-DSA and composite; cgo complicates cross-compilation |
| **PHP** | `sodium_compat` 2.6+ (pure PHP; PHP 8.5+): ML-KEM-768, X-Wing, ML-DSA-44 | PHP FFI | Core for ML-DSA-65/87, SLH-DSA, and composites; ML-DSA-44 is outside the registry (Category 2) and X-Wing is disabled in every preloaded profile |
| **Ruby** | Unconfirmed | Ruby FFI | Core only |
| **Rust** | The Rust core itself | Not needed: the Rust crates directly | Providers: `aws-lc-rs`, `openssl`, RustCrypto |
| **C / C++** | OpenSSL 3.5+, AWS-LC, BoringSSL | The C ABI directly | |
| **Swift** (Apple platforms) | CryptoKit (OS 26: ML-KEM, ML-DSA, X-Wing) | Swift C interop | Core for SLH-DSA |

Current versions and support details are maintained in the [Runtime & Provider Compatibility Matrix](compatibility/runtime-and-provider-matrix.md).

**What a native backend replaces, and what stays in the core.** A native backend replaces only the cryptographic primitives of the data operations: protecting and opening fields, blind indexes, files, wire envelopes, and log fields. Everything that keeps state consistent across processes and languages stays in the Rust core in every language, whichever backend serves the algorithms: provisioning and rotation, the key lifecycle audit chain and its signed checkpoints, erasure, legal holds, the restore replay, the erasure event chain, the key change check before every operation, and UUIDv7 generation. Two implementations of these would have to agree on every byte they hash, sign, or store, and on every lock they take. A language that ever implements one of them itself must match the contract vectors byte for byte: `audit-chain-001`, `audit-checkpoint-001` and `audit-checkpoint-002`, `erasure-chain-001`, `erasure-checkpoint-001`, `identifiers-v1`, and the adapter scenarios `adapter-scenarios-v1` ([language packages](language-packages.md)).

**Execution model:** the cryptographic core performs no I/O. It takes resolved keys and metadata and returns bytes, synchronously, so the same core serves synchronous and asynchronous Rust applications and every language that calls it through FFI, without the library starting or nesting an async runtime. Key resolution and persistence sit behind the repository ports, with synchronous and asynchronous adapters; protected business data is persisted by the host in its own transaction ([interface contracts, Execution Model](../interfaces/contracts.md#execution-model-sans-io-core)).

---

# Part II — Normative Specification

*For implementers of the library and its language bindings: the data model, byte-level formats, and workflows that every implementation must follow so that implementations interoperate.*

## 7. Policy Model: Regulatory Mandates, Cryptographic Baselines & Transition Guidance

Different jurisdictions expect different algorithm combinations and deadlines, and those deadlines move—often earlier. For example, National Security Memorandum 10 set 2035 as the US federal target for completing PQC migration; Executive Order 14412 (June 2026) moved key establishment for the most sensitive systems to 31 December 2030 and digital signatures to 31 December 2031. The core cryptographic design does not change between jurisdictions. What changes is **which algorithms are enabled, which combinations are required, and by when**—and the library treats all of that as dated, versioned data.

### 7.1 Terminology

**Cryptographic terms.** Each algorithm is named by its job. Where a term has more than one meaning in the industry, this is the one used here.

| Term | Meaning here | Examples | Source |
| :--- | :--- | :--- | :--- |
| **Symmetric algorithm** | The same secret key protects and opens, or creates and checks | `AES-256-CTR`, `HMAC-SHA512` | |
| **Asymmetric algorithm** | A key pair: a public key that can be shared and a private key that is kept secret (public-key cryptography) | `ML-KEM`, `ML-DSA`, `X25519` | |
| **Encryption** | Makes data unreadable without the key; does not show whether the data was changed | `AES-256-CTR` | SP 800-38A |
| **Message authentication code (MAC)** | Shows that data was not changed and came from a holder of the secret key; anyone who can check a MAC can also create one | `HMAC-SHA512`, `KMAC256` | FIPS 198-1, SP 800-185 |
| **Digital signature** | Shows that data was not changed and who signed it; only the private key creates it, anyone with the public key can check it | `ML-DSA-65`, `ML-DSA-87`, `SLH-DSA` | FIPS 204, FIPS 205 |
| **Key encapsulation (KEM)** | Creates a new secret key for the holder of a public key, with a ciphertext that only the private key opens | `ML-KEM-768`, `ML-KEM-1024`, `X25519MLKEM768` | FIPS 203, SP 800-227 |
| **Key exchange** | The two sides of a connection agree on a secret key, as in the TLS 1.3 handshake | `X25519MLKEM768` in TLS 1.3 | RFC 8446, RFC 10024 |
| **Post-quantum hybrid** | A post-quantum and a classical algorithm combined, so that an attacker must break both: a hybrid KEM, or a composite signature. The IETF calls this a *PQ/T hybrid* (post-quantum/traditional). "Hybrid" is never used alone, because it also names the combination of asymmetric and symmetric algorithms | `X25519MLKEM768`; `MLDSA65-Ed25519-SHA512` | RFC 9794; RFC 10073 |
| **Data key** | The symmetric key that encrypts one value, file, or message | | |
| **Public-key envelope** | Mode B (Section 9.2): a new data key for each value, delivered by key encapsulation to the reader's public key; the value itself is encrypted with a symmetric algorithm. A form of hybrid public-key encryption in the general sense, not the HPKE standard (RFC 9180) | `X25519MLKEM768` with `AES-256-CTR` | |
| **Blind index** | A keyed hash (MAC) of a normalised value, so that equal values can be found without decrypting | `HMAC-SHA512` | |
| **Security category** | NIST's levels 1 to 5 of strength against attack, including by quantum computers; category 3 is as hard to break as AES-192, category 5 as AES-256 (Section 7.7) | `ML-KEM-768`: 3; `ML-KEM-1024`: 5 | NIST IR 8547 |

Configuration values keep their names: `pqc_mode = 'hybrid'`, `kem_mode = 'hybrid_pqc'`, and profile codes such as `EU_BSI_HYBRID` denote post-quantum hybrids.

**Policy terms.**

* **Policy authority:** a body that issues publications—for example, a statutory regulator (RBI, MAS), a standards body (NIST), a national cybersecurity agency (BSI, NCSC, CSA), a government executive (the White House / OMB), or a supranational body (the European Union).
* **Policy publication:** a single document issued by an authority—a regulation, directive, executive order, master direction, notice, standard, technical guideline, report, roadmap, or consultation. Legal force is recorded **per publication, not per authority**, because one authority often issues both binding and non-binding publications.
* **Enterprise cryptographic policy:** the effective policy an organization applies, derived from the publications it follows plus its own stricter rules. The library is the **crypto-agility control framework** that enforces and reports on that policy.

Each publication is classified by **category** and **legal force**:

| Category | Meaning | Examples |
| :--- | :--- | :--- |
| `binding_mandate` | Legally binding on its stated scope | RBI Master Directions; DORA; NIS2 (as transposed into national law); EU Cyber Resilience Act; EO 14412 and OMB M-26-15 (US federal agencies); MAS Notices; CSA Codes of Practice (critical information infrastructure owners) |
| `cryptographic_baseline` | Defines which algorithms and parameter sets are approved | NIST FIPS 203/204/205, SP 800-56C, SP 800-131A; BSI TR-02102 |
| `transition_guidance` | Timelines and migration advice | NIST IR 8547; UK NCSC PQC migration timelines; EU Coordinated Implementation Roadmap for PQC; CSA quantum-safe handbook |
| `proposed` | Consultation or committee stage, not yet in force | RBI Q-SAFE / SETU expert committee report; MAS consultation on a quantum-safe migration circular |

| Legal force | Meaning |
| :--- | :--- |
| `binding` | Legally binding on the entities it addresses |
| `binding_within_scope` | Binding only for a defined audience (e.g., FIPS for US federal agencies; NIST publications act as reference baselines elsewhere) |
| `de_facto` | Not binding by itself, but commonly made mandatory through contracts, procurement, or sector rules (e.g., BSI TR-02102) |
| `advisory` | Guidance and benchmarks (e.g., UK NCSC, unless adopted by a regulator such as the FCA or PRA) |
| `not_yet_in_force` | Proposed, under consultation, or awaiting adoption |

### 7.2 Three-Layer Algorithm Model

| Layer | Controlled by | Contents | Changeable? |
| :--- | :--- | :--- | :--- |
| **1. Denylist** | Library code | `none`, `MD5`, `SHA-1`, `DES`, `3DES`, `RC4`, `AES-ECB`, IV reuse | Never configurable |
| **2. Algorithm registry** | Library releases | Every algorithm and post-quantum hybrid combination assessed as technically sound, whether or not any authority endorses it | Extended by library releases; authority-neutral |
| **3. Policy profiles & deployment settings** | The deploying organization | Which registry algorithms are enabled, starting from preloaded default profiles | Through provisioning methods, with an audit trail; only registry algorithms can be enabled |

* **Endorsement is data, not code.** Whether an authority approves, restricts, or disallows an algorithm is recorded only in that authority's publication rules. A request from one authority to stop using an algorithm becomes a rule in its own profile; deployments following other authorities are unaffected.
* **Supported but not endorsed:** `XCHACHA20` is in the registry as technically sound but is not endorsed by the NIST or BSI baselines, so it is **disabled in every preloaded profile**. A deployment may enable it; if its profile includes a baseline that does not endorse it, the policy evaluator reports a non-conformance. Practical constraints: it requires libsodium or the Rust core (OpenSSL does not provide it), limits a single file to 256 GiB, and cannot be used where FIPS 140-validated cryptographic modules are required.
* **Classical algorithms only as components of post-quantum hybrids:** new key versions use pure post-quantum or post-quantum hybrid algorithms. The classical public-key algorithms in the registry (`X25519`, `Ed25519`, `Ed448`, `ECDSA-P384`) are used only as components of `X25519MLKEM768` and the RFC 10073 composites, which are a transition measure: NIST IR 8547 deprecates quantum-vulnerable algorithms after 2030 and disallows them after 2035. Standalone `Ed25519` and `RSA-4096` are **verify-only** (`legacy_verify_only`), kept to verify data signed before migration. No classical-only key establishment or public-key encryption (RSA, ECDH, ECIES) is offered.
* **Opt-in combinations:** `MLDSA87-ECDSA-P384-SHA512` is supported but **disabled in every preloaded profile** (from policy pack 2026.12.3). EdDSA does not depend on a secret per-signature nonce, and `MLDSA87-Ed448-SHAKE256` provides the same NIST security category 5. Deployments whose PKI or hardware requires P-384 may enable it.
* **Registry lifecycle (`registry_status`):** `candidate` → `supported` → `deprecated` → `withdrawn`. A **deprecated** algorithm is announced for removal: it cannot be used for new key versions in any role, including as a component, while existing data remains verifiable and decryptable and the policy evaluator reports key versions that still use it as transition actions. A **withdrawn** algorithm is removed in a later major library release, after which data protected with it must already have been re-protected. Status changes ship with library releases and follow the dates of the publications deployments follow (for example, the NIST IR 8547 milestones); a withdrawn `algorithm_name` is never reused.

### 7.3 Logical Data Model

All tables below are append-only for policy facts: a change is recorded as a new row whose `supersedes_*_id` points at the row it replaces, together with the date the change became known (`recorded_at`). Existing rows are never updated or deleted—the reference schema grants no role `UPDATE` or `DELETE` on these tables—so the full history of every rule and deadline is preserved. The current view of each fact is the set of rows that no other row supersedes.

| Entity | Key attributes |
| :--- | :--- |
| `crypto_algorithm_registry` | `algorithm_id` (a fixed UUID shipped with the library, identical in every installation); `algorithm_name` (unique and immutable once released, e.g., `AES-256-CTR`, `ML-KEM-768`, `ML-DSA-65`, `X25519MLKEM768`, `HMAC-SHA512`, `HKDF-SHA-256`); `algorithm_type` (`cipher`, `kem`, `signature`, `mac`, `kdf`, `hash`); `pqc_mode` (`symmetric`, `classical`, `pure_pqc`, `hybrid`); post-quantum hybrid components with their **fixed order** and combining KDF; fixed sizes (public key, ciphertext, signature, IV); NIST security category; required provider capability; `selectable_standalone` (0 = usable only as a component), `legacy_verify_only`, and `registry_status` (lifecycle in Section 7.2) |
| `policy_authorities` | name, jurisdiction, `authority_type` (`statutory_regulator`, `standards_body`, `national_cybersecurity_agency`, `government_executive`, `supranational_body`) |
| `policy_publications` | authority, title, `publication_type`, `publication_category`, `legal_force`, applicability scope, lifecycle status (`draft`, `consultation`, `final`, `superseded`, `withdrawn`), version, publication date and its precision, effective date, URL, `verification_status`, `supersedes_publication_id` |
| `publication_algorithm_rules` | publication, algorithm, status (`approved`, `approved_hybrid_only`, `acceptable`, `legacy_use`, `deprecated`, `disallowed`), `recommendation` (`recommended_default`, `recommended`, `none`—recorded only where the publication itself recommends the algorithm), `effective_from`, scope, source reference (section or page), `verification_status`, `recorded_at`, `supersedes_rule_id` |
| `publication_milestones` | publication, milestone type (CBOM inventory, migration plan, key establishment migrated, signatures migrated, migration completed, deprecation, disallowance), scope (e.g., all systems, high-value assets, critical information infrastructure, regulated financial entities), **`due_date` as a full date** with its precision (`day`, `month`, `year`; month and year stored as the period's last day), source reference, `verification_status`, `recorded_at`, `supersedes_milestone_id` |
| `publication_requirements` | non-algorithm requirements such as CBOM format, reporting cadence, inventory scope, and vendor disclosures |
| `crypto_policy_profiles` | name (e.g., `NIST_FIPS`, `RBI`, `EU_BSI_HYBRID`), `planning_lead_time` (e.g., 18 months), `require_validated_module`, `minimum_security_category` (Section 7.7), data-pack version |
| `crypto_policy_profile_publications` | which publications a profile follows |
| `crypto_policy_profile_algorithm_settings` | which registry algorithms a profile enables (layer 3 of the algorithm model) |
| `crypto_policy_profile_defaults` | the default algorithm per purpose (`cipher`, `kem`, `signature`, `mac`, `blind_index`, `kdf`, `key_wrap`, `file_hash`) for each profile |
| `crypto_policy_data_packs` | imported data packs: name, version, publication date, content hash |
| `crypto_policy_profile_assignments` | which profile applies to each tenant (`org_id`) or counterparty |
| `crypto_transition_actions` | finding, affected `key_label` / `key_version`, required change, internal due date, severity, state (`proposed`, `approved`, `in_progress`, `done`, `dismissed`), audit fields |

The key metadata tables (Section 8.2) reference algorithms by registry `algorithm_id`. Configuration, data packs, and canonical byte formats (`KEM_DEK:v1`, `FILE_HEADER:v1`) use the `algorithm_name`; because names appear in signed and derived bytes, a released name is never changed—a naming change is a new registry entry, and the old entry is withdrawn. The reference MySQL DDL for these tables is published in [`schema/mysql/`](../schema/mysql/) and the corresponding repository interfaces in [`interfaces/contracts.md`](../interfaces/contracts.md) (Appendix A).

### 7.4 Combining Publications into a Profile

* A profile may follow several publications—for example, a bank in India serving EU customers may follow RBI publications together with the EU roadmap and BSI TR-02102.
* **Rules over time:** for one publication and algorithm, the applicable rule on a given date is the non-superseded rule with the latest `effective_from` on or before that date. A status change announced in advance—for example, *deprecated after 2030*—is therefore a separate rule with a future `effective_from`, not a supersession; supersession is reserved for corrections and revised publications.
* **The strictest rule wins:** an algorithm is usable only if every followed publication that addresses it allows it, and when several milestones apply, the **earliest due date** wins. Statuses are ordered from least to most restrictive as `approved` < `acceptable` < `approved_hybrid_only` < `legacy_use` < `deprecated` < `disallowed`; the effective status is the most restrictive among the followed publications that address the algorithm.
* **Every enabled algorithm must be permitted** by at least one publication its profile follows; otherwise the evaluator reports the profile's own settings. Policy data packs are validated against this rule before release.
* **Profile algorithm settings apply to new key versions.** Existing key versions keep protecting new values, and remain usable for verification and decryption, until the planned rotation replaces them or a followed publication's rule disallows their algorithm, so data protected before a migration stays readable while it is re-encrypted. After a profile or policy pack change, the policy evaluator proposes the rotations (transition actions) for key versions whose algorithms the profile no longer enables.
* **Recommendation is not approval.** A rule's `recommendation` records only what the publication itself recommends (for example, NIST IR 8547 recommends ML-KEM-768 as the default parameter set); an approved or acceptable algorithm without a recommendation is permitted, not preferred.
* **Profile defaults:** each profile names one default algorithm per purpose, used when a key version is provisioned without naming an algorithm. A default must be enabled in the profile and match its purpose. Preloaded defaults follow the Recommended Defaults of Section 9.2; a post-quantum hybrid profile defaults to the post-quantum hybrid KEM and a composite signature.
* **Minimum security category:** a new key version's cipher, key encapsulation, signature, and key wrap must reach the profile's `minimum_security_category`; with several assigned profiles, the highest minimum applies (Section 7.7).
* **Planning lead time:** internal due dates are calculated ahead of external ones (`due_date − planning_lead_time`), so a deadline that moves earlier lands inside an already-planned buffer.
* An organization may add stricter internal rules on top of a profile, never weaker ones.

### 7.5 Policy Evaluator & Transition Actions

* A **policy evaluator** runs at startup and on a schedule. It compares every active key version with its profile's effective policy and milestones.
* Each finding is recorded as a `crypto_transition_actions` row—for example: *key label `customer-pii` version 3 uses `ML-DSA-65`; the assigned profile requires post-quantum hybrid signatures from a given date; proposed action: provision version 4 with `MLDSA65-Ed25519-SHA512` by the internal due date.*
* The publication's legal force sets the severity of a finding:

| Source | Severity |
| :--- | :--- |
| `binding` / `binding_within_scope` | Violation |
| `de_facto` or `cryptographic_baseline` | Non-conformance |
| `transition_guidance` | Advisory |
| `proposed` / `not_yet_in_force` | Watch item |

* **Out-of-band changes:** the evaluator also compares each current-state row with its latest history snapshot; any difference (a change made outside the library) is recorded as an `out_of_band_change` finding.
* Actions are **never executed automatically**. An authorized administrator approves them and carries them out through the provisioning methods (Section 8.2) and the rotation flow (Section 11). Non-algorithm requirements (`publication_requirements`) produce checklist actions through the same workflow.
* When a proposed publication becomes binding, only its status changes; the severity of related findings rises automatically.

### 7.6 Policy Data Packs & Default Profiles

* Authorities, publications, rules, milestones, and default profiles ship as **versioned, dated data packs**. The canonical form is a JSON file validated by a published JSON Schema; database-specific imports (e.g., MySQL) are generated from it. Entries are referenced by natural keys, and identifiers are derived at import time as deterministic UUIDv8 values (SHA-256 name-based, RFC 9562), so every installation gets the same identifiers and re-importing a pack is idempotent. Each rule, milestone, and requirement cites its source publication and section and records its **provenance** (`verification_status`: read in the publication itself, reported by secondary sources, or still to be verified). The first pack, `pqca-core` 2026.12.0, is published in [`policy-packs/`](../policy-packs/README.md).
* Deployments load a pack at installation, starting from **preloaded default profiles** (e.g., `NIST_FIPS`, `RBI`, `EU_BSI_HYBRID`, `UK_NCSC`). After deployment, organizations adjust settings through the provisioning methods; every change is recorded in the audit log.
* When an authority publishes a change, a new data pack is released. Importing it adds new rows and preserves history; no code change is required.
* **Preloaded settings are written once.** A later pack changes a preloaded default only through `setting_revisions`: the import applies a revision only where the setting still holds the value the library preloaded (its `reason` begins with `Preloaded default`), records a new `record_version` with a history snapshot, and leaves settings the organization has changed untouched. Provisioning methods therefore always record the organization's own reason for a change.
* **Responsibility:** the library enforces and reports on the configured rules. The accuracy of those rules and their legal interpretation for a given organization remain the responsibility of that organization's compliance function.

### 7.7 Security Categories

NIST IR 8547 (Section 4.1, Tables 1–8) describes post-quantum strength with five **security categories**, each defined by a reference attack on a symmetric primitive, because the cost of future quantum attacks cannot be stated reliably in bits:

| Category | At least as hard to break as | Algorithms in the registry |
| :--- | :--- | :--- |
| 1 | Key search on AES-128 | `SLH-DSA-SHA2-128s` |
| 2 | Collision search on SHA-256 | `SHA-256` (collision; preimage Category 5) |
| 3 | Key search on AES-192 | `ML-KEM-768`, `X25519MLKEM768`, `X-WING`, `ML-DSA-65`, `MLDSA65-Ed25519-SHA512`, `SLH-DSA-SHA2-192s` |
| 4 | Collision search on SHA-384 | `SHA-384` (collision) |
| 5 | Key search on AES-256 | `AES-256-CTR`, `AES-256-KW`, `ML-KEM-1024`, `ML-DSA-87`, `MLDSA87-Ed448-SHAKE256`, `MLDSA87-ECDSA-P384-SHA512`, `SLH-DSA-SHA2-256s`, `SHA-512` |

The registry records each algorithm's category in `nist_security_category`. A post-quantum hybrid or composite takes the category of its post-quantum component. Hashes record their collision category. Classical algorithms, MACs, and KDFs have none: NIST IR 8547 (Section 4.1.3) treats approved symmetric primitives with at least 128 bits of classical strength as at least Category 1, and every MAC and KDF in the registry uses keys and outputs of 256 bits or more.

* **A protected value is as strong as its weakest public-key algorithm.** Symmetric encryption is already Category 5, so the category of a field, file, or payload is set by its signature and, in Mode B, its key encapsulation: the defaults `ML-KEM-768` and `ML-DSA-65` make it Category 3, which is the level NIST recommends as the default (`ML-KEM-768`, Section 4.1.2). Mode A (per-purpose symmetric key) has no quantum-vulnerable confidentiality at rest; its exposure is the channel that delivers keys from the KMS or secret store, which must use TLS 1.3 with a post-quantum hybrid key exchange (Section 5).
* **Choose the category by how long the protection must hold** (NIST IR 8547 Section 3: the years data must stay secure plus the years a migration takes). Category 3 suits most data. Category 5 suits signatures that must stay verifiable for decades (audit chains, archives, legal and financial records), US national security systems (CNSA 2.0 specifies ML-KEM-1024 and ML-DSA-87), and any authority that requires it. TLS follows the same logic: `X25519MLKEM768` is Category 3, `SecP384r1MLKEM1024` is Category 5.
* **Minimum category per profile.** `crypto_policy_profiles.minimum_security_category` (default 3; every preloaded profile uses 3 from policy pack 2026.12.4) is the lowest category accepted for a new key version's cipher, key encapsulation, signature, and key wrap. A request below it is refused, an existing key version below it is reported as a `below_minimum_security_category` finding (Section 7.5), and pack validation rejects a preloaded profile that enables such an algorithm. Hashes are outside the floor because their uses are fixed by the formats (`FILE:v1` uses SHA-512; public-key fingerprints use SHA-256, whose preimage resistance is Category 5). An organization may raise the minimum (for example, to 5); lowering it to enable `SLH-DSA-SHA2-128s` is a recorded change through the provisioning methods.
* **Not in the registry:** `ML-DSA-44` (Category 2, or 1 with a random bit generator below 192 bits of strength, NIST IR 8547 Table 3) and `ML-KEM-512` (Category 1), which fall below the preloaded minimum.

## 8. Cryptographic Metadata Store & Physical Data Model

### 8.1 Application-Layer Primary Key Generation (`UUIDv7`)

Although modern databases such as **PostgreSQL 18+** offer native `uuidv7()`, generating `UUIDv7` identifiers **inside the application / microservice layer** prior to executing `INSERT` queries provides decisive architectural and operational advantages:

1. **Zero Database Roundtrips:** The application knows the primary key in memory before executing an `INSERT`, eliminating `RETURNING id` clauses or secondary `SELECT` queries.
2. **Simplified Parent-Child & Bulk Inserts:** When persisting an aggregate (e.g., an `Order` and 50 child items), the application generates the parent UUID in memory, assigns it as the foreign key across all child rows, and executes a single bulk insert within one transaction.
3. **Native Outbox & Event-Driven Support:** Services construct domain/integration events, write both the entity and Outbox record to the database, and publish to message brokers using the exact same ID without waiting for database round-trips.
4. **Built-In Idempotency & Safe Retries:** On network timeout, the caller already holds the generated UUID and can safely retry the `INSERT` (`ON CONFLICT DO NOTHING` / `INSERT IGNORE`) without creating duplicate records.
5. **Offloaded CPU & Horizontal Scalability:** Cryptographically secure random number generation (CSPRNG) and sub-millisecond monotonic counters run on stateless, horizontally scalable application nodes rather than consuming primary database CPU.
6. **Database Agnosticism & Portability:** Keeps schemas portable across MySQL 8.x, MariaDB, and PostgreSQL versions without relying on vendor-specific functions or slow user-defined functions (UDFs).
7. **True Event Creation Timestamps:** The embedded timestamp reflects when the business event actually occurred in the application rather than when a queued database transaction committed.

* **Operational Guardrails:** Enforce strict **NTP synchronization** across application nodes against clock skew, and generate identifiers monotonically within each process (below). Manual or ETL scripts that insert rows obtain identifiers from the same generator (for example, through a small command-line tool); the database never generates them.
* **Generation versus storage representation:** generation is application-level and database-independent (`IIdGenerator`); each storage adapter chooses how to store the value:

  | Store | Representation |
  | :--- | :--- |
  | MySQL, MariaDB (reference schema) | `CHAR(36) CHARACTER SET ascii COLLATE ascii_bin`, lowercase |
  | PostgreSQL | native `uuid` |
  | SQL Server | `CHAR(36)` with a binary collation (`uniqueidentifier` sorts by a different byte order and loses insert locality) |
  | MongoDB | BSON `Binary` subtype 4 (shown as `UUID("…")` by the shell and tools), with every driver set to `uuidRepresentation=standard` |

  Whatever the representation, **signed inputs, derived inputs, wire envelopes, logs, and the sidecar `record_pk` always use the canonical lowercase 36-character string** (Section 9.1). An adapter converts at its boundary, and values read back must compare equal to the canonical string. **A representation must show the identifier as that string in the database's own console:** text, or a native UUID type. Raw binary columns such as `BINARY(16)` are not used: consoles, query logs, and error messages would show bytes, and readability during triage outweighs the 20 bytes saved per value.
* **UUIDv7 only, for every identifier the library creates** (key rows, history snapshots, audit and erasure events, legal holds, head rows), through the `IIdGenerator` port, except the shipped reference data below. The database never generates identifiers. Not used:
  * **UUIDv8:** RFC 9562 fixes only its version and variant bits and leaves the other 122 to the designer, so a UUIDv8 is time-ordered only if its layout makes it so, and every binding would have to implement the same layout. What a custom layout would add is covered here already: ordering within a process and throughput come from the monotonic counter (below), and finer timestamps would not order identifiers across nodes, whose clocks agree only to about a millisecond.
  * **UUIDv4:** no time order, so it scatters inserts across B-tree indexes.
* **Identifiers the application supplies** (`org_id`, `data_subject_id`, actor identifiers, record keys) may be any canonical UUID; UUIDv7 is recommended. The library depends only on the canonical lowercase 36-character form, never on their version or order.
* **Shipped identifiers:** the algorithm registry ships fixed identifiers (UUIDv7 values, the same in every installation), and the policy data packs derive theirs from the pack name and each natural key (name-based UUIDv8, SHA-256, RFC 9562 Appendix B.2; Section 7.6), so every installation gets the same ones. They identify shipped reference data, nothing orders by them, and they are the only fixed identifiers: no other row has a fixed or placeholder identifier.
* **Monotonic UUIDv7 generation (RFC 9562 Section 6.2, Method 1, 26-bit counter):** within one process, every new identifier is greater than the previous one.
  * **Layout (128 bits):** 48-bit Unix milliseconds, version `7`, the counter's upper 12 bits (`rand_a`), variant `10`, the counter's lower 14 bits, and 48 random bits. Vector suite `identifiers-v1.json` (`uuid_v7_layout`) fixes the bit placement.
  * When the millisecond advances, the counter restarts at a random value below 2^25; within the same millisecond, it increments by one. This guarantees at least 33,554,432 identifiers per millisecond per process before overflow (about 33 billion per second) while the starting point stays unpredictable.
  * On counter overflow, the generator advances its timestamp by one millisecond ahead of the clock and restarts the counter; it never repeats or decreases a value.
  * If the system clock moves backwards, the generator keeps its last timestamp and continues counting until the clock catches up.
  * The 48 random bits come from a CSPRNG for every identifier, drawn in batches so that high generation rates do not need one system call per identifier. Two processes produce the same identifier only if they share the millisecond, the counter value, and all 48 random bits.
  * **Counter length (RFC 9562 allows up to 42 bits):**

    | Counter | Guaranteed per millisecond, per process | Per second | Random bits per identifier |
    | :--- | :--- | :--- | :--- |
    | 12 bits (`rand_a` only) | ≥ 2,048 | ≈ 2 million | 62 |
    | **26 bits (this specification)** | **≥ 33,554,432** | **≈ 33 billion** | **48** |
    | 42 bits (RFC maximum) | ≥ 2.2 × 10^12 | ≈ 2.2 × 10^15 | 32 |

    The counter restarts at a random value in the lower half of its range each millisecond, so the guarantee is half the range. A single process cannot use more than a small fraction of the 26-bit range: generating an identifier (lock, counter, random bytes, formatting) costs tens of nanoseconds, which caps one process at tens of millions per second—tens of thousands per millisecond, about 15 counter bits. Event pipelines such as Kafka producers scale by adding producers, and each process has its own counter. A longer counter would only remove random bits.

    **Why the counter length is fixed at 26 bits (not configurable):**
    1. *Throughput:* a process cannot exhaust it (above); the limits of event pipelines and databases lie elsewhere (brokers, network, inserts).
    2. *Uniqueness margin:* a 42-bit counter leaves 32 random bits instead of 48.
    3. *Portability:* one layout keeps every language binding and the conformance vectors single and simple.
    4. *Reversible if ever needed:* a longer counter fits the same 128 bits with the same ordering and storage, so a counter-length setting can be added later, on measured need, without migrating data.
  * Throughput beyond millions of identifiers per second is a matter of the counter length, not of finer timestamps: clocks are synchronized across nodes only to about a millisecond, so nanosecond timestamps (for example, in a custom layout) would order identifiers within one process—which the counter already does—but not across nodes.
  * The generator's state (last timestamp, counter) is shared by all threads of the process under a lock or an atomic update.
  * Ordering across processes and nodes is only approximate (clock skew, independent counters). **No correctness property depends on identifier order:** ordering uses `record_version`, stored timestamps, and the hash chains (identifiers break ties only); uniqueness rests on the random bits and unique constraints.
* **What identifiers reveal:** a UUIDv7 reveals its creation time to the millisecond, and an identifier the application supplies reveals whatever its own layout carries. Identifiers exposed outside the trust boundary—URLs, partner-facing `data_subject_id` values, wire envelopes—must not be relied on to hide when a record was created or which tenant or node created it. Where that matters, expose a separate, unrelated identifier at the boundary and keep the mapping in the application.
* **Distributed (range-sharded) databases:** time-ordered keys concentrate new inserts on the newest key range. Single-primary databases (MySQL, PostgreSQL, SQL Server) benefit from this locality and use UUIDv7 as is. Range-sharded systems (CockroachDB, Spanner, TiDB, YugabyteDB, MongoDB sharded on `_id`) would route every insert to one shard, so they keep UUIDv7 and let the database distribute by a hash of the key—a hashed shard key, a hash-sharded index, or hash partitioning. Identifiers, signatures, and canonical forms are unchanged.
  * Large tables are distributed by the identifier they are looked up by: `crypto_envelopes` by `record_pk`, `data_subject_keys` by `data_subject_id`, the replay guard by `message_id` (Section 10, 9.5).

### 8.2 Cryptographic Metadata Store Design (Three-Table Isolation)

Encryption/KEM keys, signature/MAC keys, and blind-index keys are maintained in three separate metadata tables—one per key type of the three-way key isolation—supporting both **shared application-scope keys (`org_id IS NULL`)** and **tenant-dedicated keys (`org_id = <tenant_uuid>`, any canonical UUID from the adopting application; `UUIDv7` recommended)**, plus `metadata_schema_version` and `algorithm_metadata_json` for backward-compatible future schema evolution:

* **Application-Layer Uniqueness Guardrail (`org_id IS NULL`):** Because SQL engines such as MySQL treat `NULL` values as distinct inside composite `UNIQUE` indexes (`(org_id, key_label, key_version)`), the key provisioning workflow explicitly validates in the application layer that no duplicate `(key_label, key_version)` already exists where `org_id IS NULL` prior to inserting a new shared application-scope key version.

1. **Encryption & KEM Metadata Table (`encryption_key_metadata` / `message_encryption_keys`):**
   * Stores `key_label`, `key_version`, `org_id`, `metadata_schema_version`, `key_owner` / `counterparty_id`, `encryption_algorithm` (`AES-256-CTR`; `XCHACHA20` where enabled), `kem_algorithm` (`ML-KEM-768`, `ML-KEM-1024`, `X25519MLKEM768`; unset for Mode A), `output_encoding` (`BASE64` | `HEX`), the secrets-store adapter (`secret_store_provider`) and hosting model (`secret_store_hosting`: self-hosted, third-party managed, or third-party hosted with self-managed keys), references `secret_key_ref` (Mode A symmetric key or Mode B decapsulation key), `public_key_ref`, `certificate_ref`, `public_key_fingerprint`, `algorithm_metadata_json`, audit fields, and lifecycle `is_active_status` (`active`, `verify_decrypt_only`, `compromised_revoked`, `disabled`, `destroyed`).
   * `kem_mode` and `pqc_mode` are **derived** from the registry entry of `kem_algorithm` and `ds_algorithm` (`none` when `kem_algorithm` is unset); they are not stored, so they can never contradict the algorithm. RSA/ECC-era bit-strength columns are not used: the registry records each algorithm's NIST security category and exact sizes.
   * **IVs and nonces belong to each ciphertext, never to a key.** A fresh random IV is generated per encryption and stored with that ciphertext (Section 8.3). The IV length is set by the algorithm: **16 bytes for `AES-256-CTR`** and a **24-byte nonce for `XCHACHA20`** (draft-irtf-cfrg-xchacha). Reusing an IV under the same key in a counter or stream mode exposes the XOR of the plaintexts, so no shared-IV scope is offered.
   * Algorithm columns (`encryption_algorithm_id`, `kem_algorithm_id`, and likewise in the other key tables) hold registry `algorithm_id` values (Section 7.3); a value outside the registry is rejected.
2. **Signature & MAC Metadata Table (`message_digital_signature_keys`):**
   * **Ciphertext Signature / MAC Config (`*_ds`):** `ds_algorithm` (`ML-DSA-65`, `ML-DSA-87`, `SLH-DSA-SHA2-128s/192s/256s`, composite `MLDSA65-Ed25519-SHA512` / `MLDSA87-ECDSA-P384-SHA512` / `MLDSA87-Ed448-SHAKE256` (RFC 10073), `HMAC-SHA256/384/512`; verify-only `Ed25519` and `RSA-4096` for data signed before migration), `ds_output_encoding` (`BASE64` | `HEX`), and references `signing_key_ref` (private key or HMAC secret), `verification_key_ref`, `certificate_ref`, `public_key_fingerprint`.
3. **Blind-Index Metadata Table (`message_blind_index_keys`):**
   * `blind_index_algorithm` (`HMAC-SHA256`, `HMAC-SHA384`, `HMAC-SHA512`, `KMAC256`), `bi_output_encoding` (`BASE64` | `HEX`), and a dedicated `bi_key_ref`, with the same `org_id` / `key_label` / `key_version` binding and lifecycle states as the other two tables.
   * **Self keys only**—counterparties never receive blind-index keys—and rows exist only for key labels that protect searchable fields (Section 8.4).
   * A separate table keeps the three key types apart at the storage level: blind-index keys are used by search paths that need neither signing nor decryption keys, can be granted separately, and carry no counterparty or signature-specific columns.

* **Key Material Storage:** In production, key material lives in an external secrets store—**AWS Secrets Manager** or **HashiCorp Vault** for application keys, and **AWS KMS** or **HashiCorp Vault** for TDE keys—and the metadata tables hold only references (`*_ref` columns) and public-key fingerprints. **Production tables contain no secret key material.** Further providers plug in through the `ISecretKeyStore` adapter. For development and test only, a `dev_database_table` adapter stores key material in a separate `security_keys_dev` database; the library refuses to start in a production profile if any key row uses it.
* **Current State & History:** the key metadata tables hold the **current state** of each key version and are updated in place, so each row keeps a stable identifier (e.g., `mek_id`). Every change increments the row's `record_version`, and the provisioning layer writes a full snapshot of the new state to an append-only history table (`message_encryption_keys_history`, and likewise for the other key and configuration tables) **in the same transaction**, under `SELECT … FOR UPDATE` on the current row. History rows have application-generated UUID identifiers and are unique per (row, `record_version`). No database triggers are used: append-only history and the no-delete rule for key metadata are enforced through grants. Changes made outside the library (for example, on a SQL console) produce no snapshot; the policy evaluator detects them by comparing each current row with its latest snapshot and records an `out_of_band_change` finding (Section 7.5). The key tables carry **no validity-period columns**: a key version's lifecycle is its `is_active_status` (`active`, `verify_decrypt_only`, `compromised_revoked`, `disabled`, and the optional `destroyed`), and the time each state began is recorded in the history table from the first insert onwards. Per-data-subject keys (Mode C) deliberately have no history table, because copies of wrapped keys would defeat erasure (Section 9.8).
* **Business Keys:** protected data, envelopes, and logs reference a key by its business key—`org_id`, `key_label`, `key_version`—never by a row identifier. The business key identifies the key itself and never changes, so metadata changes (for example, moving a key reference from one secrets store to another) never break the link between data and its key.
* **Key Lifecycle & Retention:** By policy, keys are never deleted; retired keys move to `disabled` and are retained so that data under older versions remains recoverable. Organizations that require cryptographic erasure can enable an optional `destroyed` state through configuration (`allow_key_destruction`, default `false`). When enabled, destruction is permitted **only from `disabled`**, so an `active` or `verify_decrypt_only` key can never be removed by accident. *(Trade-off: while disabled keys are retained, backups made under those versions remain decryptable.)*
* **`compromised_revoked` Semantics:** the key is no longer used for encryption or signing, effective immediately. Signatures made with a compromised signing key are no longer trusted, and the affected records are re-signed under a new version. An emergency rotation (Section 11) is started for the affected `key_label`.
* **Key Cache Lifetime:** resolved keys and metadata are cached in memory with a configured maximum lifetime (TTL), so a lifecycle change—especially `compromised_revoked`—takes effect on every application node within a known, bounded time.
* **Counterparty (Partner) Keys:** for B2B and wire channels, partners' public keys are registered in the **same two metadata tables** with `key_owner = 'counterparty'` and a `counterparty_id`: the partner's KEM public key (to encrypt to them) in `message_encryption_keys`, and their signature public key (to verify them) in `message_digital_signature_keys`. They receive the same versioning, lifecycle states, and CBOM coverage as the organization's own keys (`key_owner = 'self'`).
  * Counterparty rows hold **only public-key references, never private keys**. The imported public keys themselves are stored in AWS Secrets Manager, HashiCorp Vault, or another `ISecretKeyStore` provider.
  * Each counterparty records **`partner_org_id`**, the organization identifier the partner uses as `sender_org_id` / `receiver_org_id` in `WIRE:v1` envelopes (unique within the holding tenant). A receiver maps an envelope's `sender_org_id` to the counterparty through it, and the partner's keys carry that identifier in their binding, so the binding in the signed input is checked against the registered partner.
  * Public keys are not secret, but their **integrity** is critical: a substituted partner verification key lets an attacker impersonate the partner, and a substituted encryption key lets them read outbound data. Each row therefore records a `public_key_fingerprint` (SHA-256), and the library rejects a key fetched from the secrets store whose fingerprint does not match.
  * Exchanging, importing, and deploying partner keys is the integrating organization's responsibility.
* **Access Model — Runtime vs. Provisioning Methods:** The library does not manage users or roles. Instead, it exposes two separate sets of methods, and integrators call each set only after their own access checks:
  * **Runtime methods** (encrypt, sign, verify, decrypt, compute blind index) need **read-only** access to the metadata store and fetch key material only for workflows the requesting user is authorized to perform.
  * **Provisioning methods** (add a key version, change lifecycle state, trigger a rotation, destroy a key when enabled) are intended for platform administrator roles (e.g., super admin / site admin). *Adding a key version* inserts the new `key_version` into `message_encryption_keys`, `message_digital_signature_keys`, and—when the label protects searchable fields—`message_blind_index_keys`, **in one transaction**.
  * **Separate credential:** provisioning methods use a separate database credential with write access. The runtime credential is `SELECT`-only, so a provisioning call made from a normal request path fails.
  * Under the **database-per-service** pattern, each service reads its own metadata store; no separate key-metadata service is required.
  * **Optional hardening:** replace static database passwords with short-lived credentials (HashiCorp Vault database secrets engine, AWS RDS IAM authentication) and use mTLS or workload identity between services where available.

* **Chain and counter heads:** three single-row tables record where a chain or a counter stands: `audit_chain_head` (the key lifecycle audit chain, `AUDIT_EVENT:v1`), `data_subject_erasure_chain_head` (the erasure event chain, `ERASURE_EVENT:v1`), and `data_subject_erasure_head` (the number of subject-key deletions, read with the audit head by the key change check before every operation, Section 9.8). Each has a surrogate UUID primary key and a unique name.
  * **Created at first use:** the schema seeds no row. The library creates each row, with its own UUIDv7, the first time it appends or counts; until then a missing row means an empty chain (the 32 zero-byte start) or a count of zero, and readers treat it so. Roles that append or count therefore hold `INSERT` as well as `UPDATE` on the head they write.
  * **How the row is created:** on PostgreSQL, inside the transaction (`INSERT … ON CONFLICT (name) DO NOTHING`, then the row is locked). On MySQL and MariaDB, before the transaction, in its own autocommit statement (`INSERT … ON DUPLICATE KEY UPDATE`): inside a transaction a locking read of a missing row takes a gap lock, and two first writers would deadlock. The erasure count is incremented by an upsert of the same kind.
  * **Lock order:** every transaction that writes an erasure event locks the erasure chain head before any subject key (Section 9.8).

*(See Appendix A and the reference schema in [`schema/mysql/`](../schema/mysql/).)*

### 8.3 Application Data Table Column Pattern & Sizing Reference

Only **sensitive fields** receive cryptographic columns; non-sensitive fields remain standard plaintext types:

| Column Role | Naming Pattern | Data Type & Collation | B-Tree Indexed? | Sizing, Encoding & PQC Notes |
| :--- | :--- | :--- | :--- | :--- |
| **Ciphertext** | `<field>` | `TEXT CHARACTER SET ascii COLLATE ascii_bin` | No | Stores `encode(IV \|\| ciphertext)` with a per-purpose key (`kem_mode = 'none'`, default), or `encode(kem_ciphertext \|\| IV \|\| ciphertext)` with a public-key envelope (Section 9.2). Component lengths are fixed by the key version's configured algorithms, so readers split the value without length prefixes. `ascii_bin` preserves exact Base64/Hex bytes. |
| **Ciphertext Signature** | `<field>_ds` | `TEXT CHARACTER SET ascii COLLATE ascii_bin` | **No** | Accommodates `HMAC-SHA256/384/512`, `Ed25519` (88 chars), `ML-DSA-65` (~4,412 chars Base64 / ~6,618 chars Hex), and `ML-DSA-87` (~6,172 chars Base64) without hitting MySQL (3,072B) or Postgres (2,704B) index limits. |
| **Blind Index** | `<field>_bi` | `VARCHAR(100)` or `VARCHAR(150)` with `ascii_bin` | **Yes** | • **`HMAC-SHA256`:** 44 chars (`BASE64`) / 64 chars (`HEX`) -> `VARCHAR(100)`<br>• **`HMAC-SHA384`:** 64 chars (`BASE64`) / 96 chars (`HEX`) -> `VARCHAR(100)`<br>• **`HMAC-SHA512`:** 88 chars (`BASE64`) -> `VARCHAR(100)`; **128 chars (`HEX`) -> `VARCHAR(150)`** |
| **Key Binding** | `org_id`, `key_label`, `key_version` | `CHAR(36)` / `VARCHAR(200)` / `INT` | Yes (composite) | Resolves the exact encryption, signature, and blind-index key versions for the row. |

### 8.4 Field Classification & Blind-Index Usage

Blind indexes exist only to support **searchable encryption**: the application computes a blind index from user input and uses it in an equality query. They are created **only** on encrypted fields that must be searchable, never on plaintext fields. Each field is classified before implementation:

| Field Classification | Protection | Blind Index (`*_bi`) |
| :--- | :--- | :--- |
| Not sensitive | Plaintext | None |
| Sensitive, not searched | Encrypt + sign | None |
| Sensitive, searched by exact match | Encrypt + sign | Indexed `*_bi` column |
| Sensitive, searched, few possible values (e.g., gender, status flags) | Encrypt + sign | Prefer no standalone `*_bi`: narrow the query by other criteria and filter after decryption, or use a **compound** blind index over this field plus a field the query always includes. A standalone index is acceptable only when the leak below is a recorded, accepted risk. |

* **Value-Distribution Caveat:** A blind index reveals which rows share a value and how often each value occurs, to anyone with database read access, **regardless of key strength**. For a field with few possible values, counting is enough to map index values back to plaintext.
* **Erasable personal data:** fields holding personal data that must be erasable for an individual are additionally classified with `key_scope = 'data_subject'` and use Mode C (Sections 9.2 and 9.8).
* **Normalization:** Each searchable field declares one normalization rule (e.g., for email: Unicode NFC, trim, lowercase) in `algorithm_metadata_json`. Every language binding applies it identically before computing `*_bi`.
  | `normalization_rule` | Applied to the UTF-8 value before `*_bi` is computed |
  | :--- | :--- |
  | `exact` | No change |
  | `nfc` | Unicode Normalization Form C |
  | `nfc_trim` | NFC, then leading and trailing Unicode whitespace removed |
  | `nfc_trim_lower` | NFC, trim, then Unicode default lowercase (full case mapping, locale-independent) |

  An unknown rule is rejected; adding a rule is a specification change, because every implementation must produce identical blind indexes.

### 8.5 Key Labels & Per-Field Settings

A `key_label` names one key purpose and all its versions; values under different labels never share key material. Tenants are separated by `org_id`, so labels do not repeat the tenant.

* **Naming (guidance):** start with one label per kind of store (`db.<area>`, `files.<area>`, `logs.<area>`), and give data its own label when its readers, regulatory regime, rotation schedule or retention, or mode differ (e.g. `db.customer-contact`, `db.payment-card`). Labels are not created per column. Labels match `^[a-z0-9][a-z0-9._:-]*$`, at most 200 characters.
* **Three independent settings per field:**

  | Setting | Values | Defined by |
  | :--- | :--- | :--- |
  | Who can decrypt | Symmetric (Modes A, C) or KEM private key (Mode B) | The label's key version (`kem_algorithm`) |
  | Key scope | `purpose` (Modes A, B) or `data_subject` (Mode C) | The field policy (`key_scope`) |
  | Storage binding | Inline or sidecar (Section 10) | The application's schema; `storage_binding` records it, and the engine returns the same stored form for both |

* **Stored key binding:** every protected value carries `org_id`, `key_label` and `key_version` (plus `data_subject_id` for Mode C). Mode and algorithms are properties of the key version and are never stored with the value, so changing either is a new key version followed by rotation (Section 11), with no change to the stored layout or to application code.
* **Not yet defined:** KEM private key with `data_subject` scope (the writer cannot read, and each person's values are erasable) needs design; Mode C requires a Mode A label.
* **Algorithms:** application calls name no algorithm. Algorithms are named when a key version is provisioned and are checked against the tenant's assigned policy profiles; a key version cannot be added for a tenant without one.

## 9. Cryptographic Workflows Across Channels

### 9.1 Canonical Byte Encoding (Normative)

Every language binding must produce byte-identical signed and MAC'd inputs, or cross-language verification fails. The following rules are normative:

1. **Raw bytes inside, encoding at the edge:** Encryption, signing, MAC, and blind-index computation take and return **raw bytes**. `output_encoding`, `ds_output_encoding`, and `bi_output_encoding` (`HEX` | `BASE64`) are applied only when a value is stored or transmitted, and are decoded before verification. Changing an encoding during rotation therefore never invalidates a signature or blind index.
2. **Length-prefixed fields:** Each field is serialized as `LEN(x) = uint32_big_endian(byte_length(x)) || x`. A signed input is the concatenation of `LEN()` fields in the order defined for its domain. Plain concatenation is not permitted, because it is ambiguous (`"ab" || "cde"` and `"abc" || "de"` produce the same bytes).
3. **Field types:**
   * Strings (`key_label`, table and column names, normalized plaintext): UTF-8 bytes.
   * UUIDs (`org_id`, `record_pk`, idempotency and webhook IDs): the **lowercase 36-character** RFC 9562 string, matching the `CHAR(36)` storage format. As RFC 9562 requires, parsers accept UUIDs in upper or lower case. The library converts every UUID to lowercase **once, at the input boundary** (API request, webhook header, file header, import), before it is stored, compared, or signed. This rule is fixed rather than configurable: if one deployment signed uppercase and another lowercase, their signatures would not verify against each other. Lowercasing on input also matters for queries, because `ascii_bin` columns compare case-sensitively.
   * Non-UUID primary keys (brownfield tables, typically bound through the sidecar pattern, Section 10): integer keys as their **decimal string** (no leading zeros or sign for positive values); **composite keys** as one field per key column, in the table's declared key-column order.
   * Integers (`key_version`, `row_version`, sequence numbers): 4-byte big-endian unsigned (`uint32`). 64-bit values such as `sent_datetime_epoch` use 8-byte big-endian.
   * Absent optional fields (e.g., `org_id IS NULL`, no `kem_ciphertext`, no `row_version`): a zero-length field (`00000000`). They are never omitted.
4. **Domain tags:** The first field is always a versioned domain tag—`DB_FIELD:v1`, `DB_FIELD_SUBJECT:v2` (and `v1`, read only), `BLIND_INDEX:v1`, `BLIND_INDEX_COMPOUND:v1`, `FILE:v1`, `FILE_HEADER:v1`, `FILE_FOOTER:v1`, `FILE_CHUNK:v1`, `WIRE:v1`, `LOG_FIELD:v1`, `KEM_DEK:v1`, `SUBJECT_KEK:v1`, `AUDIT_EVENT:v1`, `ERASURE_EVENT:v1`, `AUDIT_CHECKPOINT:v1`. A new layout gets a new version (`v2`); verifiers select the layout from the tag.

Field order for each domain is defined in Sections 9.3–9.5 and 9.7. Test vectors are in **Appendix B**.

### 9.2 Encryption Key Modes: Per-Purpose Key (Default), Public-Key Envelope & Per-Data-Subject Key (Optional)

The encryption step supports three key modes. Modes A and B are selected per key in `message_encryption_keys`; Mode C is selected per field through field classification (Section 8.4). In both modes, key lifecycle is managed only for the purpose key identified by `key_label` / `key_version`; nothing is tracked per record.

**Mode A — Per-Purpose Symmetric Key (`kem_mode = 'none'`, default):**
1. **One key per purpose and version:** each purpose (e.g., database fields, logs, file storage) has its own `key_label`. The current `key_version`'s 256-bit key is held in AWS Secrets Manager or HashiCorp Vault and resolved through the metadata store.
2. **Encrypt:** encrypt each value with `AES-256-CTR` (default; or `XCHACHA20` where a deployment has enabled it, Section 7.2) using that key and a **fresh random IV per value** (16 bytes for `AES-256-CTR`; 24-byte nonce for `XCHACHA20`). Both sizes are large enough for random generation at any practical data volume under one key version. (The original 12-byte `ChaCha20` nonce is not offered, because random 12-byte nonces become risky after roughly 2^32 encryptions under one key.)
3. **Authenticate & verify:** sign or MAC per Sections 9.3–9.5 and verify before decrypting.
* **Quantum safety:** `AES-256` remains strong against quantum attacks (Grover's algorithm reduces it to about 128-bit security), so "Harvest Now, Decrypt Later" does not threaten data encrypted under a symmetric key. NIST IR 8547 (§4.1.3) states that approved symmetric primitives providing at least 128 bits of classical security meet at least Category 1; `AES-256` is Category 5. The quantum-vulnerable parts of the design are the public-key algorithms—signatures and, when enabled, key encapsulation—which is the only place pure PQC and post-quantum hybrid modes apply. **AES, HMAC, and KMAC keys have no post-quantum hybrid form.**

**Mode B — Public-Key Envelope with a Per-Record Data Key (`kem_mode = 'pure_pqc'` or `'hybrid_pqc'`, optional):**
Use this mode when **the writer must not be able to read** the data: B2B and wire channels (Section 9.5), ingestion services that hold only a public key, or files produced for another party. The purpose key is an ML-KEM key pair (`ML-KEM-768` / `ML-KEM-1024`, FIPS 203; or post-quantum hybrid `X25519MLKEM768`, SP 800-56C / SP 800-227):
1. **Encapsulate:** using the recipient's `public_key`, produce a shared secret and `kem_ciphertext` for each record, file, or message. Sizes are fixed by the registry: `kem_ciphertext` is 1,088 bytes for `ML-KEM-768`, 1,568 bytes for `ML-KEM-1024`, and 1,120 bytes for post-quantum hybrid `X25519MLKEM768` (the ML-KEM ciphertext followed by the 32-byte X25519 ephemeral public key).
2. **Derive the data key:** derive the 32-byte `DEK` from the shared secret as defined in *Data-Key Derivation* below. The `DEK` is never stored; only `kem_ciphertext` is kept with the data (Section 8.3).
3. **Encrypt:** encrypt the payload with `AES-256-CTR` using the `DEK` and a fresh random IV.
4. **Authenticate (`Encrypt-then-Sign`):** sign the canonical input (Section 9.1) for the channel, which includes `kem_ciphertext`, `IV`, ciphertext, and context, using `ds_algorithm`.
5. **Verify, Decapsulate & Derive:** verify `*_ds` first; if valid, decapsulate `kem_ciphertext` with `private_key`, derive the `DEK` the same way, and decrypt. For a post-quantum hybrid KEM, failure of either component rejects the whole operation.

**Stored Private-Key Formats:** private keys are stored in the secrets store in one fixed format per algorithm, so that every cryptographic provider (native or Rust core) can load a key written by any other and a deployment can change `crypto_backend` without re-keying:

| Algorithm | Stored private key | Public key |
| :--- | :--- | :--- |
| `ML-KEM-768` / `ML-KEM-1024` | FIPS 203 decapsulation key, 2,400 / 3,168 bytes; the embedded hash `H(ek)` is checked on load (FIPS 203 §7.3) | 1,184 / 1,568 bytes |
| `X25519` (component of a post-quantum hybrid) | 32-byte scalar (RFC 7748) | 32 bytes |
| `X25519MLKEM768` | ML-KEM-768 decapsulation key followed by the X25519 scalar | ML-KEM-768 public key followed by the X25519 public key |
| `ML-DSA-65` / `ML-DSA-87` | 32-byte seed `ξ` (FIPS 204) | 1,952 / 2,592 bytes |
| `SLH-DSA-SHA2-128s/192s/256s` | FIPS 205 encoding `SK.seed ‖ SK.prf ‖ PK.seed ‖ PK.root` (64 / 96 / 128 bytes) | 32 / 48 / 64 bytes |
| `Ed25519` / `Ed448` | RFC 8032 seed, 32 / 57 bytes | 32 / 57 bytes |
| `ECDSA-P384` (composite component) | DER `ECPrivateKey` (RFC 5915) with `secp384r1` parameters and no public key, 64 bytes, as in RFC 10073 | 97-byte uncompressed SEC1 point |
| Composites (RFC 10073) | ML-DSA seed followed by the classical private key | ML-DSA public key followed by the classical public key |

The 64-byte ML-KEM seed (`d ‖ z`) is the more compact form and is preferred by newer IETF specifications, but not every validated module can import it yet (for example, `aws-lc-rs` 1.20 cannot), so the expanded FIPS 203 key is the portable format for `metadata_schema_version` 1. A later schema version may switch to seeds once all supported providers accept them.
* *Note:* per-record data keys isolate records from one another, but they do not provide forward secrecy—anyone who obtains the purpose key's private key can decapsulate every record encrypted under it. Exposure is bounded by rotating the key pair and, where configured, destroying retired keys (Section 11).
* *Cost:* each record carries its `kem_ciphertext` (about 1.1 KB for `ML-KEM-768`) and each read performs one decapsulation, so Mode A remains the default when the same application writes and reads.
* *Independent choices:* a key version names its key encapsulation (`kem_algorithm`, Mode B) and its signature or MAC (`ds_algorithm`) separately, and any combination is allowed. Key encapsulation keeps the writer from reading. A digital signature lets anyone with the public key check who wrote a value, and only the signer can create one. With a MAC (`HMAC-*`, `KMAC256`), anyone who can check a value can also create one, and the writer holds that secret MAC key besides the public key. Mode B with a MAC therefore suits a writer the readers trust, such as their own ingestion service; a signature is needed when readers must not be able to create values in the writer's name, or when others must check them. Mode A with a signature gives that check where writers and readers share the data key.

**Data-Key Derivation (`KEM_DEK:v1`):** the shared secret is never used directly as the encryption key. The `DEK` is derived with **HKDF-SHA-256** (RFC 5869), an approved two-step key-derivation method under NIST SP 800-56C:
* **Input keying material (`Z'`):** for pure PQC, the ML-KEM shared secret. For post-quantum hybrid `X25519MLKEM768`, the ML-KEM shared secret followed by the X25519 shared secret (`Z' = Z_MLKEM || Z_X25519`), matching the composite technique in NIST IR 8547 §3.2.1, which requires the order to be fixed by the protocol.
* **Salt:** empty (HKDF then uses a string of zero bytes of hash length).
* **Info:** the canonical encoding (Section 9.1) of `KEM_DEK:v1`, `org_id`, `key_label`, `key_version`, `kem_algorithm` (registry `algorithm_name`, e.g., `ML-KEM-768`), `SHA-256(recipient public key)`, `kem_ciphertext`. Binding the ciphertext and the recipient's public key ties the derived key to this exact encapsulation, which a post-quantum hybrid combiner needs outside a TLS handshake.
* **Output:** 32 bytes (`L = 32`). A test vector is in Appendix B.4.
* Applying the same derivation to pure ML-KEM is optional under FIPS 203 but used here so every KEM produces its `DEK` identically.
* **Candidate:** X-Wing (`draft-connolly-cfrg-xwing-kem`), a post-quantum hybrid KEM combining ML-KEM-768 and X25519 with its own combiner, already available in Apple CryptoKit, is a registry candidate once finalized. If adopted, its output is still passed through `KEM_DEK:v1`.

**Signature Construction (`*_ds`):**
* **ML-DSA context string:** FIPS 204 accepts an optional context string (`ctx`). This specification fixes the **application context as empty** for every signature, pure or composite, because domain separation is already carried inside the canonical signed input (Section 9.1). A non-empty application context would produce signatures that other implementations cannot verify. The only non-empty ML-DSA context is the one RFC 10073 itself prescribes inside a composite: the combination's `Label` (next bullet).
* **Composite (post-quantum hybrid) signatures follow RFC 10073 unchanged** (*Composite ML-DSA for use in X.509 Public Key Infrastructure*, November 2026). For a canonical signed input `M`, each component signs `M' = Prefix || Label || len(ctx) || ctx || PH(M)`, where `Prefix` is the ASCII string `CompositeAlgorithmSignatures2025`, `Label` is fixed per combination (e.g., `COMPSIG-MLDSA65-Ed25519-SHA512`), `ctx` is empty, and `PH` is the combination's pre-hash (e.g., SHA-512). The ML-DSA component signs `M'` with `Label` as its own context value, per the RFC.
  * **Encoding:** the ML-DSA signature followed by the classical signature; ML-DSA's fixed signature length makes the split unambiguous.
  * **Verification:** the composite signature is valid **only if both components verify**, matching NIST IR 8547 §3.2.2.
  * **Keys:** both component keys are freshly generated for the composite and never reused in standalone or other composite keys. They are stored together as one structured secret in the secrets store, in the component order defined by the registry (the 32-byte ML-DSA seed followed by the classical private key: a 32-byte Ed25519 seed, a 64-byte DER `ECPrivateKey` for P-384, or a 57-byte Ed448 seed; exactly the RFC 10073 private-key encoding; see *Stored Private-Key Formats*). The classical signature is the pure Ed25519 or Ed448 signature, or a DER-encoded ECDSA P-384 signature with SHA-384. In memory, the library holds the composite private key as one opaque key handle containing a handle per component.
  * **Assembly:** the composite is assembled by the library from its component algorithms rather than requested from a single cryptographic provider, so the ML-DSA component can run inside a validated module while the classical component runs elsewhere (Section 6.2).
  * **Security properties:** existentially unforgeable if either component is; weakly non-separable (removing one component leaves detectable traces). The composite is **not strongly unforgeable**.
* **Signature bytes are never identifiers:** signatures are not used as keys for de-duplication, caching, or lookups; record, message, and webhook identifiers serve those purposes. This makes the lack of strong unforgeability irrelevant to the design.

**Mode C — Per-Data-Subject Key (`key_scope = 'data_subject'`, optional):**
Use this mode for fields classified as personal data when an individual's data must be erasable on request (Section 9.8).
1. **Subject key:** on the first write for a data subject, generate a random 256-bit subject key. Wrap it with **AES-256 Key Wrap** (NIST SP 800-38F; RFC 3394) under the **subject key-encryption key (KEK)** of the purpose key version—a separate random 256-bit key referenced by `message_encryption_keys.subject_kek_ref`, provisioned and rotated with the version's other keys, and never used to encrypt data (one key, one purpose: NIST SP 800-57 Part 1, Section 5.2)—and store the wrapped key in a `data_subject_keys` table (`data_subject_id`, `key_label`, `key_version`, wrapped key, `legal_hold`, status, audit fields).
2. **Encrypt & authenticate:** encrypt each value with the subject key using `AES-256-CTR` and a fresh random IV, compute the **subject key commitment**, then sign as in Section 9.3 with the input `DB_FIELD_SUBJECT:v2`: the `DB_FIELD:v1` fields with `data_subject_id`, `subject_key_id` (the `data_subject_keys` row, a UUIDv7), and the commitment after `org_id`. The stored value is `commitment || IV || ciphertext`. A value read under another subject's identifier (for example, after a row's subject reference was altered), or under a new key created after the subject was erased, then fails verification instead of decrypting to wrong plaintext.
   * **Commitment:** 32 zero bytes encrypted under the subject key with the field's cipher and a nonce that no value uses: the first IV-length bytes of SHA-256 over `PQCA-SUBJECT-KEY-COMMIT:v1`, `data_subject_id`, `subject_key_id` (Section 9.1 encoding). It works like a key check value: it reveals nothing about the key, and another key gives another value. Signature verification cannot detect a wrong subject key, because the purpose key signs the value; the commitment does, so a wrapped key copied from another subject's row is refused (`subject_key_mismatch`) before anything is decrypted. It is computed with the subject key's own cipher because a key handle is bound to one algorithm.
   * **Values written before the commitment** (`DB_FIELD_SUBJECT:v1`, stored as `IV || ciphertext`) still verify and open while `subject_values.accept_v1` is `true` (the default until 1.0). A rotation job (Section 11: `rotate_batch` over each Mode C column, then validation and cutover) rewrites the values as `v2`; re-wrapping the subject keys (step 4) does not. Before setting it to `false`, count each Mode C column's values by format (`count_subject_values`: signatures only, no subject key unwrapped); once the count of `v1` values is 0 for every Mode C column, set it to `false`, and a `v1` value fails with `subject_value_uncommitted`. A `v2` value cannot be presented as `v1`: the signed inputs differ.
3. **Read:** verify first, unwrap the subject key (cached under the key-cache lifetime, Section 8.2), check the commitment, and decrypt.
4. **Purpose-key rotation:** re-wraps the subject keys under the new version's KEK (`wrapping_key_version` records which); the bulk data does not need to be re-encrypted. The previous version's KEK is retired once no subject key references it.
* Mode C requires a Mode A purpose key (`kem_mode = 'none'`): a writer must unwrap existing subject keys, so write-only deployments (Mode B) cannot use it.
* Wrapping goes through the `IKeyWrapper` port. The default adapter fetches the KEK through `ISecretKeyStore` (any secret store: AWS Secrets Manager, HashiCorp Vault or OpenBao KV, and others) and wraps locally in the cryptographic provider. Adapters for a KMS-held KEK (HashiCorp Vault or OpenBao Transit, AWS KMS, and others) wrap and unwrap inside the KMS, so the KEK never leaves it; `wrap_algorithm_name` records the method of each wrapped key (`AES-256-KW`, `KMS-TRANSIT`, ...). KMS adapters bind each wrapped key to its purpose key version by passing `SUBJECT_KEK:v1`, `org_id`, `key_label`, `key_version` (Section 9.1 encoding) as the KMS's associated data, and use an AEAD key type (Transit: `aes256-gcm96`). The HashiCorp Vault / OpenBao Transit adapter is available; its token needs only `update` on the `encrypt` and `decrypt` paths of the version's key. The AWS KMS adapter (`KMS-AWS`) carries the same binding as the KMS encryption context (`pqca-purpose`, `pqca-org-id`, `pqca-key-label`, `pqca-key-version`; identifiers only, since CloudTrail records contexts in plain text) and needs only `kms:Encrypt` and `kms:Decrypt` on the version's key. Adapters for Google Cloud KMS and Azure Key Vault follow in deployments that use them.
* `data_subject_id` should be a surrogate identifier (e.g., a UUIDv7), not a natural identifier such as an email address, so that erasure records and audit events contain no personal data.
* Subject keys are random and stored, never derived from the purpose key: a key that can be re-derived cannot be destroyed.

**Recommended Defaults** (preloaded as the profile defaults of the policy data pack, Section 7.4):

| Purpose | Default | Alternatives (configuration only) |
| :--- | :--- | :--- |
| Encryption key mode | Per-purpose symmetric key (`kem_mode = 'none'`) | public-key envelope with per-record data key (`pure_pqc` / `hybrid_pqc`); per-data-subject key for erasable personal data (Mode C) |
| Payload encryption | `AES-256-CTR` | `XCHACHA20` — supported, disabled in every preloaded profile (not endorsed by the NIST or BSI baselines; not usable where FIPS 140-validated modules are required) |
| Key encapsulation (Mode B) | `ML-KEM-768` (Category 3) | `ML-KEM-1024` (Category 5); post-quantum hybrid `X25519MLKEM768` (Category 3) |
| Data-key derivation (Mode B) | `HKDF-SHA-256` (`KEM_DEK:v1`) | — |
| Signatures (`*_ds`) | `ML-DSA-65` (Category 3) | `ML-DSA-87`, `SLH-DSA`; composite `MLDSA65-Ed25519-SHA512`, `MLDSA87-Ed448-SHAKE256`, and opt-in `MLDSA87-ECDSA-P384-SHA512` (RFC 10073; both components must verify) |
| Blind index (`*_bi`) | `HMAC-SHA512` | `HMAC-SHA256/384`, `KMAC256` |

* **Pure PQC and post-quantum hybrid:** post-quantum hybrid applies only to public-key operations—key establishment (Mode B, B2B encryption) and digital signatures. Two modes are supported, selected per key: **pure PQC** (`pqc_mode` / `kem_mode = 'pure_pqc'`, the recommended default) and **post-quantum hybrid** (`'hybrid_pqc'`). NIST IR 8547 (§3.2) allows post-quantum hybrid but does not require it, leaves the choice to each application, and expects it to be *"temporary measures that lead to a second transition to cryptographic tools that use only PQC algorithms"*. A post-quantum hybrid key-establishment or dual-signature scheme can be FIPS 140-validated when at least one component is NIST-approved, and a dual signature is valid only when **all** component signatures verify (§3.2.2). Some national baselines go further; for example, BSI is reported to require lattice-based PQC key establishment in post-quantum hybrid form. Because the mode is chosen per key—and therefore per tenant or partner through policy profiles (Section 7)—one deployment can apply pure PQC under one publication and post-quantum hybrid under another.
* **TLS** at the edge continues to use post-quantum hybrid `X25519MLKEM768` (Section 5), because that is what browsers and CDNs negotiate today.
* Moving between any of these is a configuration change followed by the rotation and migration flow in Section 11. No code changes are required.

### 9.3 Database Field Protection (`Encrypt-then-Sign` / `Encrypt-then-MAC`)

1. **Encrypt:** Generate a fresh random IV (`iv_usage_definition_scope = 'per_message'`) and encrypt sensitive plaintext using `encryption_algorithm`.
2. **Sign (`*_ds`):** Build `SigInput` per Section 9.1 with fields in this order:
   `DB_FIELD:v1`, `org_id`, `key_label`, `key_version`, `table`, `column`, `record_pk`, `row_version`, `kem_ciphertext`, `IV`, `ciphertext`
   Sign `SigInput` using `ds_algorithm` with its dedicated `*_ds` key, then encode the ciphertext (with its IV) and signature per `output_encoding` / `ds_output_encoding` for storage.
   * **`record_pk`** binds the value to its row, so a ciphertext and signature copied to another row fail verification. Because primary keys are generated in the application (Section 8.1), `record_pk` is known before the `INSERT`.
   * **`row_version`** (optional; zero-length when unused) is a per-row counter incremented on every update. It prevents an older valid value of the same field from being restored into the row.
3. **Blind Index (`*_bi`, for searchable fields — Section 8.4):** Build `BIInput` per Section 9.1 with fields in this order:
   `BLIND_INDEX:v1`, `org_id`, `key_label`, `key_version`, `table`, `column`, `normalize(plaintext)`
   `record_pk` is deliberately excluded so that equal values produce equal indexes. Compute the deterministic MAC using `blind_index_algorithm` (`HMAC-SHA256`, `HMAC-SHA384`, `HMAC-SHA512`, `KMAC256`) with its **separate** `bi_hmac_secret_key`.
   `KMAC256` (SP 800-185) is used with a 32-byte key, a 512-bit output (`L = 512`), and an **empty customization string `S`**: as with the ML-DSA context, domain separation is carried inside the canonical input (`BLIND_INDEX:v1`, Section 9.1).
   **Compound blind index** (`blind_index_mode = 'compound'`, for low-cardinality fields queried together with another field): build the input per Section 9.1 as
   `BLIND_INDEX_COMPOUND:v1`, `org_id`, `key_label`, `key_version`, `table`, `part_count` (`uint32`), then for each column in the policy's declared order (`compound_bi_columns_json`): `column`, `normalize(value)`
   using the field's `normalization_rule` for every part, and store the result in the field's `*_bi`. A query supplies a value for every listed column.
4. **Verify-First Read Flow:** Always verify `<field>_ds` against `SigInput` **before** decrypting `<field>`. The verification key is resolved from the metadata store using the row's `key_label` / `key_version` (Section 2, Principle 3).

### 9.4 Constant-Memory Streaming File Protection (`Encrypt-then-Sign` / `Encrypt-then-MAC`)

For documents, media, and large binary objects stored on object storage (**AWS S3, Azure Blob, Google Cloud Storage, MinIO**) or SAN/NAS, files are never buffered wholly into memory during upload, download, or verification.

**Storage independence:** the format below is a **logical** layout inside a single object. Object stores may split an object across backend nodes and multipart parts, but they always return it as one ordered byte stream, so the format does not depend on physical placement. The format's chunks are its own framing; they need not align with storage parts or multipart upload boundaries (aligning them is an optional performance choice).

**Object layout (normative):**

```text
"PQCF" (4 bytes) || uint32_be(header_length) || header || E_0 || … || E_n || footer || uint64_be(footer_length)
```

Every chunk except the last is exactly `chunk_size` bytes of ciphertext; the last holds the remainder (`AES-256-CTR` ciphertext has the same length as its plaintext). Chunk boundaries therefore follow from `chunk_size` and the object size, and need no per-chunk framing.

**File format (`FILE:v1`):**
1. **Header (`FileCryptoHeader`):** the canonical encoding (Section 9.1) of `FILE_HEADER:v1`, `file_id` (UUIDv7), `org_id`, `key_label`, `key_version` (`uint32`), `encryption_algorithm` and `ds_algorithm` (registry `algorithm_name` values), `chunk_size` (`uint32`, e.g., 64 KB–1 MB), the random base IV (16 bytes for `AES-256-CTR`; 24-byte nonce for `XCHACHA20`), and `kem_ciphertext` (Mode B only, otherwise zero-length). The algorithm identifiers are a **cross-check only**—the reader compares them with the metadata store's policy and rejects the file on any mismatch.
2. **Body:** the encrypted chunks `E_0 … E_n`. Chunk `i` is encrypted at its own counter offset (`AES-256-CTR`: base IV plus the chunk's 16-byte block offset; `XCHACHA20`: the fixed nonce with the 32-bit block counter at `byte_offset / 64`, per draft-irtf-cfrg-xchacha). Because each chunk's counter range is fixed by its index, chunks can be encrypted or decrypted **in parallel** (e.g., multipart upload workers, ranged downloads) without counter overlap. A `XCHACHA20` file must not exceed 256 GiB. An empty file is a single, empty final chunk.
3. **Footer (`FileCryptoFooter`):**
   * `chunk_count` and one hash per chunk: `h_i = SHA-512(FILE_CHUNK:v1, file_id, chunk_index (uint64), is_final_chunk (1 byte), E_i)`, encoded per Section 9.1.
   * One signature or MAC (`file_ds`) over the canonical input `FILE:v1`, `file_id`, `SHA-512(header bytes)`, `chunk_count` (`uint64`), `total_plaintext_length` (`uint64`), `SHA-512(h_0 || … || h_n)`, using `ds_algorithm`. Because the signed input is short, `ML-DSA`, `Ed25519`, and `HMAC` all sign it directly—no pre-hash signature variant is needed.
   * **Footer bytes:** the canonical encoding of `FILE_FOOTER:v1`, `chunk_count` (`uint64`), `total_plaintext_length` (`uint64`), `h_0`, …, `h_n` (each a 64-byte field), and `file_ds`.
   * The object ends with the 8-byte footer length, so a reader can locate the footer with one ranged read after learning the object size. `file_ds` may also be stored in a companion DB column.
   * `SHA-512` is fixed for `FILE:v1`; changing the hash defines `FILE:v2`.

**Verification (always before releasing plaintext):**
* **Whole-file:** stream the object through a fixed buffer (`O(1)` memory), recompute every `h_i` and the header hash, verify `file_ds` at the end, and only then release the decrypted stream.
* **Progressive (playback, large downloads, ranged reads):** read the footer first, verify `file_ds` and the chunk-hash list, then verify each chunk's `h_i` before releasing any of its plaintext. A ranged read verifies only the chunks it covers. `chunk_index` blocks reordering; `is_final_chunk` and `chunk_count` block truncation.
* **Storage-native checks:** object stores' checksums (`SHA-256` / `CRC32C`) detect accidental corruption but not deliberate tampering, so `file_ds` remains the authority. Verification can also run in storage-adjacent compute (**AWS S3 Object Lambda**, **Azure Functions**, **Cloud Run**) so tampered objects are rejected before reaching clients.

**Operational notes:**
* Files are immutable: an edit produces a new object with a new `file_id`.
* **Ranged reads from object storage** pin the object version seen when the read starts (S3: `ETag` with `If-Match` on every ranged `GET`), so a replaced object fails instead of mixing bytes from two versions; responses must carry exactly the requested range.
* **Rotation** writes a re-encrypted copy under `key_version = N+1`, verifies it, then switches the application's pointer. With object versioning enabled, older object versions remain encrypted under older keys and are retained or purged according to the same policy as backups (Section 8.2).
* Storage-level encryption (SSE-KMS and equivalents) is an additional layer, like TDE for databases, and does not replace this format.
* Key references may be copied into object metadata or tags for discovery, but are never trusted; the header inside the object is authoritative.

### 9.5 B2B Gateways, WebSockets, WebTransport & Webhooks (`WireCryptoEnvelope`)

Extending the classic Payment Gateway <-> Merchant two-step `Encrypt-then-Sign` model to modern real-time and event-driven APIs atop RBAC-secured HTTPS / TLS 1.3:

| Channel | Transport Layer & Representative Stacks | Application-Layer `WireCryptoEnvelope` | Replay, Ordering & Context Binding |
| :--- | :--- | :--- | :--- |
| **B2B / Payment APIs** | HTTPS (TLS 1.3) + mTLS | Asymmetric KEM (`ML-KEM-768/1024`) + `AES-256-CTR` encrypted with recipient's public key, signed (`*_ds`) with sender's `ML-DSA-65` private key. | Binds `sender_org_id`, `receiver_org_id`, the idempotency key (`message_id`, `UUIDv7/v8`), `endpoint`, and `sent_datetime_epoch` into `SigInput`. |
| **WebSockets** (`wss://`) | TLS 1.3 + RBAC on HTTP `Upgrade` *(e.g., Socket.IO in Node.js, SignalR in .NET)* | One `WireCryptoEnvelope` per text frame. | Binds `session_id` + monotonic `frame_seq` + `sent_datetime_epoch` into `SigInput` to block frame replay or cross-session injection. |
| **WebTransport** (`https://` HTTP/3 QUIC) | QUIC / TLS 1.3 multi-stream & datagrams *(e.g., Envoy proxy, Rust `wtransport` / `quinn` gateways)* | One `WireCryptoEnvelope` per stream message, length-delimited. Datagrams are not covered in v1 (see below). | Binds `session_id` + `stream_id` + `sequence` + `sent_datetime_epoch` into `SigInput`. |
| **Webhooks** (Inbound & Outbound HTTP POST) | TLS 1.3 + mTLS (where supported) | `WireCryptoEnvelope` as the JSON request body. | Binds the webhook ID (`message_id`, `UUIDv7`), `endpoint`, and `sent_datetime_epoch` into `SigInput`; rejects timestamps outside a strict window (e.g., +/- 5 min) and de-duplicates `message_id`. |

**`WIRE:v1` signed input (normative).** Every channel uses one field list, in this order, encoded per Section 9.1. Fields a channel does not use are zero-length, never omitted.

| # | Field | Type | Used by |
| :--- | :--- | :--- | :--- |
| 1 | `WIRE:v1` | domain tag | all |
| 2 | `channel` | string: `b2b`, `ws`, `wt`, `webhook` | all |
| 3 | `sender_org_id` | UUID string | all |
| 4 | `receiver_org_id` | UUID string | all |
| 5 | `signer_key_label` | string | all — the sender's signature or MAC key |
| 6 | `signer_key_version` | `uint32` | all |
| 7 | `recipient_key_label` | string | all — the key that protects the payload: the recipient's KEM public key (Mode B) or a shared symmetric key (Mode A) |
| 8 | `recipient_key_version` | `uint32` | all |
| 9 | `message_id` | UUID string | `b2b` (idempotency key), `webhook` (webhook ID) |
| 10 | `endpoint` | string: upper-case HTTP method, one space, request target (path and query) | `b2b`, `webhook` |
| 11 | `session_id` | string | `ws`, `wt` |
| 12 | `stream_id` | `uint64` | `wt` |
| 13 | `sequence` | `uint64`, strictly increasing per session (and stream) | `ws`, `wt` |
| 14 | `sent_datetime_epoch` | `uint64`, microseconds since 1970-01-01T00:00Z | all |
| 15 | `kem_ciphertext` | bytes | Mode B only |
| 16 | `IV` | bytes | all |
| 17 | `ciphertext` | bytes | all |

Binding both sender and receiver prevents a message intended for one party from being replayed to another; binding `endpoint` prevents a message from being replayed to a different API operation. When the payload is protected with a KEM (Mode B), the data key is derived per Section 9.2 with `org_id = receiver_org_id`, `key_label = recipient_key_label`, and `key_version = recipient_key_version`.

**Envelope representation.** The `WireCryptoEnvelope` is a JSON object carrying the fields above under the same names, plus `"v": "WIRE:v1"` and `signature`:
* Byte fields (`kem_ciphertext`, `iv`, `ciphertext`, `signature`) use standard padded Base64; absent fields are `null`.
* `uint32` fields are JSON numbers; `uint64` fields are **JSON strings of decimal digits**, because many JSON parsers lose precision above 2^53.
* The JSON text itself is never signed. The receiver decodes the fields and rebuilds `SigInput`, so whitespace, key order, and JSON canonicalization do not matter.
* Unknown fields or an unknown `v` value cause rejection.
* A message protects **one payload** as a single ciphertext. Routing information a recipient needs before decryption travels as signed envelope fields, not as unsigned plaintext.

**Transport mapping:**
* **B2B APIs and webhooks:** the envelope is the HTTP request (or response) body with `Content-Type: application/json`. Envelope values are not carried in HTTP headers: an ML-DSA-65 signature alone is about 4.4 KB in Base64, and together with a KEM ciphertext it can exceed common proxy and load-balancer header limits. Responses use the same envelope with sender and receiver swapped.
* **WebSockets:** one envelope per text frame.
* **WebTransport streams:** each envelope is preceded by its length as `uint32` (big-endian), because streams carry bytes without message boundaries.
* **WebTransport datagrams** are **not covered by `WIRE:v1`**. A QUIC datagram must fit in a single packet (typically about 1,200 bytes), which is smaller than an ML-DSA-65 signature (3,309 bytes) or an ML-KEM-768 ciphertext (1,088 bytes). Sensitive payloads use streams.

**Receiver verification order:**
1. Parse the envelope; reject an unknown version or unknown fields.
2. Check that `receiver_org_id` is the receiving organization and that `channel` matches the transport.
3. Resolve the signer's key from the metadata store as a counterparty key for `sender_org_id` (Section 8.2), in state `active` or `verify_decrypt_only`; the algorithm comes from the registry, never from the message.
4. Check freshness: `sent_datetime_epoch` within the configured window; `sequence` greater than the last accepted value for the session (and stream); `message_id` not already recorded.
5. Rebuild `SigInput` and verify `signature`.
6. Decapsulate and derive the data key (Mode B) or resolve the shared key (Mode A), then decrypt.
7. Only after successful verification, record `message_id` (and the new `sequence`) in the replay store, so that forged messages cannot fill the replay store with identifiers.

Any failure returns the uniform error of Section 9.6. A test vector is in Appendix B.5.

* **Configuration-based enablement:** HTTPS with TLS 1.3 is always the baseline. Payload-level envelopes for B2B APIs, webhooks, WebSockets, and WebTransport are **enabled by configuration** per channel and per tenant or partner: whether the envelope is required, which `key_label` to use, and the replay window. The configuration source is an adapter, so it may be a metadata table or a configuration file.
* **Peers:** envelopes apply to **server-to-server** traffic (gateways, backend services, partners). With a browser at one end, TLS 1.3 is the protection (Section 5).
* **Partner keys:** outbound messages are encrypted to the partner's registered KEM public key and inbound messages are verified with the partner's registered signature public key, both resolved from the metadata store as counterparty keys (Section 8.2)—never from the message itself.
* **Replay state:** webhook IDs and idempotency keys must be remembered for the replay window to reject duplicates; this needs a store (e.g., a database table with expiry, or a cache) provided through an adapter.

### 9.6 Error Handling & Logging

* **Uniform user-facing errors:** Signature failure, MAC failure, decryption failure, unknown key version, and policy rejection all return the same generic error to the caller. This prevents callers from learning anything from which check failed.
* **Detailed internal logs:** every failed operation is recorded as a structured security event under a **correlation ID** (a UUIDv7) that is also returned with the generic error, so support teams can trace an incident. The library's event carries the operation, the outcome, the internal reason code (contracts Section 6), the correlation ID, the service, and the time; it is delivered to a pluggable event sink (for example, JSON lines to the logging platform). The application may log the `key_label`, `key_version`, channel, and record reference under the same correlation ID, using surrogate identifiers only: a record key can itself be personal data (for example, an email address used as a key), so the library does not log it.
* **Audit of protection changes:** the successful completion of operations that change protection state—erasure, legal holds, reinstatement, rewrapping, rotation batches, and rotation validation—is also recorded as an event.
* **Logging never changes the result:** a sink that fails to write does not fail the operation.
* **No secrets in logs:** Logs never contain plaintext, key material, DEKs, or full ciphertext/signature values.

### 9.7 Sensitive Data in Logs

When a log entry must retain a sensitive value (e.g., for audit or support), it follows the same pattern as database fields:
1. The application encrypts and signs the sensitive value **before** passing it to the logger, so no plaintext of that value ever reaches the logging pipeline. The rest of the entry stays plaintext.
2. The entry stores the ciphertext, its signature, and the key binding (`org_id`, `key_label`, `key_version`) alongside the plaintext fields, using a logging-purpose `key_label`.
3. The signed input is built per Section 9.1 as `LOG_FIELD:v1`, `org_id`, `key_label`, `key_version`, `log_stream`, `field_name`, `log_event_id` (UUIDv7), `row_version` (zero-length), `kem_ciphertext`, `IV`, `ciphertext`. `log_event_id` plays the role of `record_pk`, so a value cannot be moved between log entries.
4. If logs must be searchable by a sensitive value, a blind index is computed exactly as in Section 9.3 (with `log_stream` and `field_name` in place of `table` and `column`) and stored as a separate field of the entry.

### 9.8 Right to Erasure & Immutable Stores

Laws such as the EU GDPR and India's Digital Personal Data Protection Act 2023 give individuals a right to erasure. The blueprint addresses it with one storage rule and a choice of erasure granularity.

**Immutable-store rule:** stores that cannot practically delete individual records—append-only audit logs, ledgers and tamper-evident stores (e.g., immudb), application logs, outbox and event streams, object versions, and backups—hold **only ciphertext, signatures over ciphertext, and key references**. They never hold plaintext personal data or signatures over plaintext. This extends the principle, set out in an earlier article on blockchain applications and GDPR (Section 12), of keeping personal data in mutable SQL/NoSQL stores while an immutable layer holds only signatures as its trust anchor.

**Why signatures cover ciphertext:** a signature over plaintext held in an immutable store can be checked by anyone with the public key, so low-entropy personal data (dates of birth, phone numbers, national identifier formats) can be confirmed by guessing. Because `*_ds` signatures cover ciphertext (Section 9.3), they reveal nothing about the plaintext. After erasure they still prove that a record existed and was not altered, without revealing its content.

**Erasure granularity:**

| Scope | Mechanism | Effect |
| :--- | :--- | :--- |
| Key version | Move the version to `destroyed` (when `allow_key_destruction` is enabled, Section 8.2) | All data under that version—including immutable copies and backups—becomes unreadable |
| Tenant | Destroy the tenant's `org_id`-scoped key versions | All of that tenant's data becomes unreadable |
| Data subject | Delete the subject's wrapped key (Mode C, Section 9.2) | That individual's data becomes unreadable everywhere it was copied |

**Data-subject erasure flow (Mode C):**
0. **Retention constraints (application-supplied):** organizations must keep some records after a customer's business ends (for example, loan, KYC, or medical records). The library ships no industry or jurisdiction rules: the application records, per data subject and optionally per key label, a constraint with a legal-basis reference—either `retain until <date>` or `retain N days after trigger T` (e.g., `loan_settled`), where the application reports when the trigger occurred. An erasure request is recorded at once with the authorized actor and request reference; each label in scope is erased when every applicable constraint has passed and no legal hold applies, otherwise the request is deferred (to a known date, or until a trigger is reported) and a scheduled job executes it when due. Labels can therefore be erased separately (e.g., marketing data at once, KYC data after its retention period). After erasure the surrogate `data_subject_id` remains in a tombstone and in the erasure events, for follow-up and restore replay; new subject keys are refused for a tombstoned identifier and label until the application explicitly reinstates it. Mapping data the application keeps (e.g., email to identifier) is the application's to erase.
1. **Legal hold check:** if `legal_hold` is set—for example, because record-retention obligations such as KYC or anti-money-laundering rules apply—the request is recorded and deferred until every hold on the data subject is released, not refused (see *Legal holds* below).
2. **Delete the wrapped subject key** from `data_subject_keys`, and evict it from key caches (bounded by the key-cache lifetime).
3. **Clear the subject's blind-index values** in mutable stores. Blind indexes are keyed with a shared blind-index key, so they would otherwise remain matchable against guesses.
4. **Record an erasure event** (`data_subject_erasure_events`), containing only the surrogate `data_subject_id`, scope, timestamp, actor, and the authorizing request reference—no personal data—chained by hash to the events before it (see *Erasure event chain* below).
5. The remaining ciphertext, wherever it was copied, can no longer be decrypted.

**Backups:**
* `data_subject_keys` uses its **own, short backup retention**, aligned with the organization's erasure response time. Until those backups expire, an erased key exists only in backups and the data is *put beyond use*: not accessible to the application and awaiting overwrite.
* **After any restore**, the erasure events recorded since the backup was taken are replayed before the application resumes, so a restore never brings an erased key back into use (see *Restore replay* below).

**Legal holds:**
* **One record per hold** (`data_subject_legal_holds`): a library-created UUIDv7, the tenant and data subject, the reason (which must not contain personal data), and when and by whom the hold was placed and released (`released_*` columns set together or not at all). A data subject may have several holds, for example a litigation hold and a regulator's hold. Records are never deleted: the erasure operator role may insert them and update only the release columns (`released_*`, `release_ref`), not delete them. Verification of the event chain fails if a record has no `hold_placed` event naming it for the same tenant and data subject, if a closed record has no `hold_released` event with the same releasing actor and reference, or if an open record has a `hold_released` event; so a record inserted, closed, re-opened or changed outside the library shows, unless whoever did it also appended a matching well-formed event. A signed checkpoint of the erasure event chain reveals a change to the events it covers, not an event appended after it; and a checkpoint signs the chain as it finds it, so the next checkpoint would cover such an event too: verify the chain before writing each checkpoint (requirement 111).
* **Effect on keys:** the subject's keys carry a `legal_hold` flag. They stay held while any hold is open, with the reason of the latest open hold (by placement time, the identifier breaking ties). Placing a hold returns its identifier and the number of keys held.
* **Release:** by identifier, one hold; an identifier that is not an open hold of that data subject is reported as not found. Without an identifier, every open hold of the subject. Keys are released only when no hold remains open; the result reports the holds closed and the keys released (zero while another hold stays open), and a waiting erasure runs at the next scheduled job.
* **Events:** every placement and every release writes an erasure event (`hold_placed`, `hold_released`) that names the hold (`legal_hold_id`), so the event chain covers which hold each event placed or released.
* **Holds without a record:** keys flagged before the records existed (before 0.1.0-beta.14, including through the engine's former hold method) have no record. Releasing every hold of the subject releases them too, with one `hold_released` event naming no hold. Placing a new hold on such a subject first gives the old flag a record of its own—its reason from the keys' `legal_hold_reason`, its time and actor from the keys' last update—with its own `hold_placed` event, in the same transaction; a release of the new hold by its identifier then leaves the old one in place. After the upgrade that adds the records, the holds that matter are placed again through the erasure service, so that each gets a record.
* **Records govern erasure:** an erasure request, and the scheduled job, defer every label of a subject with an open hold record, even where a key's flag was cleared by other means. A subject key created while a hold is open starts out held, with the reason of the latest open hold. The engine's own deletion of subject keys (deprecated) skips held keys and keys of a subject with an open hold record; the flag is checked on the locked row, so a hold placed concurrently wins, and only labels whose keys were really deleted get a tombstone.
* **Erasure is one-way; reinstatement is a guarded reopen:** a person who comes back is a new data subject: the application gives them a new `data_subject_id`, as a returning customer gets a new account, so their earlier history stays apart from the new one. Legal holds and retention constraints are the temporary states: they delay an erasure and never undo it. `reinstate` lifts a tombstone so the same `data_subject_id` takes new subject keys under that label; it is for undoing a mistaken erasure, and the application first clears the person's values from before the erasure, as it does after every erasure. Those values never open again: before reinstatement they fail with `key_not_found`; after it, they are verified against the new subject key and fail with `signature_invalid`, since a Mode C value does not carry its subject key identifier (it is bound in the signed input). An application that sees `signature_invalid` for a reinstated subject should check for such leftover values before treating it as tampering.

**Erasure event chain (`ERASURE_EVENT:v1`):**
* Each event's `row_hash = SHA-256(prev_row_hash || canonical input)`, with 32 zero bytes before the first event. The canonical input (Section 9.1) is: `ERASURE_EVENT:v1`, `erasure_event_id`, `org_id` (zero-length if absent), `data_subject_id`, `key_label` (zero-length if absent), `legal_hold_id` (zero-length if absent; set for `hold_placed` and `hold_released`), `outcome`, `request_ref`, `actor_sm_memb_id`, `event_datetime_epoch` (`uint64`) (vector `erasure-chain-001`; Contracts Section 4.4).
* `UNIQUE (prev_row_hash)` keeps the chain linear; the library appends under a lock on `data_subject_erasure_chain_head` and records the last hash there.
* **Where the chain begins:** the library creates the head row at the first event it writes. In the same statement it records the number of events without hashes (written before the upgrade that added the chain) in `unchained_event_count`, and the newest one's `event_datetime_epoch` in `unchained_until_datetime_epoch` (0 if none).
* **Verification** follows the links from the start, recomputes every hash, and requires the last one to match the head and every chained event to be reached. Events without hashes are counted and not checked; verification fails if their number differs from the head's record, or if one is dated after `unchained_until_datetime_epoch` (an older library writing after the chain began, or hashes removed from chained events). Hashed events with no head row fail too. The head's last event identifier must be the last event the walk reaches. The result returns the number of chained events, the number without hashes, and the last hash and event identifier.
* **What verification cannot see on its own:** someone who can write to the database can rebuild the chain, or remove the newest events and set the head back to match. Keep the returned report outside the database (for example in the monitoring system) and pass it to the next verification (`verifyEventChainWith(previous)`): the saved hash must still be in the chain, as the hash of the event at the saved count; if it is not, or the count fell, events up to the saved position were removed, and verification fails. Events after that position can be removed without trace. The hash is not keyed, so the same write access can also add a well-formed event at the end; only a signed checkpoint shows that. Signed checkpoints for this chain, as for the audit chain (Section 9.1), are planned.
* **Mixed library versions:** every service that writes erasure data (the erasure service and any engine that erases) is updated before the first event of the new version is written. An older library writing afterwards adds an event without a hash, and verification then fails until the schema owner, having checked that the event is genuine, records it in the head (`unchained_event_count` and `unchained_until_datetime_epoch`). An older library also does not move the erasure counter row that the new schema no longer seeds, so engines of the new version would notice its erasures only when their key cache expires.

**Restore replay:** `replayErasureEvents(since, actor)`, with `since` the time the restored backup of the subject keys was taken, in Unix microseconds (a value below 10^14, which a time in milliseconds or seconds is, or one later than now is refused). The erasure events, the tombstones, and the hold records live in `security_keys`, which is not rolled back with the subject keys' own database (Appendix A).
1. **Check first:** the erasure event chain is verified; if it fails, nothing is replayed and the failure is reported. (The stores' own replay methods in Rust do not verify; the `Erasure` service, the C library and the language packages do.)
2. **Erasures again:** for every `executed` event dated at or after `since` (in event-time order, the identifier breaking ties), the subject's keys in that scope created at or before the event's time are deleted again, and the erasure count rises; a key created after the erasure (a new key after reinstatement) is kept.
3. **Tombstones:** every key that still has a tombstone not reinstated is deleted again; this covers erasures recorded without an event.
4. **Holds again:** keys are set held from the latest open hold record of their subject, and keys whose subject's holds were all released since `since` are released; a hold placed or released meanwhile waits, so the flags match the records.
5. **Recorded:** each data subject whose keys the replay changed gets a `replayed` event under `actor`, with the reference `replay after restore, since_datetime_epoch <since>`; the chain format names a data subject on every event, so there is one event per subject rather than one per replay.
6. The result reports the keys deleted and the hold changes. Steps 2 to 5 run in one transaction that locks the erasure chain head first, so they commit together or not at all; every step is idempotent, so the replay is safe to repeat.
7. **Clocks:** a key's creation time comes from the application server that created it, and an event's time from the erasure service. Step 2 compares the two, so keep the servers' clocks synchronized (NTP); a key created on a server whose clock runs ahead, just before an erasure, could otherwise be kept when its label was later reinstated.

**Concurrency:** every transaction that writes an erasure event—erasure requests, the scheduled erasure job, hold placement and release, retention changes, cancellation, reinstatement—and the replay lock the erasure chain head first, before the request, tombstone, retention, hold, or subject-key rows they change. One lock order means these transactions do not deadlock with one another, and each sees the effects of those before it. The replay runs after a restore, before the application resumes. Verification reads the head, the counts and the chain in one read-only snapshot, so an event appended meanwhile cannot make a sound chain look broken. The engine's deprecated erasure takes no chain lock; it relies on the row check of *Records govern erasure*, and on MySQL and MariaDB it reads the open hold records with a shared lock before it locks the key rows, the order in which placing a hold takes them. Ordering decisions use stored times (`placed_datetime_epoch`, `event_datetime_epoch`) and the chain links, never identifier order.

**Other considerations:**
* Avoid writing blind indexes of personal data into immutable stores such as logs; where unavoidable, log retention limits the exposure.
* Whether a request must be honoured, deferred, or refused is a legal decision for the organization's data-protection function; the library provides the mechanism.

### 9.9 Size Limits (Normative)

Every input that comes from outside the process—plaintext handed to the library, stored values read back, wire envelopes, policy packs, and the contexts that enter signed inputs—is checked against these limits **before** it is decoded, parsed, encrypted, or verified. Oversized input fails with the uniform error (internal reason `invalid_input` for caller-supplied input, `value_malformed` for stored values, `envelope_malformed` for envelopes); it never reaches a parser or a cryptographic operation. Implementations in every language apply the same limits; a deployment may configure lower ones, never higher.

| Input | Limit | Notes |
| :--- | :--- | :--- |
| Database or log field plaintext; blind-index query value | 4 MiB | Larger content belongs in files (Section 9.4) |
| Stored value (`[kem_ciphertext ‖] IV ‖ ciphertext`) | 4 MiB + 4 KiB | Room for the ML-KEM-1024 ciphertext (1,568 bytes) and the IV |
| Signature or MAC | 64 KiB | SLH-DSA-SHA2-256f: 49,856 bytes |
| Blind index | 64 bytes | HMAC-SHA512 and KMAC256 output |
| Encoded (stored text) forms | 2 × the raw limit | Checked before decoding; hexadecimal doubles the size |
| Table, column, log stream, and log field names | 128 bytes | |
| Record key | 16 parts, each at most 255 bytes | Sidecar `record_pk` at most 255 bytes (Section 10) |
| `key_label` | 200 bytes | Schema `varchar(200)`; also in `identifiers-v1.json` |
| Compound blind index | 16 columns | |
| Blind-index lookup | 64 values | Section 10 |
| Rotation or validation batch | 10,000 values | Section 11 |
| Wire envelope (JSON text) | 16 MiB | Checked before JSON parsing |
| Wire payload (before encryption) | 8 MiB | Its Base64 form stays within the envelope limit |
| File chunk | 64 MiB | `FILE:v1` header field; file length itself is unbounded (streaming) |
| File footer; file prefix read | 32 MiB; 64 KiB | |
| Policy data pack (JSON text) | 16 MiB | |

## 10. Storage Binding Patterns: Inline vs. Sidecar Storage Adapters (`IStorageBindingAdapter`)

Both **greenfield** and **brownfield** applications select between two storage patterns based on enterprise governance, DBA policies, and modernization timelines:

* **Pattern A — Inline Column Binding (`InlineColumnBindingAdapter`):** `<field>`, `<field>_ds`, `<field>_bi`, `key_label`, and `key_version` reside directly on the primary domain table for single-query atomic reads/writes.
* **Pattern B — Sidecar Envelope Binding (`SidecarEnvelopeBindingAdapter`):** Primary tables remain structurally unchanged (or store only compact ciphertext), while `<field>_ds`, `<field>_bi`, `key_label`, and `key_version` reside in a standardized `crypto_envelopes` table keyed by `(service, table, record_pk, column)`. Ideal for **legacy monoliths** with rigid schemas or **enterprises** standardizing on a uniform security envelope across all applications.
  * **Consistency (recommended):** when the sidecar table is in the same database as the business table, write the business row and its envelope rows **in one transaction**. When the sidecar is in a different database or service, use the **transactional outbox** pattern. Outbox events carry ciphertext, never plaintext. Schema and transaction design remain the integrator's choice.
  * **Fail closed:** a missing or mismatched envelope fails verification, so inconsistency surfaces as an error, never as incorrect data.
* **Both patterns:**
  * **Stored text form:** ciphertext, signature, and blind index are stored encoded per their key version (`output_encoding`, `ds_output_encoding`, `bi_output_encoding`); the engine encodes and decodes, so adapters need no key metadata. Lookups pass the encoded blind indexes of every usable key version.
  * **Data subject:** each write names the person the row belongs to (in any mode). On erasure, the subject's blind indexes are cleared for the erased key labels only (Section 9.8 step 3); labels still under retention stay searchable.
  * **Inline key columns:** fields that share `key_label` / `key_version` columns must share a key label; a field with another label (e.g., a Mode C field next to Mode A fields) uses its own key columns.
  * **Brownfield primary keys:** tables with auto-increment integer or composite primary keys are typically bound through the sidecar. `crypto_envelopes.record_pk` is a `VARCHAR` holding the canonical string form defined in Section 9.1; a composite key is stored as a JSON array of its parts' canonical strings, in declared key-column order.

## 11. Replica-Based Key Rotation with Controlled Cutover

Rotation is **manually triggered** by an authorized administrator through the library's provisioning methods (Section 8.2). Several components work together—metadata, re-encryption workers, CDC, validation, and cutover—so the goal is **no table locks and no feature freeze**, with at most a **short, planned cutover window**, rather than a claim of zero downtime.

1. **Provision `vN+1`:** add `key_version = N+1` to all key metadata tables for the label in one transaction (`is_active_status = 'active'`), optionally changing algorithms (e.g., a new `AES-256-CTR` key, `ED25519` -> `ML-DSA-65`, `HMAC-SHA256` -> `HMAC-SHA512`, or Mode A -> Mode B) or encodings (`HEX` <-> `BASE64`). Set `vN` to `verify_decrypt_only`.
2. **Live Dual-Version Operation:** New inserts use `vN+1`; reads verify and decrypt according to each row's stored `key_version`; blind-index queries match across all `active` and `verify_decrypt_only` versions (`WHERE <field>_bi IN (:bi_vN, :bi_vN1)`).
3. **Replica-to-Target Re-Encryption:** Rotation never rewrites the live source in place. Background workers read batches **asynchronously** from a production read replica (`WHERE key_label = ? AND key_version < N+1`), verify & decrypt with `vN`, re-encrypt, re-sign, and recompute `*_bi` with `vN+1`, and write to a **separate target database with the same schema**. Writes that arrive at the source during migration are carried to the target through change data capture (CDC) before cutover.
   * **Batches through the storage binding:** a worker pages through one field at a time (`IRotationSource`, keyset paging by record key, no offsets) and writes each re-protected value to the target binding. Every new value is opened again and compared with the old plaintext before it is written. Values that cannot be opened—an erased data subject's (Section 9.8) or an altered value—are reported per record and left unchanged. Fields with a compound blind index are re-protected by the application, because the index needs the other columns' plaintexts.
4. **Programmatic Validation Before Cutover:**
   * Row counts per table match between source and target.
   * Every target row's `*_ds` verifies under `vN+1`.
   * For every row, a hash of the decrypted plaintext from the source equals the hash from the target. The comparison runs inside the validation worker, and plaintext is never logged or persisted.
   * Blind-index queries return the same result sets on both sides.
   * Reviewers additionally perform overall and random spot checks.
   * The library computes these checks per field in batches (record-key paging) and returns a report that yields one `rotation_validation_results` row per check (`row_count`, `signature_verification`, `plaintext_hash_comparison`, `blind_index_result_set`). Values the source itself cannot open—an erased data subject's or an altered value—are listed separately for review. A blind index cleared on erasure must stay cleared in the target.
5. **Cutover & Retirement:** Once validation passes and CDC has caught up, an administrator triggers the cutover—typically within a short, planned window in which writes are paused while the final CDC changes are applied—and traffic moves to the target. `vN` is then marked `disabled`. Keys are retained in `disabled` by policy. Only if `allow_key_destruction` is enabled may a `disabled` key later move to `destroyed` (Section 8.2).

---

# Part III — Reference Material

*Bibliography, reference DDL, and conformance test vectors.*

## 12. Standards & Reference Bibliography

* **NIST IR 8547 (October 2026):** *Transition to Post-Quantum Cryptography Standards* — https://doi.org/10.6028/NIST.IR.8547
* **NIST FIPS 203, 204, 205 (August 2024):** *ML-KEM, ML-DSA, and SLH-DSA Standards* — https://csrc.nist.gov/projects/post-quantum-cryptography
* **NIST SP 800-131A & SP 800-227:** *Cryptographic Algorithm Transitions & Recommendations for Key-Encapsulation Mechanisms*
* **NIST SP 800-56C:** *Recommendation for Key-Derivation Methods in Key-Establishment Schemes*
* **RFC 5869 (May 2010):** *HMAC-based Extract-and-Expand Key Derivation Function (HKDF)*
* **RFC 10073 (November 2026):** *Composite Module-Lattice-Based Digital Signature Algorithm (ML-DSA) for use in X.509 Public Key Infrastructure* — https://datatracker.ietf.org/doc/draft-ietf-lamps-pq-composite-sigs/
* **draft-ietf-pquip-hybrid-signature-spectrums:** *Hybrid Signature Spectrums* (design properties of hybrid signatures, including non-separability)
* **draft-connolly-cfrg-xwing-kem:** *X-Wing: General-Purpose Hybrid Post-Quantum KEM*
* **NIST CMVP:** *Cryptographic Module Validation Program — validated modules search* — https://csrc.nist.gov/projects/cryptographic-module-validation-program/validated-modules/search
* **BSI TR-02102-1:** *Cryptographic Mechanisms: Recommendations and Key Lengths*
* **draft-irtf-cfrg-xchacha:** *XChaCha: eXtended-nonce ChaCha and AEAD_XChaCha20_Poly1305*
* **US Executive Order 14412 (June 22, 2026):** *Securing the Nation Against Advanced Cryptographic Attacks* — https://www.federalregister.gov/documents/2026/06/25/2026-12909/securing-the-nation-against-advanced-cryptographic-attacks
* **OMB Memorandum M-26-15 (June 24, 2026):** *Execution of the Migration to Post-Quantum Cryptography*
* **US Executive Order 14306 (June 6, 2025):** *Sustaining Select Efforts to Strengthen the Nation's Cybersecurity* (TLS 1.3 by Jan 2, 2030) — https://www.federalregister.gov/documents/2025/06/11/2025-10804/sustaining-select-efforts-to-strengthen-the-nations-cybersecurity-and-amending-executive-order-13694
* **Reserve Bank of India (RBI), Report of the Expert Committee on Quantum Secure and Adaptive Financial Ecosystem (Q-SAFE), SETU Framework (published for feedback December 9, 2026):** https://www.rbi.org.in/scripts/PublicationReportDetails.aspx?UrlPage=&ID=1330 (press release: https://www.rbi.org.in/scripts/BS_PressReleaseDisplay.aspx?prid=64154)
* **CERT-In (July 9, 2025):** *Technical Guidelines on SBOM, QBOM & CBOM, AIBOM, HBOM (Version 2.0)*
* **European Commission / NIS Cooperation Group (June 23, 2025):** *Coordinated Implementation Roadmap for the Transition to Post-Quantum Cryptography* — https://digital-strategy.ec.europa.eu/en/library/coordinated-implementation-roadmap-transition-post-quantum-cryptography & **EU Digital Operational Resilience Act (DORA)**
* **Cyber Security Agency of Singapore (CSA):** *Advisory on Quantum-Safe Migration for Organisations* — https://www.csa.gov.sg/alerts-and-advisories/advisories/advisory-on-quantum-safe-migration-for-organisations/
* **PQCA CBOMkit & CycloneDX v1.6+ CBOM Specification:** https://github.com/cbomkit/cbomkit & https://cyclonedx.org/capabilities/cbom/
* **RFC 9562 (May 2024):** *Universally Unique IDentifiers (UUIDs) — UUIDv7 and UUIDv8 Specifications*
* **NIST SP 800-38F / RFC 3394:** *Recommendation for Block Cipher Modes of Operation: Methods for Key Wrapping* / *Advanced Encryption Standard (AES) Key Wrap Algorithm*
* **PCI DSS v4.x:** *Payment Card Industry Data Security Standard*
* **India Digital Personal Data Protection Act, 2023**
* **Foundational GDPR Reference:** Raghuveer Dendukuri, *How SQL & NoSQL Databases Enable Blockchain Applications to Become GDPR Compliant* (LinkedIn, 22 October 2018) — https://www.linkedin.com/pulse/how-sql-nosql-databases-enable-blockchain-become-gdpr-dendukuri/ (republished at https://www.raghuveer.page/how-sql-nosql-databases-enable-blockchain-applications-to-become-gdpr-compliant/ and https://linuxsecurity.com/features/how-sql-nosql-databases-enable-blockchain-applications-to-become-gdpr-compliant)
* **Foundational B2B Reference:** Raghuveer Dendukuri, *How Authenticated Encryption using Asymmetric Keypairs, Secures Transaction Workflow between a Payment Gateway and a Merchant?* — https://www.raghuveer.page/how-authenticated-encryption-using-asymmetric-keypairs-secures-transaction-workflow-between-a-payment-gateway-and-a-merchant/

### 12.1 Industry Practice and Transition Sources (Section 1.1)

Retrieved December 2026. Provider plans change; the originals are authoritative.

**Standards and protocol status**
* **RFC 9851 (July 2026):** *TLS 1.2 is in Feature Freeze* — https://www.rfc-editor.org/rfc/rfc9851.html
* **RFC 10024 (August 2026):** *Post-Quantum Traditional (PQ/T) Hybrid Key Agreement Mechanisms for TLS 1.3* (`X25519MLKEM768`, `SecP256r1MLKEM768`, `SecP384r1MLKEM1024`) — https://datatracker.ietf.org/doc/draft-ietf-tls-ecdhe-mlkem/
* **RFC 9954 (July 2026):** *Hybrid Key Exchange in TLS 1.3* (Informational) — https://datatracker.ietf.org/doc/draft-ietf-tls-hybrid-design/
* **NIST SP 800-52 Rev. 2:** *Guidelines for the Selection, Configuration, and Use of TLS Implementations* — https://csrc.nist.gov/pubs/sp/800/52/r2/final

**Government guidance**
* **NSA:** *NSA Releases Future Quantum-Resistant (QR) Algorithm Requirements for National Security Systems* (announces CNSA 2.0 and links the advisory) — https://www.nsa.gov/Press-Room/News-Highlights/Article/Article/3148990/nsa-releases-future-quantum-resistant-qr-algorithm-requirements-for-national-se/
* **NSA:** *The Commercial National Security Algorithm Suite 2.0 and Quantum Computing FAQ* — https://media.defense.gov/2022/Sep/07/2003071836/-1/-1/0/CSI_CNSA_2.0_FAQ_.PDF
* **BSI TR-02102-1 (version 2026-01):** *Cryptographic Mechanisms: Recommendations and Key Lengths* — https://www.bsi.bund.de/EN/Themen/Unternehmen-und-Organisationen/Standards-und-Zertifizierung/Technische-Richtlinien/TR-nach-Thema-sortiert/tr02102/tr02102_node.html
* **ANSSI (2022):** *ANSSI views on the Post-Quantum Cryptography transition* — https://messervices.cyber.gouv.fr/documents-guides/EN_Position.pdf
* **ANSSI (2023):** *ANSSI views on the Post-Quantum Cryptography transition (2023 follow up)* — https://messervices.cyber.gouv.fr/documents-guides/follow_up_position_paper_on_post_quantum_cryptography.pdf
* **ANSSI:** *Transition post-quantique de TLS 1.3* (technical sheet, French) — https://messervices.cyber.gouv.fr/documents-guides/transition_post_quantique_tls_1_3.pdf
* **CISA (January 23, 2026):** *Product Categories for Technologies That Use Post-Quantum Cryptography Standards* — https://www.cisa.gov/resources-tools/resources/product-categories-technologies-use-post-quantum-cryptography-standards

**Provider plans and capabilities**
* **Microsoft (December 18, 2026):** *Accelerating the transition to stronger cryptography* — https://www.microsoft.com/en-us/security/blog/2026/12/18/accelerating-the-transition-to-stronger-cryptography/
* **Microsoft (June 30, 2026):** *Microsoft advances quantum-safe security as the risk timeline shifts* — https://www.microsoft.com/en-us/security/blog/2026/06/30/microsoft-advances-quantum-safe-security-as-the-risk-timeline-shifts/
* **Microsoft:** *Azure Front Door now supports post-quantum resilient hybrid TLS 1.3* — https://techcommunity.microsoft.com/blog/post-quantum-crypto-tech-blog/azure-front-door-now-supports-post-quantum-resilient-hybrid-tls-1-3/4571081
* **AWS:** *Accelerating PQC migration on AWS* — https://aws.amazon.com/blogs/security/accelerating-pqc-migration-on-aws/
* **AWS:** *Post-quantum keys in AWS KMS* (ML-DSA, ML-KEM) — https://docs.aws.amazon.com/kms/latest/developerguide/pqkeys.html
* **Cloudflare (April 2026, updated July 2026):** *Cloudflare targets 2029 for full post-quantum security* — https://blog.cloudflare.com/post-quantum-roadmap/
* **Cloudflare Radar:** *Post-Quantum Encryption Worldwide* (adoption data) — https://radar.cloudflare.com/post-quantum
* **Google Cloud KMS:** *Key purposes and algorithms* — https://docs.cloud.google.com/kms/docs/algorithms ; *Key encapsulation mechanisms* — https://docs.cloud.google.com/kms/docs/key-encapsulation-mechanisms ; release notes — https://docs.cloud.google.com/kms/docs/release-notes
* **Post-Quantum Cryptography Alliance (Linux Foundation):** https://pqca.org/

---

## Appendix A: Reference Schema & Interface Contracts

The reference database schema and the language-neutral interface contracts are maintained as companion files so that they can be executed and tested directly:

| Companion | Contents |
| :--- | :--- |
| [`schema/mysql/`](../schema/mysql/) | Reference MySQL 8.4 adapter: key metadata (encryption, signature, and blind-index tables), algorithm registry, policy model, operations, erasure, development-only secret store, application templates, roles and grants, and behavioural smoke tests. Includes the column-by-column re-validation of the v8.1 key tables. |
| [`interfaces/contracts.md`](../interfaces/contracts.md) | Runtime, provisioning, erasure, and policy services; ports for secrets stores, key metadata, cryptographic providers (provider chain), storage binding, replay protection, and the audit log; configuration; error model; key lifecycle and erasure hash chains (`AUDIT_EVENT:v1`, `ERASURE_EVENT:v1`) and signed checkpoints (`AUDIT_CHECKPOINT:v1`). |
| [`interfaces/schemas/wire-envelope-v1.schema.json`](../interfaces/schemas/wire-envelope-v1.schema.json) | JSON Schema for the `WIRE:v1` envelope (Section 9.5). |

**Databases in the reference layout:**
* `security_keys` — key metadata, algorithm registry, counterparties, policy model, operational configuration, audit log and chain heads, erasure events, tombstones, and legal hold records.
* `security_subject_keys` — Mode C per-data-subject keys, with its own short backup retention (Section 9.8).
* Each service's own database — sidecar envelopes and wire replay state, written in the same transaction as business rows (Section 10).
* `security_keys_dev` — development and test only.

The previous inline DDL (v8.1 and early v8.2) is superseded by these files.

---

## Appendix B: Canonical Encoding Test Vectors

The vectors below are also published in machine-readable form, together with identifier, wire-envelope, and policy-resolution suites, in [`conformance/`](../conformance/README.md). An independent verifier checks that the values printed in this appendix match those files.

These vectors check that a language binding builds `SigInput` / `BIInput` exactly as Section 9.1 defines. Every binding must reproduce the hex values below byte for byte. The keys and ciphertext are test values only and must never be used in production. `HMAC-SHA512` is used so that results are deterministic; ML-DSA signatures are randomized and are checked by verification rather than by comparing bytes.

### B.1 Common Inputs

| Input | Value |
| :--- | :--- |
| `org_id` | `0190f1a2-7b3c-7d4e-8f50-123456789abc` |
| `key_label` | `customer-pii` |
| `key_version` | `3` |
| `table` / `column` | `customers` / `email` |
| `record_pk` | `0190f1a2-7c00-7a11-9b22-0123456789ab` |
| `row_version` | absent (zero-length) |
| `kem_ciphertext` | absent (zero-length) |
| `IV` (16 bytes) | `000102030405060708090a0b0c0d0e0f` |
| `ciphertext` (17 bytes, opaque test bytes) | `3f9a6c21d40b8e57a1c2f30e9d4b7a65e2` |
| `*_ds` HMAC key (64 bytes) | bytes `0x20` through `0x5f` |
| `*_bi` HMAC key (64 bytes) | bytes `0x60` through `0x9f` |
| Blind-index raw input | `"  Alice@Example.COM "` → normalized (NFC, trim, lowercase) to `alice@example.com` |

### B.2 `DB_FIELD:v1` Signature Input (190 bytes)

```text
0000000b44425f4649454c443a7631
0000002430313930663161322d376233632d376434652d386635302d313233343536373839616263
0000000c637573746f6d65722d706969
0000000400000003
00000009637573746f6d657273
00000005656d61696c
0000002430313930663161322d376330302d376131312d396232322d303132333435363738396162
00000000
00000000
00000010000102030405060708090a0b0c0d0e0f
000000113f9a6c21d40b8e57a1c2f30e9d4b7a65e2
```

One field per line: domain tag, `org_id`, `key_label`, `key_version`, `table`, `column`, `record_pk`, `row_version` (absent), `kem_ciphertext` (absent), `IV`, `ciphertext`. The input is these lines joined with no separators.

`HMAC-SHA512(ds_key, SigInput)` (hex):
```text
5ad3857e548eb13aad6dda37c9f53477be3278f9475f98cb87b0691af13190722addf24f8f633b6fbc97488a2e6b01b09c3e328ef1068b6e46ac75d7bbe69b84
```

### B.3 `BLIND_INDEX:v1` Input (125 bytes)

```text
0000000e424c494e445f494e4445583a7631
0000002430313930663161322d376233632d376434652d386635302d313233343536373839616263
0000000c637573746f6d65722d706969
0000000400000003
00000009637573746f6d657273
00000005656d61696c
00000011616c696365406578616d706c652e636f6d
```

`HMAC-SHA512(bi_key, BIInput)`:
* `HEX` (128 chars): `9819c84dfd95a744bf006c6dc8d5c1db6cad998d56ff69219392493f838512640ac07629541af8064d3f76d45085f04dfaa65b451805cc5252612edd29d5e899`
* `BASE64` (88 chars): `mBnITf2Vp0S/AGxtyNXB22ytmY1W/2khk5JJP4OFEmQKwHYpVBr4Bk0/dtRQhfBN+qZbRRgFzFJSYS7dKdXomQ==`

Both encodings represent the same raw bytes (Section 9.1, rule 1).

### B.4 `KEM_DEK:v1` Data-Key Derivation (HKDF-SHA-256)

This vector checks the derivation step only, using a fixed test shared secret, so it does not depend on ML-KEM's randomized encapsulation.

| Input | Value |
| :--- | :--- |
| Shared secret `Z'` (32 bytes) | bytes `0xa0` through `0xbf` |
| `org_id` / `key_label` / `key_version` | as in B.1 (`0190f1a2-7b3c-7d4e-8f50-123456789abc` / `customer-pii` / `3`) |
| `kem_algorithm` | `ML-KEM-768` |
| Recipient public key (test) | 1,184 bytes of `0x11`; `SHA-256` = `9a88f14b912ea576701b168f49156bdce8fb91ba70d212e06bedf950543a4765` |
| `kem_ciphertext` (test) | 1,088 bytes of `0x5a` |
| Salt | empty |

* `info` (1,220 bytes, per Section 9.1) has `SHA-256` = `1528fb82c51b177a138b7c11619fef448d860b0f9e1e4607a48558c6b8b09ecb`
* `PRK` = `fff6bab75d4df43e3a58d45a6b3d6ebaa0f75da67d71520fc66467d24f537e5e`
* `DEK` (`L = 32`) = `8f69fefbf073533a69c13afcff8097613750a90d5451edfc094daf15a05b3580`

### B.5 `WIRE:v1` Signed Input (Webhook, Mode A)

Uses the B.1 `IV`, `ciphertext`, and `*_ds` HMAC key. Mode A (shared symmetric key), so `kem_ciphertext` is absent.

| Input | Value |
| :--- | :--- |
| `channel` | `webhook` |
| `sender_org_id` | `0190f1a2-7b3c-7d4e-8f50-123456789abc` |
| `receiver_org_id` | `0190f1a2-7e00-7c44-9d55-0123456789ab` |
| `signer_key_label` / version | `acme-webhook-sig` / `2` |
| `recipient_key_label` / version | `acme-webhook-enc` / `5` |
| `message_id` | `0190f1a2-7f00-7d66-ae77-0123456789ab` |
| `endpoint` | `POST /hooks/payments` |
| `session_id`, `stream_id`, `sequence` | absent |
| `sent_datetime_epoch` | `1765000000000000` (µs) |

`SigInput` (291 bytes), one field per line, joined without separators:

```text
00000007574952453a7631
00000007776562686f6f6b
0000002430313930663161322d376233632d376434652d386635302d313233343536373839616263
0000002430313930663161322d376530302d376334342d396435352d303132333435363738396162
0000001061636d652d776562686f6f6b2d736967
0000000400000002
0000001061636d652d776562686f6f6b2d656e63
0000000400000005
0000002430313930663161322d376630302d376436362d616537372d303132333435363738396162
00000014504f5354202f686f6f6b732f7061796d656e7473
00000000
00000000
00000000
000000080006454216075000
00000000
00000010000102030405060708090a0b0c0d0e0f
000000113f9a6c21d40b8e57a1c2f30e9d4b7a65e2
```

`HMAC-SHA512(ds_key, SigInput)` (hex):
```text
c1f48b61c15647f0a413e71e482f4127e8d2ea192c3e114149e8255955499cbb8679195a0e74c8963be25d864b837d519809a357b66db0d19aeb9db2f24a03db
```

Resulting envelope:
```json
{
  "v": "WIRE:v1",
  "channel": "webhook",
  "sender_org_id": "0190f1a2-7b3c-7d4e-8f50-123456789abc",
  "receiver_org_id": "0190f1a2-7e00-7c44-9d55-0123456789ab",
  "signer_key_label": "acme-webhook-sig",
  "signer_key_version": 2,
  "recipient_key_label": "acme-webhook-enc",
  "recipient_key_version": 5,
  "message_id": "0190f1a2-7f00-7d66-ae77-0123456789ab",
  "endpoint": "POST /hooks/payments",
  "session_id": null,
  "stream_id": null,
  "sequence": null,
  "sent_datetime_epoch": "1765000000000000",
  "kem_ciphertext": null,
  "iv": "AAECAwQFBgcICQoLDA0ODw==",
  "ciphertext": "P5psIdQLjlehwvMOnUt6ZeI=",
  "signature": "wfSLYcFWR/CkE+ceSC9BJ+jS6hksPhFBSeglWVVJnLuGeRlaDnTIljviXYZLg31RmAmjV7ZtsNGa652y8koD2w=="
}
```

### B.6 `FILE:v1` Object (Two Chunks, Mode A)

Uses the B.1 `org_id`, `IV`, and `*_ds` HMAC key; `key_label` = `documents`, `key_version` = `1`, `encryption_algorithm` = `AES-256-CTR`, `ds_algorithm` = `HMAC-SHA512`, `chunk_size` = `16`. `file_id` = `0190f1a2-7d00-7b22-8c33-0123456789ab`. The ciphertext chunks are opaque test bytes: `E_0` = bytes `0x30`–`0x3f` (16 bytes), `E_1` = bytes `0x40`–`0x44` (5 bytes, final chunk); `total_plaintext_length` = `21`.

Header (181 bytes), one field per line:

```text
0000000e46494c455f4845414445523a7631
0000002430313930663161322d376430302d376232322d386333332d303132333435363738396162
0000002430313930663161322d376233632d376434652d386635302d313233343536373839616263
00000009646f63756d656e7473
0000000400000001
0000000b4145532d3235362d435452
0000000b484d41432d534841353132
0000000400000010
00000010000102030405060708090a0b0c0d0e0f
00000000
```

* `SHA-512(header)` = `6370c4d44f7ee8ec0c3e87898764d00e1f359439981a41fa3f90d5aaf14d64e47f1ef2262f2a6c159d6679bad7a691db0b240b7c02b751f6ab750d27553226b3`
* `h_0` = `eb6847e5bd679084d197e0f9a0df19fbdb1f9e0ecb02ecc70b498811d7a437f2784339b847d05832e50c5e48ed6df6ee61b17dfd996471841e95a82b3a53a3ac`
* `h_1` = `6cba37274a200cdafa01252e9194815ac4a12ed9cd667a5a8ae99fbaa5f2978d2ce2e4c7b67051e3258732b78df1655efe0e8ee2327adfb901704f07c5ba6895`
* `FILE:v1` signed input (211 bytes) has `SHA-512` = `f84af31e85596c0bd9b41ae4776450c86124dbcb27a0bac7ea2923ca1c251a03e4004fa4b6a48ae1868d0827e38971202a7a6cd3a965b12f778fac26e8652c00`
* `file_ds` = `HMAC-SHA512(ds_key, FILE:v1 input)` = `e74fa1f855d4ab9486cd5872ca1f70fa200d5402009a6c32c9e44d30fef801a3986f96609a691d52d57cbc1b6e0b34f514a9acae57666d4a5044a275560fe027`
* Footer: 246 bytes; complete object: 464 bytes, `SHA-256(object)` = `95d1b4d324ef78a18c097d89d8ce639d33f6b4244cf7889efbe9d2185b0838a9`

### B.7 `LOG_FIELD:v1` Signed Input

Uses the B.1 `org_id`, `IV`, `ciphertext`, and `*_ds` HMAC key; `key_label` = `audit-log-pii`, `key_version` = `1`, `log_stream` = `payments-api`, `field_name` = `customer_email`, `log_event_id` = `0190f1a2-8000-7e88-bf99-0123456789ab`; `row_version` and `kem_ciphertext` absent.

`SigInput` (204 bytes), one field per line:

```text
0000000c4c4f475f4649454c443a7631
0000002430313930663161322d376233632d376434652d386635302d313233343536373839616263
0000000d61756469742d6c6f672d706969
0000000400000001
0000000c7061796d656e74732d617069
0000000e637573746f6d65725f656d61696c
0000002430313930663161322d383030302d376538382d626639392d303132333435363738396162
00000000
00000000
00000010000102030405060708090a0b0c0d0e0f
000000113f9a6c21d40b8e57a1c2f30e9d4b7a65e2
```

`HMAC-SHA512(ds_key, SigInput)` (hex):
```text
683524b527d32919510769bff291bb4bf310d984629f632d42df67fd0bb9221207b5aa9d02aa3cf105860d8f1659445c98dc314dfc26af2e99be1f0f9f10bc72
```
