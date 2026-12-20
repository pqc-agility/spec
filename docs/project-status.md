# Project Status and Roadmap

**Last updated:** 2026-12-20
**Purpose:** a single place to resume work: what is complete, what is next, what is planned, and the decisions already taken. Update this file in the same commit as any change that completes, adds, or re-orders an item.

## Repositories

| Repository | Role | State |
| :--- | :--- | :--- |
| [`pqc-agility/spec`](https://github.com/pqc-agility/spec) | Blueprint v8.2, interface contracts, conformance vectors, policy data packs, reference MySQL schema, engineering standards | Public, Apache-2.0; CI green at `a921c10` |
| [`pqc-agility/core-rust`](https://github.com/pqc-agility/core-rust) | Rust core: canonical formats, provider chain, aws-lc-rs and RustCrypto backends | Public, Apache-2.0; CI green at `81f6906` (including the OpenSSL job); pins `spec` as a submodule |

**Working conventions**
* Specification text is neutral (no first- or second-person narration).
* Every change keeps CI green in both repositories; `core-rust` updates its `spec` submodule pin explicitly.
* Commit messages end with the attribution line used throughout the history.
* Schema changes are verified on MySQL 8.4 in a disposable environment (`schema/mysql/tests/run_all.sh`).
* The live article (raghuveer.page, WordPress) is updated manually by the author; Blueprint v8.1 stays unchanged because the article references it.

## Completed

### Specification (`spec`)
| Date | Commit | Item |
| :--- | :--- | :--- |
| 2026-12-18 | `091ed30` | Blueprint v8.2 and README (v8.1 kept unchanged) |
| 2026-12-18 | `1b238c4` | Policy model, HKDF `KEM_DEK:v1` derivation, algorithm registry |
| 2026-12-18 | `01145a4` | RFC 10073 composite signatures, FIPS mode, compatibility documents |
| 2026-12-18 | `bb61259` | Sector applicability, right to erasure, architecture choice (native vs Rust core) |
| 2026-12-18 | `023cb76` | Three-part structure, threat model, language scoping |
| 2026-12-18 | `33816c3` | `WIRE:v1` envelope and file byte layout with test vectors |
| 2026-12-18 | `cea9446` – `0b6648e` | Interface contracts; reference MySQL schema (three key tables, current state plus history tables, no validity-period columns, application-owned UUIDs, registry name/id split, collations, no triggers, MongoDB porting notes) |
| 2026-12-18 | `c66f0c6`, `294c2d6` | Policy data packs 2026.12.0 and 2026.12.1 (authorities, publications, rules, milestones, profiles, recommendations, defaults) |
| 2026-12-18 | `365e113` – `18b0dab` | Conformance vectors and verifier; CI (vectors, schemas, MySQL suite); pack 2026.12.2; encoding fix |
| 2026-12-18 | `ab4d584` | Provider contract: opaque key handles, incremental hashing, composed hybrids; ML-DSA context rule clarified |
| 2026-12-18 | `44463ef` | Portable stored-key formats; KMAC256 parameters |
| 2026-12-19 | `465273e` | Classical algorithms only as hybrid components; registry lifecycle; pack 2026.12.3 with setting revisions |
| 2026-12-19 | `972a26f` | Engineering standards and this status document |
| 2026-12-19 | `2987157` | Prepared-statements rule (S13); storage-adapter and identifier topics recorded |
| 2026-12-19 | `a594842` | Sans-I/O execution model in the contracts; PHP row updated (change row 60) |
| 2026-12-19 | `44eba54` | NIST ACVP vectors (ML-KEM, ML-DSA, SLH-DSA) adopted (change row 61) |
| 2026-12-19 | `121ff5b` | RFC 10073 vectors adopted; ECDSA P-384 component key stored as DER `ECPrivateKey` (change row 59) |

### Rust core (`core-rust`)
| Date | Commit | Item |
| :--- | :--- | :--- |
| 2026-12-18 | `c21efc0` | Canonical encoding, identifiers, signed inputs, `KEM_DEK:v1`, `FILE:v1`, audit chain; conformance tests |
| 2026-12-18 | `a4d2902` | Provider port and chain with startup capability check; aws-lc-rs backend (FIPS-capable) |
| 2026-12-18 | `dc9afc6` | Opaque key handles, incremental hashing, FIPS 203 key check on import |
| 2026-12-18 | `0962d01` | End-to-end protect/open tests: encrypt-then-MAC/sign, verify-before-decrypt, tamper cases, spy provider |
| 2026-12-18 | `7c7987a` | RustCrypto backend (adds SLH-DSA, KMAC256, Ed448, ECDSA P-384, XChaCha20); all three RFC 10073 composites; cross-provider tests; MSRV 1.89 |
| 2026-12-19 | `46a0c47` | Follows pack 2026.12.3 (ECDSA composite opt-in) |
| 2026-12-19 | `f736ed4` | No panics in library code, enforced by Clippy deny lints |
| 2026-12-19 | `0c1e778` | `unsafe` policy documented; spec pinned at `972a26f` |
| 2026-12-20 | (this change) | Industry practice sources and planning (Blueprint Sections 1.1, 5, 12.1; change row 83): Section 1.1 checked against primary sources and cited in the new Section 12.1; provider timelines (AWS March 2027, Cloudflare mid-2027 and 2029, Microsoft end of 2027); post-quantum keys in cloud KMS; quarter-by-quarter plans for mid-2027 and end-of-2027 targets; scope by organization size; RFC 10024 groups named in Section 5 |
| 2026-12-20 | `9c8252a` | Industry practice and readiness levels (Blueprint Section 1.1, change row 82): where practice stands (TLS 1.2 legacy without post-quantum key exchange, hybrid TLS 1.3 key exchange first, certificates later, AES-256 at rest with key-hierarchy work, hybrid versus pure by jurisdiction), how the blueprint relates (same algorithms and direction; adds the data layer), and readiness levels 0–4 with completion criteria; CNSA 2.0 profile added to the backlog |
| 2026-12-20 | `3a9d0b7` | Adoption paths (Blueprint Section 1.1, change row 81): transport baseline (TLS), storage baseline (TDE, storage and backup encryption), and application-layer protection compared (protects and does not, post-quantum relevance, integrity, erasure, application changes, effort, owner); phased path from configuration-only short-gap measures to long-term protection in modernization programs; TLS 1.2 as a time-limited fallback without post-quantum key exchange (Section 5) |
| 2026-12-20 | `81f6906` | PostgreSQL 19, first phase: `schema/postgresql` generated from the MySQL schema (`gen_postgresql.py`), policy-pack imports (`pack_to_mysql.py --dialect postgresql`), ported smoke tests (66), grant checks (16), and generated pack checks (39), all in CI; Rust crate `pqc-agility-store-postgres` (bounded pool, rustls with aws-lc-rs preferring X25519MLKEM768, prepared statements only, `ON CONFLICT` for first writers and sequence advances) implementing every runtime port, the sidecar binding with rotation reads, and the development store, passing all 23 adapter conformance port scenarios; new dependencies checked (versions at least two weeks old, `cargo deny`, `cargo audit`) |
| 2026-12-20 | `c5c11c7` | MariaDB 12.3 LTS: `schema/mariadb` generated from the MySQL schema (`gen_mariadb.py`: `REGEXP` in place of `REGEXP_LIKE` in checks, `SET DEFAULT ROLE … FOR`), checked for drift in CI; `run_all.sh` / `grant_checks.sh` take `DIALECT=mariadb`; pack checks portable (explicit collations, `REGEXP`); the MySQL store crate passes all its tests—including the adapter conformance suite—on MariaDB 12.3.3 after one change (sidecar upsert binds the new values instead of a row alias); CI jobs in both repositories |
| 2026-12-20 | `d6eefbe` | Adapter conformance suite: language-neutral catalogue `conformance/adapters/adapter-scenarios-v1.json` (23 port scenarios—key metadata, field policies, replay protection, data-subject keys, storage bindings, rotation reads, including concurrent writers—and 8 store scenarios with MySQL evidence), structure checked by the verifier; Rust runner crate `pqc-agility-adapter-conformance` (fixture trait, one port implementation per database role) passing on the in-memory adapters and on MySQL 8.4 (sidecar and inline), a faulty-adapter test, and a catalogue completeness test; template protected columns nullable |
| 2026-12-20 | `1cce79f` | Structured security events (Blueprint Section 9.6, change row 78): `logging` module (`EventSink`, no-op, JSON lines, and in-memory sinks); every public engine operation records failures with the reason code under a correlation identifier returned in `CryptoError::correlation_id`, and successes of protection changes; stable `Reason::as_str` codes aligned with the contracts; no plaintext, keys, values, or record keys in events. Hardening complete |
| 2026-12-20 | `b58b65c`, `0d33cbd` | Fuzzing: six `cargo fuzz` targets (wire envelopes, `FILE:v1` opening in both modes, database/log/Mode C fields from arbitrary bytes and text, text decoders, policy packs, key import into each provider) with round-trip and must-fail assertions; `fuzz` workflow runs each target 60 seconds per change and 10 minutes weekly (AddressSanitizer, dated nightly); the first run found a harness bug only |
| 2026-12-20 | `e0c33ce` | Size limits (Blueprint Section 9.9, change row 77): Rust `limits` module checked before decoding, parsing, or cryptographic work—field and log plaintext and query values, stored values and their encoded text, signatures, blind indexes, context names, record keys, `key_label` (also in `identifiers-v1.json`), compound columns, wire envelopes and payloads, policy packs; boundary tests through the public API |
| 2026-12-20 | `8e927ed` | Monotonic UUIDv7 with a 26-bit counter (RFC 9562 Method 1, Blueprint Section 8.1): layout vectors `uuid_v7_layout` in `identifiers-v1.json` with an independent byte-wise verifier; Rust process-wide `UuidV7Generator` (state saved only on success, batched CSPRNG bytes, overflow and clock-regression rules) used by every call site through `ProviderChain::new_uuid_v7` |
| 2026-12-20 | `117faf0` | Identifier generation documented (Blueprint Section 8.1, change row 76): generation versus per-adapter storage representation with the canonical string in every signed input, the monotonic UUIDv7 algorithm, what UUIDv7/UUIDv8 reveal, range-sharded database options (database-side hashing, bucketed UUIDv8), no UUIDv4; private vulnerability reporting enabled on both repositories |
| 2026-12-20 | `80bb4db` | Security baseline: `SECURITY.md` in both repositories (private reporting through GitHub, scope, disclosure); `supply-chain` workflow on every change and weekly with `cargo deny` 0.22.3 (advisories, licenses, sources, duplicates; documented exceptions for `rustls-pemfile` unmaintained, `aws-lc-fips-sys` OpenSSL license, `webpki` 0.22.4 license file—all via the `mysql` driver or AWS-LC) and `cargo audit` 0.23.0 `--deny warnings`; CycloneDX 1.6 SBOM per crate as a CI artifact; spec tool dependencies pinned with hashes |
| 2026-12-20 | `cbbdcf3` | Validated-module findings (Section 6.2): `ProviderChain::observe` (per provider: algorithm, role, validated), runtime `record_inventory`, and policy `evaluate_modules` (services serving algorithms or post-quantum components outside a validated module; key versions using algorithms no observed validated module serves; classical components exempt); `evaluate_policy` reads the latest observation per node, service, and provider within `inventory_window_days` (default 7) and records deployment findings once; change row 75 |
| 2026-12-20 | `08e54bf` | Rotation validation (Section 11 step 4): engine `validate_batch` (target under the target version, verifies, same plaintext by SHA-256 digest in memory, blind indexes consistent with lookups, cleared indexes stay cleared; source values that cannot be opened listed separately) and `count_values`; report to `rotation_validation_results` rows (`record_checks`); rotation keeps erased subjects' cleared blind indexes cleared; MySQL test from plan through second-person approval, rotation, validation, and cutover; change row 74 |
| 2026-12-20 | `e2b27b2` | Rotation batch reads (Section 11 step 3): `RotationSource` port with async counterpart (memory, MySQL sidecar and inline adapters, keyset paging by record key); engine `rotate_batch` verifies, decrypts, re-protects under the active target version, re-opens and compares, and writes to the target binding, reporting failures per record (Mode A and Mode C; compound fields refused); change row 73; schema notes mark the `07` tables as application templates and `customers_example` as illustrative |
| 2026-12-20 | `67db1c8`, `65d64a8` | Storage binding adapters (Section 10): core `storage` port with async counterpart and memory adapter; values in stored text form encoded per key version (engine `to_stored` / `from_stored`, encoded blind-index query values across usable versions); MySQL sidecar (`crypto_envelopes`, composite brownfield keys) and inline adapters (per-table description, per-field key columns, row-insert column helper, caller's transaction); blind indexes cleared per data subject and erased key label; the scheduled erasure job returns erased labels; change row 72 |
| 2026-12-20 | `d035687` | Retention-aware erasure: application-supplied constraints (fixed date, or days after an application-reported trigger, with a basis reference; the library ships no industry rules), requests recorded at once and executed per label when every constraint has passed and no legal hold applies, deferred requests completed by a scheduled job, tombstones that keep the surrogate identifier and refuse new subject keys until reinstated, cancellation, and restore replay; new tables in `security_keys` (validated on MySQL 8.4), change row 71; core `retention` module and engine tombstones |
| 2026-12-19 | `1620a28` | Policy evaluator: `policy` module in the core (resolution per publication over time, strictest wins, earliest milestone, new-key checks, findings with Section 7.5 severities; all 12 algorithm and 6 milestone vectors pass), MySQL loader and assignment resolution, `assign_profile`, `evaluate_policy` (transition actions with history and audit, no duplicates of open actions, out-of-band changes detected against history), action workflow, and policy enforcement in `add_key_version`; the CI MySQL job imports pack 2026.12.3 and runs a policy-admin test user. Not yet: `validated_module_required` findings (need runtime provider data) |
| 2026-12-19 | `7bf6472` | Object storage: `pqc-agility-objectstore-s3` (S3-compatible `RangeReader` pinned to the object's `ETag` with `If-Match`, exact 206 ranges, small-object upload, path-style or virtual-hosted) and `pqc-agility-aws-sigv4` (signing shared with the KMS adapter); tested against SeaweedFS 4.56, which verifies signatures (MinIO's community images are no longer published), in a new CI job; Azure Blob and Google Cloud Storage readers follow the same pattern |
| 2026-12-19 | `d65938c` | AWS KMS key-wrapping adapter `pqc-agility-keywrap-awskms` (blocking, own SigV4 signing checked against AWS's published examples, encryption-context binding, FIPS endpoint option, credentials from a pluggable source); tested against the `nsmithuk/local-kms` 3.11.7 emulator in a new CI job; Google Cloud KMS and Azure Key Vault deferred to deployments that use them (no reliable local emulators; must be verified against the live services) |
| 2026-12-19 | `949f2d0` | Database-independent audit hashes: `details_json` hashed in RFC 8785 (JCS) canonical form, integers only, and canonicalized again on verification (change row 67, vector `audit-details-jcs-001`, verified with MySQL's reformatted JSON and a forged value) |
| 2026-12-19 | `c84fad6` | MySQL provisioning service: key versions in lock-step with the previous version moved to `verify_decrypt_only`, status transitions (destruction only when allowed, material deleted), counterparties and partner keys, field and wire policies, rotation jobs with a two-person approval and validation before cutover; every change in one transaction with history snapshots and a hash-chained audit event; `verify_audit_chain` detects altered or missing events; registry check rejects verify-only algorithms; production profile refuses the development store |
| 2026-12-19 | `011843e`, `f86383a` | Asynchronous engine: `AsyncEngine` holds the single engine implementation over runtime-neutral asynchronous ports; the blocking `Engine` drives it over always-ready `Inline` ports (fails closed if not ready); `Offload` bridge runs blocking adapters on the host's blocking pool; Mode C read split into verify and decrypt steps; tested under Tokio (64 concurrent tasks, offloaded ports, interoperability with the blocking engine, `Send` futures) |
| 2026-12-19 | `19aea05` | MySQL store crate `pqc-agility-store-mysql` (`mysql` 28, blocking, rustls): metadata, field and wire policies, counterparties, replay state, and subject keys over the spec schema; prepared statements only (enforced by a test); public keys checked against registered fingerprints; replay recording reports duplicates (concurrent receivers), sequence advance is one conditional row-locking `UPDATE` or an `INSERT` for a new stream (the first design, `SELECT … FOR UPDATE` then `INSERT`, deadlocked under concurrent first frames in CI), with deadlock retries; dev-only secret store and provisioner; integration tests with one database role per user (runtime, provisioning, erasure operator) in a new CI job |
| 2026-12-19 | `587c636` | Wire key caching: own signing and recipient keys (one secrets-store load per key-cache lifetime), counterparty records, wire policies, partner key versions and keys; replay store never cached; `invalidate_counterparty`, `clear_wire_cache`, and resolver invalidation; bounded, expired entries swept |
| 2026-12-19 | `5ac81f9` | Engine files: `protect_file` (streaming, two-chunk memory, UUIDv7 file IDs, 1 MiB default chunks), `open_file` whole-file and progressive over a `RangeReader` (seekable-stream and in-memory adapters), `open_file_range` reading only covered chunks; bounded prefix and footer, exact object length, key label required; contracts updated |
| 2026-12-19 | `4153504` | KMS-held KEKs: `pqc-agility-keywrap-transit` (HashiCorp Vault / OpenBao Transit, blocking), associated data `SUBJECT_KEK:v1`, HTTPS-only, no redirects, bounded timeouts and retries, token file for agent sinks; tested against OpenBao 2.7.3 and Vault 2.2.2 (CI job); `wrapped_key` widened (change row 66, validated on MySQL 8.4); blocking/asynchronous forms described in the contracts |
| 2026-12-19 | `29c893c` | Mode C (per-data-subject keys): dedicated per-version KEK (`subject_kek_ref`, change row 65, validated on MySQL 8.4), `IKeyWrapper` port with the local AES-256-KW adapter, values signed as `DB_FIELD_SUBJECT:v1` (binds `data_subject_id` and `subject_key_id`), erasure with legal holds, re-wrap after rotation, subject-key cache |
| 2026-12-19 | `879b47d` | Compound blind indexes: `BLIND_INDEX_COMPOUND:v1` defined (change row 64, vector `blind-index-compound-001`), engine write and query paths over the policy's ordered columns |
| 2026-12-19 | `575dc5b` | Engine wire envelopes: channel policies (direction, labels, replay window), counterparties resolved by `partner_org_id` (new column, change row 63, validated on MySQL 8.4), partner public keys, replay store with atomic sequence advance, endpoint binding on receipt; internal traffic with shared keys |
| 2026-12-19 | `6520699` | Runtime engine and key resolver: field policies, current and stored key versions, `nfc_trim_lower`-style normalization (rules defined in Blueprint Section 8.4, change row 62), key cache with TTL and invalidation, private-key fingerprint checks, write-only (Mode B) deployments; in-memory reference adapter with development provisioning |
| 2026-12-19 | `81c65e0` | Sans-I/O core, files: constant-memory sealing, progressive and ranged opening (file signature verified before any decapsulation; each chunk's hash before its plaintext), whole-file stream verification; fixed composite signing and hybrid decapsulation to use the providers that hold each private-key component |
| 2026-12-19 | `08c78f5` | Sans-I/O core, wire envelopes: strict `WIRE:v1` parsing (all 10 conformance cases), seal/open on `b2b`, `webhook`, `ws`, `wt` (with stream framing) in the Section 9.5 receiver order; replay state passed in and recorded by the caller only after success; Appendix B.5 envelope verifies |
| 2026-12-19 | `a4f7c55` | Sans-I/O core, first part (`crypto_core`): database fields, blind indexes, and log fields in Modes A, B, and C; lock-step and key-status rules; uniform `CryptoError`; tested over aws-lc-rs + RustCrypto with every tamper case and a spy proving no decryption after failed verification |
| 2026-12-19 | `4b895d1` | OpenSSL 3.5+ backend (`pqc-agility-provider-openssl`): FIPS provider capable; passes known-answer, conformance, ACVP, RFC 10073, and RustCrypto interop tests in the default configuration and with the OpenSSL FIPS Provider 3.5.9 enforced; FFI module checked under Valgrind; CI builds OpenSSL 3.5.9 with `enable-fips` |
| 2026-12-19 | `9057ecf` | NIST ACVP vectors pass: provider-level on both backends (key import, decapsulation, key checks, verification) and library-level in RustCrypto (key generation from seeds, deterministic encapsulation, deterministic and given-randomness signing) |
| 2026-12-19 | `bfb7490` | RFC 10073 published vectors pass on both backends; RustCrypto stores the P-384 key as DER `ECPrivateKey` |

## Next (in order)

Reviewed on 2026-12-20. Done items moved to "Completed" above (runtime engine, sans-I/O core with asynchronous ports, Transit and AWS KMS key wrapping, MySQL store crate, storage binding, policy evaluator, retention-aware erasure, rotation batches and validation, validated-module findings).

1. **PostgreSQL adapter, second phase:** the provisioning service (lock-step key versions with history snapshots and the audit chain, rotation jobs with second-person approval), the policy snapshot loader and evaluation, the retention-aware erasure service, and the inline storage binding—ported from the MySQL crate, with the store-level scenarios run against PostgreSQL. Then the MySQL adapter's TLS: the `mysql` crate uses rustls with the `ring` provider, which has no post-quantum key exchange; move it to `aws-lc-rs` (X25519MLKEM768) if the driver allows.
2. **C ABI crate and the first language binding** (`unsafe` permitted only there and in `provider-openssl/src/ffi.rs`); the first language is chosen when the work starts. Includes the two storage roles in the contracts (below) and the binding's packaging.

**Standing item — track upstream safe APIs** in the `openssl` crate for the functions in `pqc-agility-provider-openssl/src/ffi.rs`. Status on 2026-12-19: ML-KEM bindings and high-level API (rust-openssl #2405, #2636, #2648, #2649) open since 2025–2026; `EVP_MAC` wrappers (#2512) open since October 2025; nothing yet for message signing with a context string or SLH-DSA. Policy: `ffi.rs` stays the implementation until a *released* `openssl` version provides an equivalent API; switch one function at a time, only after the full suite (KATs, ACVP, RFC 10073, FIPS mode, Valgrind) passes against that release. Supporting those PRs (review, tests, or a new PR) is optional and posted only with the maintainer's approval of this project.

## Planned (backlog)

### When a deployment needs them
* **Key wrapping:** Google Cloud KMS and Azure Key Vault adapters (`IKeyWrapper`), each a separate crate tested against a live or emulated service with fault injection, like the Transit and AWS KMS crates.
* **Object storage readers:** Azure Blob Storage and Google Cloud Storage (`RangeReader`), pinned to the object version as the S3 reader is.
* **Further databases,** each passing the conformance suite: Oracle where feasible (testable with the Oracle Database 23ai Free container; the Rust driver needs Oracle Instant Client), SQL Server, and MongoDB (replica-set transactions, conditional updates in place of `SELECT … FOR UPDATE`, standard UUID representation).
* **Native implementations** where the runtime offers the needed algorithms (for example, Java, Go); PHP can use `sodium_compat` ML-KEM-768 natively but needs the Rust core for ML-DSA-65/87 and SLH-DSA.
* **`XCHACHA20` files:** the provider port needs a block-counter parameter (draft-irtf-cfrg-xchacha counter at `byte_offset / 64`); until then `FILE:v1` supports `AES-256-CTR` only. `XCHACHA20` stays disabled in every preloaded profile.

### Release process (with the first release)
* Signed releases and signed policy data packs.
* Policy packs may move to a dedicated repository.

### Scheduled by external dates
* **Seed-based ML-KEM storage** (64-byte `d ‖ z`) once every supported provider can import seeds (`aws-lc-rs` 1.20 cannot; OpenSSL 3.5 can); a new `metadata_schema_version`.
* **Remove deprecated algorithms** per the registry lifecycle when the followed publications' milestones pass (NIST IR 8547: deprecated after 2030, disallowed after 2035).

### Specification and data
* **Two storage roles, written into the contracts:**
  1. *Metadata, policy, and audit store* (`security_keys`, `security_subject_keys`): accessed through the repository ports by the library itself—native implementations or the Rust core—with the library's own least-privilege credentials.
  2. *Protected business data* (inline columns or sidecar): written by the host application in its own transaction, because inline storage must commit atomically with the business row. The Rust storage binding adapters already join the caller's transaction; through FFI, the Rust core returns protected values in stored text form and the host persists them with its own connection, driver, or ORM.
* **Capability validation at startup:** each implementation publishes a capability manifest and validates its dependencies (library and module versions, FIPS module and CMVP certificate) before enabling an algorithm. Recording what each provider serves (`record_inventory`) is done; version and certificate checks remain.
* **CNSA 2.0 profile** in the policy packs: NSA CNSA 2.0 as a publication (pure ML-KEM-1024 and ML-DSA-87; hybrids tolerated during the transition; dates through 2033), and a preloaded profile for US national security systems—verified against the primary NSA documents before release (Blueprint Section 1.1).
* **Policy pack verification to-do** (from the [2026.12.0 README](../policy-packs/core/2026.12.0/README.md)): BSI TR-02102-1 hybrid wording and rules; UK NCSC dates and milestones; CSA 2028 milestone and advisory date; FIPS 203/204/205 approvals against the standards; OMB M-26-15 and EO 14412 deadlines; RBI Q-SAFE title, date, December 2027 milestone, recommendation numbers; CERT-In BOM Guidelines v2.0 legal force; MAS consultation title and date.
* **Storage sizing and performance guide,** including data volumes per library table (small: key metadata, policy, history, audit; large: `crypto_envelopes` sidecar, `data_subject_keys`, replay guard, provider inventory), where distribution in sharded databases follows the host identifier each large table is looked up by (`record_pk`, `data_subject_id`, `message_id`), and the bucketed UUIDv8 layout as an option alongside database-side hashing.
* **Caching guidance** for future storage and cache adapters: shared caches hold protected values or key references only, never plaintext; decrypted data stays in process memory under a bounded lifetime.
* **Architecture diagram refresh** (three key tables, provider chain, policy layer, storage binding, erasure and rotation flows).

### Outside the repositories
* Live article updates (manual, WordPress).
* Domain `pqcagility.dev` (referenced in schema `$id` values).

## Decisions Log

| Decision | Rationale | Where recorded |
| :--- | :--- | :--- |
| Blocking ports and adapters first; asynchronous form later over the same sans-I/O core; no async runtime inside other languages' processes | One behaviour and byte format for every host; the host's runtime does I/O; form chosen in code, adapters by configuration | Contracts, Execution Model |
| Two-step encrypt-then-sign/MAC; verify before decrypt | Independent key lifecycles, auditability, no single-step AEAD | Blueprint Sections 2, 9 |
| Per-purpose keys by default; Mode B KEM envelope and Mode C per-data-subject keys optional | Simplicity by default; writer-cannot-read and erasure when needed | Blueprint Section 9.2, 9.8 |
| `AES-256-CTR` default; `XCHACHA20` supported but disabled in every profile | FIPS-approved default; no authority endorses XChaCha20 | Blueprint Section 7.2, 9.2 |
| Three key tables (encryption, signature, blind index) in lock-step versions | Three-way key isolation | Blueprint Section 8.2; schema 01 |
| Current-state tables plus append-only history tables written by the application; no triggers | Application owns logic and identifiers | Schema 08; Blueprint Section 8 |
| Application-generated UUIDs in `CHAR(36)`, pluggable UUIDv7/UUIDv8 | Application controls identifiers | Blueprint Section 8.1; contracts |
| PostgreSQL schema generated from the MySQL reference; native types where PostgreSQL has them (2026-12-20) | One schema source avoids drift; native `uuid` (Blueprint Section 8.1), `UNIQUE NULLS NOT DISTINCT`, and an ICU collation give PostgreSQL the same or stricter guarantees; smoke tests ported once, pack checks generated | `schema/postgresql/README.md` |
| MariaDB through the MySQL store crate and a generated schema, not a separate adapter (2026-12-20) | Same wire protocol and driver; the differences found by testing are two syntax forms in the schema (generated) and one upsert form (now portable); one code path and one schema source avoid drift; both databases run the full suites in CI | `schema/mariadb/README.md` |
| UUIDv7 counter fixed at 26 bits, not configurable (2026-12-20) | One process cannot exhaust it (≥ 33.5 million per millisecond against a generation cost of tens of nanoseconds); pipelines such as Kafka scale by adding producers, each with its own counter; 42 bits would cut random bits from 48 to 32 and double the layouts every binding must implement; a setting can be added later on measured need without data migration | Blueprint Section 8.1 |
| Manual, replica-based key rotation with a short planned cutover | Controlled change | Blueprint Section 11 |
| Composite signatures per RFC 10073, assembled in the core | Components may come from different providers; PQ part inside a validated module | Blueprint Section 6.2, 9.2; contracts 4.2 |
| Classical algorithms only as hybrid components; Ed25519 and RSA-4096 standalone verify-only; ECDSA composite opt-in | New keys are post-quantum; EdDSA preferred | Blueprint Section 7.2; pack 2026.12.3 |
| Registry lifecycle `candidate` → `supported` → `deprecated` → `withdrawn` | Disable, then remove in a later major release | Blueprint Section 7.2; schema 01 |
| Packs revise preloaded defaults only where never changed by the organization | Never override an organization's own settings | Blueprint Section 7.6; `setting_revisions` |
| Opaque key handles bound to one provider and one algorithm | Keys stay inside providers; enforces key isolation | Contracts 4.1, 4.2 |
| ECDSA P-384 composite component stored as DER `ECPrivateKey` (RFC 10073) | Byte-for-byte compatibility with the RFC and other implementations | Blueprint Section 9.2 |
| Stored ML-KEM keys in FIPS 203 expanded form | Portable across all current providers | Blueprint Section 9.2 |
| KMAC256 with 512-bit output and empty customization string | Domain separation lives in the canonical input | Blueprint Section 9.3 |
| Rust MSRV 1.89 | Current patch releases of RustCrypto crates | `core-rust` README |
| No panics in Rust library code | Production robustness; panics must not cross into host applications | Engineering standards 3.1 |
| OpenSSL backend outside the default workspace members; built and tested in its own CI job against OpenSSL 3.5.9 with the FIPS provider | Most systems lack OpenSSL 3.5 development files; the default build stays portable | `core-rust` README |
| `unsafe` only in the OpenSSL provider and C ABI crates, confined and reviewed | Needed for FFI; everything else forbids it | Engineering standards 3.2 |
| Prepared statements (bound parameters) mandatory; typed filters in document stores; ORMs only with the same guarantees | Injection resistance across SQL and NoSQL adapters | Engineering standards S13 |
| Sans-I/O core: synchronous, no I/O, the FFI surface; resolution and persistence behind ports with sync and async adapters; no library-owned async runtime | One design for sync and async Rust hosts and every FFI language | Contracts (Execution Model); Blueprint Section 6.4 |
| UUIDv7 by default and UUIDv8 for custom layouts; no UUIDv4 | Uniform, time-ordered surrogate keys; distribution in sharded databases comes from hashing by the database or a bucketed UUIDv8 prefix | Blueprint Section 8.1 (update pending) |
| Native implementations and the Rust core are parallel; each algorithm is enabled only where its implementation and dependencies are validated | Maximum reach without weakening any deployment | Blueprint Section 6.4; capability check |

## Open Questions
* None blocking.
