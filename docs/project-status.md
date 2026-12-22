# Project Status and Roadmap

**Last updated:** 2026-12-22
**Purpose:** a single place to resume work: what is complete, what is next, what is planned, and the decisions already taken. Update this file in the same commit as any change that completes, adds, or re-orders an item.

## Repositories

| Repository | Role | State |
| :--- | :--- | :--- |
| [`pqc-agility/spec`](https://github.com/pqc-agility/spec) | Blueprint v8.2, interface contracts, conformance vectors, policy data packs, reference MySQL, PostgreSQL, and MariaDB schemas, engineering standards | Public, Apache-2.0; CI green at `70d45a1` |
| [`pqc-agility/pqc-agility-rust`](https://github.com/pqc-agility/pqc-agility-rust) | Rust core: canonical formats, provider chain, aws-lc-rs and RustCrypto backends, store adapters, C ABI | Public, Apache-2.0; `0.1.0-beta.4` on crates.io (14 crates); CI green at `47f7d1e` (the examples run in CI; doc examples compile in `cargo test`); the `pqc-agility` crate and later changes are not yet released; pins `spec` as a submodule |
| [`pqc-agility/pqc-agility-python`](https://github.com/pqc-agility/pqc-agility-python) | PQC Agility for Python: `Engine`, `Provisioning`, and `Core` over the C ABI (cffi); pins `pqc-agility-rust` as a submodule | Public, Apache-2.0; CI green at `11f5149` (example programs run in CI); not yet on PyPI |
| [`pqc-agility/pqc-agility-php`](https://github.com/pqc-agility/pqc-agility-php) | PQC Agility for PHP over the C ABI (PHP FFI), PHP 8.3 to 8.6; the signed native library is installed by `vendor/bin/pqca-install` | Public, Apache-2.0; `0.1.0-beta.4` on Packagist; CI green at `aa6684d` (example programs run in CI) |
| [`pqc-agility/website`](https://github.com/pqc-agility/website) | [pqcagility.dev](https://pqcagility.dev): guides, configuration, performance, inventory, and cloud pages; schemas served at their `$id` URLs; pins `spec`, `pqc-agility-rust`, `pqc-agility-python`, and `pqc-agility-php` (example programs) as submodules | Public; deployed from `3c7506a` |
| [`pqc-agility/cbom-tool-tests`](https://github.com/pqc-agility/cbom-tool-tests) | Samples and a workflow that test free CBOM tools; results on the website's inventory page | Public; `34285fd` |

## Resume Here

**Current step:** after the first betas. Rust and PHP are at `0.1.0-beta.4` (four releases on 2026-12-21); Python waits for a PyPI account. Roadmap steps 1-5 are complete for Rust and PHP. The next release is cut only on the author's go; the to-do list is "Next (in order)" below.

| # | Release preparation item | Owner | State |
| :--- | :--- | :--- | :--- |
| 5.1 | Crate packaging: versions on internal dependencies, README, keywords, categories, documentation link per crate; choose the published crates | Claude Code | Done (pqc-agility-rust `ec800ac`): 14 crates publishable with exact internal versions, READMEs, keywords, categories, docs.rs links; `pqc-agility-ffi` and `pqc-agility-provider-openssl` stay unpublished |
| 5.2 | Dry-run publish of every crate in dependency order; docs.rs build check | Claude Code | Done; CI job `release-readiness` keeps both checked on every push |
| 5.3 | Python wheels bundling the native library (Linux, macOS, Windows), each installed and tested on its platform | Claude Code | Done (pqc-agility-python `93718e0`, workflow `wheels`) |
| 5.4 | Long fuzzing run (several hours per target) before the beta | Claude Code | Done: 300 minutes per target, run 50723553375 passed with no findings |
| 5.5 | Release workflows with trusted publishing (no stored tokens), provenance, SBOMs; signed policy data packs | Claude Code | Done for Rust (`0.1.0-beta.1` to `beta.4`; the first with a short-lived token, the rest by trusted publishing on all 14 crates; the token revoked and the environment secret removed), PHP (signed native libraries for five platforms plus Alpine Linux), and policy packs (`a3cf7ee`). Python's workflow is written, not yet run |
| 5.6 | Accounts: crates.io, PyPI, Packagist | Author | crates.io and Packagist done; PyPI account creation blocked by a sign-up problem reported to PyPI |
| 5.7 | Independent review of the C ABI `unsafe` code and the cryptographic constructions | External | Recommended before 1.0, not required for the beta |

**Local workspace:** checkouts under `D:\personal-github\pqc-agility\`: `spec`, `pqc-agility-rust`, `pqc-agility-python`, `pqc-agility-php`, `website`, and `cbom-tool-tests`. Local services run on Rancher Desktop (containerd, `nerdctl`), started only when needed: `deploy/local-kubernetes/pqca-dev.sh up` for PostgreSQL 19 and OpenBao over TLS, `run <command>` for tests; `benchmarks/run.sh` in pqc-agility-rust starts and removes its own database containers.

**CI at the resume point:** pqc-agility-rust `47f7d1e` (ci, supply-chain, fuzz green); pqc-agility-python `11f5149` (ci, wheels green; the macOS arm64 wheel job needed one rerun because no runner was free); pqc-agility-php `aa6684d` (ci, install green); spec `70d45a1` (conformance green); website `3c7506a` (deploy green).

**Working conventions**
* Specification text is neutral (no first- or second-person narration).
* Every change keeps CI green in both repositories; `pqc-agility-rust` updates its `spec` submodule pin explicitly.
* Commit messages end with the attribution line used throughout the history.
* Schema changes are verified on MySQL 8.4 in a disposable environment (`schema/mysql/tests/run_all.sh`).
* Heavy runs (benchmarks, stress tests, long runs) run on the author's computer, not on GitHub; GitHub CI is kept lean. A commit with no library code is pushed with `[skip ci]`, after the checks GitHub would run (formatting, Clippy, `ci/check-unsafe.sh`) pass locally.
* Terms follow Blueprint Section 7.1: each algorithm is named by its job, and "post-quantum hybrid" is used in text; configuration values keep their `hybrid` names.
* The live article (raghuveer.page, WordPress) is updated manually by the author; Blueprint v8.1 stays unchanged because the article references it.

## Completed

### Specification (`spec`)
| Date | Commit | Item |
| :--- | :--- | :--- |
| 2026-12-22 | `70d45a1` | Section 9.2: key encapsulation and the signature or MAC are independent choices; what each provides (change row 91) |
| 2026-12-22 | `94fff42` | Terminology: cryptographic terms in Section 7.1; "post-quantum hybrid" in text; Mode B named the public-key envelope (change row 90) |
| 2026-12-21 | `59d8f4f`, `e4bc1e6` | Section 4.3: CBOM discovery tools re-checked, runtime CBOM scope; contracts for the live CBOM export |
| 2026-12-21 | `0cfa130` | Local development environment: PostgreSQL 19 and OpenBao over TLS on Kubernetes (`deploy/local-kubernetes/pqca-dev.sh`) |
| 2026-12-21 | `a3cf7ee` | Signed policy data packs (Sigstore build provenance) |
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

### Releases
| Date | Version | Contents |
| :--- | :--- | :--- |
| 2026-12-21 | Rust `0.1.0-beta.1` | First publish of 14 crates to crates.io; C libraries for five platforms on the GitHub release |
| 2026-12-21 | Rust and PHP `0.1.0-beta.2` | Classical-only algorithms refused when protecting new values (`106e61d`); live CBOM export (`7951515`); first PHP release on Packagist |
| 2026-12-21 | Rust and PHP `0.1.0-beta.3` | C libraries for Alpine Linux (musl); PostgreSQL pool checks idle connections before reuse |
| 2026-12-21 | Rust and PHP `0.1.0-beta.4` | PostgreSQL: a time limit for every statement, faster detection of a lost server, one round trip per statement, bounded pool waits; MySQL and MariaDB: a pool with bounded waits |

### Rust core (`pqc-agility-rust`)
| Date | Commit | Item |
| :--- | :--- | :--- |
| 2026-12-22 | `47f7d1e` | Doc examples on `Engine`, `AsyncEngine`, `Provisioning`, and the aws-lc provider; they compile in `cargo test`, the provider example runs |
| 2026-12-22 | `6f5787d` | CI runs the nine example programs in the `postgres` job (PostgreSQL 19 over TLS, one database user per part) |
| 2026-12-22 | `5eda0c6` | `Provisioning` rotation steps (plan, second-person approval, start, cancel, checks, complete validation, cutover); `Engine::public_keys` reads public keys from the key metadata only, and the C ABI `public_keys` uses it (same JSON); rotation example |
| 2026-12-22 | `903227a` | Examples: erasure with retention, files, messages, live CBOM, `core` without a database |
| 2026-12-22 | `96cbed7` | New crate `pqc-agility` (`Engine::from_config`, `Provisioning::from_config`, the configuration code moved from the C ABI, which now uses it); a Mode B private key is loaded only to open, so a writer refused the private key still protects; first examples (`fields`, `manual_setup`, `envelope`) |
| 2026-12-22 | `98ae149` | Benchmarks: the two parts of the public-key envelope measured separately (`benchmarks/results-mixed.csv`) |
| 2026-12-22 | `40651f6`, `0f6edae` | Documentation uses "post-quantum hybrid" and "public-key envelope"; no documentation link to a private item |
| 2026-12-22 | `c52f0b5`, `d1e9976` | Benchmarks: an 8-hour run (no leak found; PostgreSQL's memory growth comes from glibc malloc arenas) and category 5 results (ML-KEM-1024, ML-DSA-87) |
| 2026-12-21 | `790561a`, `cf36985` | Benchmark scripts (`benchmarks/run.sh`: PostgreSQL 19.0, MySQL 8.4, MariaDB 12.3.3 in containers) and the results of `0.1.0-beta.4` |
| 2026-12-21 | `d9a6870` | MySQL: no query for `max_allowed_packet` when connecting (for ProxySQL; not yet released) |
| 2026-12-21 | `33f7894` – `af563fb` | Database pools: idle check before reuse; PostgreSQL statement time limit and lost-server detection, one round trip per statement, bounded waits and a stress test; MySQL and MariaDB pool with bounded waits |
| 2026-12-21 | `e537ed0` | C libraries for Alpine Linux (musl), x86-64 and ARM64 |
| 2026-12-21 | `7951515`, `1a23162` | Live CBOM: key metadata and provider inventory exported as CycloneDX 1.6 |
| 2026-12-21 | `106e61d` | Classical-only algorithms refused when protecting new values |
| 2026-12-21 | `ec800ac` – `bd46a42` | Release preparation: crate packaging, release workflow with trusted publishing, SBOMs, and provenance; long fuzzing runs on demand; a `LICENSE` file in every crate |
| 2026-12-18 | `c21efc0` | Canonical encoding, identifiers, signed inputs, `KEM_DEK:v1`, `FILE:v1`, audit chain; conformance tests |
| 2026-12-18 | `a4d2902` | Provider port and chain with startup capability check; aws-lc-rs backend (FIPS-capable) |
| 2026-12-18 | `dc9afc6` | Opaque key handles, incremental hashing, FIPS 203 key check on import |
| 2026-12-18 | `0962d01` | End-to-end protect/open tests: encrypt-then-MAC/sign, verify-before-decrypt, tamper cases, spy provider |
| 2026-12-18 | `7c7987a` | RustCrypto backend (adds SLH-DSA, KMAC256, Ed448, ECDSA P-384, XChaCha20); all three RFC 10073 composites; cross-provider tests; MSRV 1.89 |
| 2026-12-19 | `46a0c47` | Follows pack 2026.12.3 (ECDSA composite opt-in) |
| 2026-12-19 | `f736ed4` | No panics in library code, enforced by Clippy deny lints |
| 2026-12-19 | `0c1e778` | `unsafe` policy documented; spec pinned at `972a26f` |
| 2026-12-20 | `5894754` | Industry practice sources and planning (Blueprint Sections 1.1, 5, 12.1; change row 83): Section 1.1 checked against primary sources and cited in the new Section 12.1; provider timelines (AWS March 2027, Cloudflare mid-2027 and 2029, Microsoft end of 2027); post-quantum keys in cloud KMS; quarter-by-quarter plans for mid-2027 and end-of-2027 targets; scope by organization size; RFC 10024 groups named in Section 5 |
| 2026-12-21 | `026a297` (pqc-agility-rust); `37b314e`, `31f58e0` (pqc-agility-python); `68ac677` | `core-rust` renamed to `pqc-agility-rust`; `pqc-agility-python` created with the Python package and its history, its own CI against the pinned core; a test made independent of profiles left by other suites. Roadmap step 4 complete |
| 2026-12-21 | `ab5cd05`, `e47c029` (pqc-agility-rust) | Sans-I/O files (owned `FileSealer` / `FileOpener` / `FileStreamVerifier`; C ABI file operations, 8 MiB chunks; Python streaming). Engine form: Mode C subject fields, wire envelopes, `public_keys`, counterparty and wire-policy provisioning; `key_wrapping` vault_transit and aws_kms accepted. Roadmap step 3 complete |
| 2026-12-21 | `0cd487c`, `745ae4a`, `6a9343c` (pqc-agility-rust) | C ABI sans-I/O form (`pqca_core_open/call/close`; key sets under UUIDv7 `keys_id`, wiped on release; fields, blind indexes, log fields, Mode C two-step opening, wire envelopes) and provider form (primitives at category 3 or above; classical only inside hybrids and composites); parsed requests wiped in every form; `key_import::import_key_material` shared with the engine; Python `Core`; change row 88 |
| 2026-12-21 | `863b452`, `fb32488` (pqc-agility-rust) | Production profile refuses `REQUIRE_TLS=false` (PostgreSQL, MySQL / MariaDB); CI PostgreSQL over verified TLS. Dynamic database users for MySQL / MariaDB (`MySqlPool`; C ABI `vault_dynamic` for mysql and mariadb; OpenBao MySQL plugin test) |
| 2026-12-21 | `52ec417` (pqc-agility-rust) | AWS Secrets Manager secrets store (`secrets.kind = aws_secrets_manager`): `pqc-agility-secrets-aws`; the AWS JSON 1.1 client moved into `pqc-agility-aws-client` and shared with the KMS adapter; moto 5.2.6 emulator job; Python test through the C ABI; production profile refuses plain HTTP |
| 2026-12-21 | `8980460`, `920ee40` (pqc-agility-rust); `126dcf2` | Kubernetes service-account authentication to Vault / OpenBao (`KubernetesAuth`: login without a token, cached and renewed, one re-login on 403; real-cluster test with kind and OpenBao TokenReview). Dynamic database users for PostgreSQL (core credentials port; pool retires connections at the renewal point; `VaultDatabaseCredentials`; schema `database.credentials`; C ABI `vault_dynamic`; Python test across a renewal with no database password) |
| 2026-12-20 | `8b8368b`, `2a5eb39`, `5a0919d` (pqc-agility-rust) | C ABI reads the deployment configuration schema v1 strictly (unknown keys and unavailable options refused by name; the spec examples tested in Rust and Python). Vault / OpenBao KV v2 secrets store (`pqc-agility-secrets-vault`) on a shared Vault client (`pqc-agility-vault-client`, also used by Transit): check-and-set 0 writes, references confined to the prefix, idempotent destruction; tested against OpenBao and Vault; `vault_kv` in the C ABI; production profile end to end in CI (PostgreSQL plus OpenBao over TLS, Python) |
| 2026-12-20 | `485fcd3` | Deployment configuration schema v1 (Blueprint change row 87) with valid and invalid examples validated in CI; `io` default clarified (native where the package provides it, otherwise rust) |
| 2026-12-20 | `2c9f047` | Language packages (Blueprint Section 6.4, change row 86): PQC Agility for \<language\> as a library with `crypto.backend` (native, core, auto) and `io` (native, rust) settings, native-only base install with the core as an optional component, overrides that never widen the effective algorithm set, C ABI forms (engine, sans-I/O, provider), ways to consume; contracts Section 1; compatibility matrix (integration paths through the one C ABI; installation tier for the preloaded profile defaults); new `docs/language-packages.md` (naming, repository layout, layers, configuration, concurrency, quality and release requirements, checklist, language order); roadmap to the beta |
| 2026-12-20 | `3809048`, `3003f0c`, `2338820`, `88409e9` (pqc-agility-rust); `6eed741` | C ABI crate `pqc-agility-ffi` and the Python binding (`bindings/python`, cffi over the C ABI): engine and provisioning handles with named JSON operations over the blocking engine and the PostgreSQL / MySQL adapters; header checked against the exports; boundary and end-to-end tests under Valgrind; Python tests end to end on PostgreSQL 19 (roles, policy refusal, protect, search, open, tampering, threads); `ci/check-unsafe.sh` confines and reports `unsafe`. Blueprint Section 6.4 Python row now the C ABI via cffi (change row 85). Found: no production secret store adapter exists yet (next item) |
| 2026-12-20 | `3c03898` (pqc-agility-rust) | MySQL adapter TLS over aws-lc-rs (driver feature `rustls-tls`): hybrid `X25519MLKEM768` preferred; a test checks the driver's default provider (and fails if a second rustls provider is enabled). Every adapter now prefers hybrid post-quantum TLS; the hybrid group is negotiated only when the database server's TLS library offers it (OpenSSL 3.5 or later) |
| 2026-12-20 | `4857547`, `f7d1d3e`, `0617334` (pqc-agility-rust); `58a6d19` | PostgreSQL adapter, second phase: provisioning service and policy loader, retention-aware erasure service, inline storage binding—ported from MySQL with their tests and run in CI on PostgreSQL 19; request, result, transition-rule, erasure, and inline-layout types moved to the core and shared with MySQL (public API unchanged). Adapter scenarios list PostgreSQL evidence for every store scenario (ST-01 to ST-08) |
| 2026-12-20 | `ad928fe` (pqc-agility-rust) | Minimum security category enforced: `check_new_key` refuses a cipher, KEM, signature, or key wrap below any assigned profile's minimum; `evaluate` reports key versions and enabled algorithms below it; MySQL policy loader and a provisioning test; conformance test of the category table and the floor. AWS KMS, Transit, and S3 adapters use rustls over aws-lc-rs with hybrid `X25519MLKEM768` preferred (previously ureq's ring fallback, classical groups only) |
| 2026-12-20 | `4608f30` | Security categories (Blueprint Section 7.7, change row 84): NIST IR 8547 categories mapped to the registry; `minimum_security_category` per profile (default 3) in the schema, pack format, importer, and pack checks; finding type `below_minimum_security_category`; hash categories (2, 4, 5); policy pack 2026.12.4 (minimum 3 everywhere, `SLH-DSA-SHA2-128s` disabled by default via setting revisions); category cases in the policy-resolution vectors |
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

### PHP (`pqc-agility-php`)
| Date | Commit | Item |
| :--- | :--- | :--- |
| 2026-12-22 | `0d06f20`, `aa6684d` | Docblock examples on `Engine`, `Provisioning`, and `Core` (a test parses them, checks every call against the methods' signatures, and runs the `Core` ones); six example programs (`examples/`, the same as the Rust ones, files in the `Core` form) run in the PHP 8.6 CI job |
| 2026-12-21 | `25ee7a3`, `90054cf`, `911d4f2` | Package over the Rust core through PHP FFI; tested on PHP 8.3 to 8.6; the signed native library installed and verified by `vendor/bin/pqca-install` |
| 2026-12-21 | `6ae4f3f`, `722d207` | Tests with nginx and PHP-FPM (parallel requests, worker memory, a database); Alpine Linux |
| 2026-12-21 | `b2f53b7`, `0109a3a` | Memory growth in long-running workers fixed; Workerman, Swoole, and FrankenPHP tested, with the Engine on PostgreSQL |
| 2026-12-21 | `5818fe1`, `59f1e49`, `96e719c` | Releases `0.1.0-beta.2` to `beta.4` with the released Rust core |

### Python (`pqc-agility-python`)
| Date | Commit | Item |
| :--- | :--- | :--- |
| 2026-12-22 | `0db6590`, `11f5149` | Docstring examples on `Engine`, `Provisioning`, and `Core` (`Core` ones are doctests; a test checks every call against the methods' signatures); six example programs (`examples/`, the same as the Rust ones, files in the `Core` form) run in CI |
| 2026-12-21 | `93718e0`, `448b807` | Platform wheels bundling the native library; release workflow for PyPI with trusted publishing |
| 2026-12-21 | `583d10d` | `Provisioning.export_cbom`: the live CBOM |

### Website and tool tests
| Date | Commit | Item |
| :--- | :--- | :--- |
| 2026-12-21 | `0b10076`, `6015771` | First version, served at pqcagility.dev |
| 2026-12-21 | `d0550d3` – `5cff30e` | Protect Now and Stay Protected, industry pages, cloud page (load balancers, CDNs, API gateways; Terraform and CloudFormation examples), inventory page |
| 2026-12-21 | `353f841` – `34285fd` (cbom-tool-tests); `943e710` | Four free CBOM tools tested; results on the inventory page; issues reported to cdxgen (#5118) and cryptarium (#29) |
| 2026-12-21 | `7a7590b` – `0155bf1` | Rust, Python, and PHP guides; configuration page (pooling, PgBouncer and ProxySQL tested with TLS); About page |
| 2026-12-22 | `3c7506a` | Guides: Python and PHP tabs beside Rust, read from the pinned `pqc-agility-python` and `pqc-agility-php` submodules; the website's own example copies removed (the Python, PHP, and Stay Protected pages read the programs from the submodules) |
| 2026-12-22 | `683090d` | Guides: eight workflow pages showing the Rust example programs whole, read at build time from the pinned `pqc-agility-rust` submodule (a missing file fails the build); language tabs for Python and PHP later |
| 2026-12-21 – 22 | `79e8917` – `e6bfdfd` | Performance page (`0.1.0-beta.4` results, an 8-hour run, category 5, Windows, the two parts of the envelope); "Terms we use" on Concepts |

## Next (in order)

Reviewed on 2026-12-22. Roadmap steps 1-5 are complete for Rust and PHP; the template for each language is [language packages](language-packages.md). Order: stability first, then expand.

**Stability**
1. **Tested examples,** one per task: setup, protect / open / search, the public-key envelope, erasure, files, messages between organizations, rotation, the live CBOM, and `Core` without a database.
   * Done (2026-12-22): Rust, nine programs; Python and PHP, six each (`fields`, `envelope`, `messages`, `cbom`, `files` in the `Core` form, `core`). All run in CI against PostgreSQL 19 and are shown on the website's [guides](https://pqcagility.dev/docs/guides/) in Rust, Python, and PHP tabs from pinned submodules (no copies). Short examples in the API documentation of all three, checked in CI (Rust doctests, Python docstrings with doctests for `Core`, PHP docblocks with a signature check).
   * Left: erasure and rotation in Python and PHP, which need rotation and retention-aware erasure in the C ABI first (a library change, planned on its own); files through the engine form and range reads in Python and PHP (the C ABI has files only in the `Core` form).
   * Also found, each to be planned on its own: a running service keeps opening erased values until its key cache expires (`cache.key_ttl_seconds`, 300 by default); the envelope example cannot show a writer refused the private key with the development secrets store (an OpenBao demo would).
2. **Sample application** to test the workflows end to end (a small customer-records service): first setup, daily use, rotation, erasure with a legal hold, a partner exchange, a policy finding, the CBOM. Every gap found is recorded and fixed or planned.
3. **Next beta (on the author's go):** `d9a6870` (MySQL through ProxySQL), the `pqc-agility` crate and `Engine::public_keys` (then the guides' note about using it from the repository is removed), the new crate descriptions, and what the examples and the sample find; then the configuration page's ProxySQL sentences.
4. **Stability statement and versioned C library (SONAME):** byte formats `v1` and the schema frozen for the beta; APIs and the C ABI may change before 1.0; a deprecation policy.
5. **Policy pack review** (a new pack version, each item checked at its source): RBI title "Quantum Secure and Adaptive Financial Ecosystem (Q-SAFE)"; BaFin dates (30 June 2027, end of 2028, 2030, 2035); Chrome and P-256 certificates (15 March 2027); Microsoft (23 February 2027); DST, India. Includes the older verification list under "Specification and data".
6. **Repository hygiene:** CONTRIBUTING, code of conduct, issue templates, DCO sign-off (`SECURITY.md` exists in every repository); `security@pqcagility.dev` once the domain's mail records exist.

**Expand**

7. **Python without PyPI:** wheels on a GitHub release, installed with `pip install <url>`; examples and guide move to PyPI when the account exists.
8. **Go:** a module over the C ABI (cgo), import path `pqcagility.dev/go` with its vanity page on the website; no registry account needed.
9. **Java:** native backend from the JDK (ML-KEM and ML-DSA since JDK 24) where it serves an algorithm, and the Rust core through the Foreign Function & Memory API for the rest (SLH-DSA, composites, store adapters), with `crypto.backend = auto` choosing per algorithm; virtual threads for concurrency; Maven Central namespace `dev.pqcagility` (DNS TXT record by the domain owner).
10. **Node.js,** once the author's npm account and `@pqc-agility` organization exist: a package over the C ABI (Node-API), prebuilt per platform, trusted publishing with provenance.
11. **CBOMkit Action v2.4.0 retest** (allowed from 22 December 2026; digest `sha256:e8a8cfbfbfe47c9e277bd7ab689f645314b838325216b1bc110f83f9cadcb38d`); update the inventory page.
12. **Website demo:** the Rust core with its pure-Rust provider compiled to WebAssembly, so no server holds keys, with sample code beside each step; then a role-based entry on Home.

**When it fits:** RoadRunner and AMPHP tests; a draft report to PHP about the FFI memory growth in long-running workers (worked around in `b2f53b7`); ProxySQL with MariaDB; connection reuse for Vault and AWS HTTP calls; caching of the policy and current key version (a security trade-off, discussed first); IAM database authentication; a category 5 post-quantum hybrid for stored data (`SecP384r1MLKEM1024`); Python benchmarks; a Python native backend (`cryptography`); a deployment guide (PostgreSQL with OpenBao on Kubernetes), configuration reference, and API reference; .NET, Ruby, and Swift; a recheck of the cloud page every few months; the beta announcement; an independent review of the C ABI and the cryptographic constructions before 1.0.

**Waiting on others** (checked monthly; blocks nothing): the PyPI account (sign-up problem reported to PyPI); the upstream issues listed below.

**Standing item — track upstream safe APIs** in the `openssl` crate for the functions in `pqc-agility-provider-openssl/src/ffi.rs`. Status on 2026-12-19: ML-KEM bindings and high-level API (rust-openssl #2405, #2636, #2648, #2649) open since 2025–2026; `EVP_MAC` wrappers (#2512) open since October 2025; nothing yet for message signing with a context string or SLH-DSA. Policy: `ffi.rs` stays the implementation until a *released* `openssl` version provides an equivalent API; switch one function at a time, only after the full suite (KATs, ACVP, RFC 10073, FIPS mode, Valgrind) passes against that release. Supporting those PRs (review, tests, or a new PR) is optional and posted only with the maintainer's approval of this project.

**Upstream issues to watch** (recheck now and then):
* [aws/aws-lc#3989](https://github.com/aws/aws-lc/issues/3989) (posted 2026-12-22): Windows x86-64 builds lack the ML-KEM, ML-DSA, and X25519 assembly, so they run 3 to 6 times slower than on Linux. When fixed, measure again on Windows and update "On Windows" on the Performance page. Related: pq-code-package/mlkem-native#1586 and awslabs/s2n-bignum#198.
* cdxgen #5118 and cryptarium #29, from the CBOM tool tests.

## Planned (backlog)

### When a deployment needs them
* **Key wrapping:** Google Cloud KMS and Azure Key Vault adapters (`IKeyWrapper`), each a separate crate tested against a live or emulated service with fault injection, like the Transit and AWS KMS crates.
* **Object storage readers:** Azure Blob Storage and Google Cloud Storage (`RangeReader`), pinned to the object version as the S3 reader is.
* **Further databases,** each passing the conformance suite: Oracle where feasible (testable with the Oracle Database 23ai Free container; the Rust driver needs Oracle Instant Client), SQL Server, and MongoDB (replica-set transactions, conditional updates in place of `SELECT … FOR UPDATE`, standard UUID representation).
* **Native implementations** where the runtime offers the needed algorithms (for example, Java, Go); PHP can use `sodium_compat` ML-KEM-768 natively but needs the Rust core for ML-DSA-65/87 and SLH-DSA.
* **`XCHACHA20` files:** the provider port needs a block-counter parameter (draft-irtf-cfrg-xchacha counter at `byte_offset / 64`); until then `FILE:v1` supports `AES-256-CTR` only. `XCHACHA20` stays disabled in every preloaded profile.

### Release process
* Policy packs may move to a dedicated repository. (Signed releases and signed policy data packs are done.)

### Scheduled by external dates
* **Seed-based ML-KEM storage** (64-byte `d ‖ z`) once every supported provider can import seeds (`aws-lc-rs` 1.20 cannot; OpenSSL 3.5 can); a new `metadata_schema_version`.
* **Remove deprecated algorithms** per the registry lifecycle when the followed publications' milestones pass (NIST IR 8547: deprecated after 2030, disallowed after 2035).

### Specification and data
* **Two storage roles, written into the contracts:**
  1. *Metadata, policy, and audit store* (`security_keys`, `security_subject_keys`): accessed through the repository ports by the library itself—native implementations or the Rust core—with the library's own least-privilege credentials.
  2. *Protected business data* (inline columns or sidecar): written by the host application in its own transaction, because inline storage must commit atomically with the business row. The Rust storage binding adapters already join the caller's transaction; through FFI, the Rust core returns protected values in stored text form and the host persists them with its own connection, driver, or ORM.
* **Capability validation at startup:** each implementation publishes a capability manifest and validates its dependencies (library and module versions, FIPS module and CMVP certificate) before enabling an algorithm. Recording what each provider serves (`record_inventory`) is done; version and certificate checks remain.
* **CNSA 2.0 profile** in the policy packs: NSA CNSA 2.0 as a publication (pure ML-KEM-1024 and ML-DSA-87; post-quantum hybrids tolerated during the transition; dates through 2033), and a preloaded profile for US national security systems with `minimum_security_category` 5—verified against the primary NSA documents before release (Blueprint Sections 1.1, 7.7). Needs a SHA-384 data-key derivation for Mode B: `KEM_DEK:v1` is fixed to HKDF-SHA-256, so HKDF-SHA-384 means a new `KEM_DEK` format version with Appendix B vectors and provider support.
* **Policy pack verification to-do** (from the [2026.12.0 README](../policy-packs/core/2026.12.0/README.md)): BSI TR-02102-1 post-quantum hybrid wording and rules; UK NCSC dates and milestones; CSA 2028 milestone and advisory date; FIPS 203/204/205 approvals against the standards; OMB M-26-15 and EO 14412 deadlines; RBI Q-SAFE title, date, December 2027 milestone, recommendation numbers; CERT-In BOM Guidelines v2.0 legal force; MAS consultation title and date.
* **Storage sizing and performance guide,** including data volumes per library table (small: key metadata, policy, history, audit; large: `crypto_envelopes` sidecar, `data_subject_keys`, replay guard, provider inventory), where distribution in sharded databases follows the host identifier each large table is looked up by (`record_pk`, `data_subject_id`, `message_id`), and the bucketed UUIDv8 layout as an option alongside database-side hashing.
* **Caching guidance** for future storage and cache adapters: shared caches hold protected values or key references only, never plaintext; decrypted data stays in process memory under a bounded lifetime.
* **Architecture diagram refresh** (three key tables, provider chain, policy layer, storage binding, erasure and rotation flows).

### Outside the repositories
* Live article updates (manual, WordPress).
* Domain `pqcagility.dev` registered (2026-12-20); the site is served there since 2026-12-21 and the schema `$id` URLs resolve. Mail records pending.

## Decisions Log

| Decision | Rationale | Where recorded |
| :--- | :--- | :--- |
| Each algorithm is named by its job; "post-quantum hybrid" in text, which the IETF calls PQ/T hybrid (RFC 9794); configuration values keep their `hybrid` names (2026-12-22) | "Symmetric" and "asymmetric" describe algorithms, not a set of them, and "hybrid encryption" also means public-key encryption in general; renaming values would break deployments | Blueprint Section 7.1; website Concepts |
| Key encapsulation (Mode B) and the signature or MAC are chosen independently (2026-12-22) | Each gives one property: the writer cannot read, or others can check who wrote it; measured cost of each | Blueprint Section 9.2; Performance page |
| Releases only from CI: trusted publishing, provenance, SBOMs, signed native libraries and packs; each crates.io deployment approved by the author | No long-lived tokens; anyone can verify what was published | `release.yml` in the Rust, Python, and PHP repositories; `policy-packs.yml` in spec |
| PHP through FFI over the C ABI, PHP 8.3 to 8.6, with an installer that downloads and verifies the signed native library | No PHP extension to build; one C ABI for every language | pqc-agility-php README |
| Dependencies and container images at least two weeks old, and pinned | Time for bad releases to be found and withdrawn | Practice since 2026-12-20 (PostgreSQL adapter, above); not yet in the engineering standards |
| Language packages default to `crypto.backend = auto` over what is installed and `io = native`; the base install is native-only and the Rust core an optional component | Teams choose their moving parts by what they install; overrides choose who runs an allowed algorithm but never widen the effective set | Blueprint Section 6.4; language-packages.md |
| One repository per language (`pqc-agility-<language>`), packages named per ecosystem convention (`pqc-agility`, `dev.pqcagility`, `PqcAgility`, `@pqc-agility/pqc-agility`, `pqcagility.dev/go`) | Native tooling and release cadence per ecosystem; names verified free on PyPI, crates.io, npm, NuGet, and Packagist on 2026-12-20 | language-packages.md |
| One C ABI for every language binding; Python through cffi over it (not PyO3); first binding exposes the blocking engine and provisioning with the Rust store adapters | One boundary to secure, memory-check, and keep stable for all languages; named JSON operations add features without ABI changes; the engine form is usable end to end at once | Blueprint Section 6.4; change row 85 |
| Minimum NIST security category 3 per profile for cipher, KEM, signature, and key wrap; hashes, MACs, and KDFs outside it | Category 3 is NIST's recommended default (ML-KEM-768) and matches the default signature; a floor stops accidental Category 1 keys; hashes have fixed uses, MACs and KDFs have no NIST category | Blueprint Section 7.7; pack 2026.12.4 |
| Blocking ports and adapters first; asynchronous form later over the same sans-I/O core; no async runtime inside other languages' processes | One behaviour and byte format for every host; the host's runtime does I/O; form chosen in code, adapters by configuration | Contracts, Execution Model |
| Two-step encrypt-then-sign/MAC; verify before decrypt | Independent key lifecycles, auditability, no single-step AEAD | Blueprint Sections 2, 9 |
| Per-purpose keys by default; Mode B public-key envelope and Mode C per-data-subject keys optional | Simplicity by default; writer-cannot-read and erasure when needed | Blueprint Section 9.2, 9.8 |
| `AES-256-CTR` default; `XCHACHA20` supported but disabled in every profile | FIPS-approved default; no authority endorses XChaCha20 | Blueprint Section 7.2, 9.2 |
| Three key tables (encryption, signature, blind index) in lock-step versions | Three-way key isolation | Blueprint Section 8.2; schema 01 |
| Current-state tables plus append-only history tables written by the application; no triggers | Application owns logic and identifiers | Schema 08; Blueprint Section 8 |
| Application-generated UUIDs in `CHAR(36)`, pluggable UUIDv7/UUIDv8 | Application controls identifiers | Blueprint Section 8.1; contracts |
| PostgreSQL schema generated from the MySQL reference; native types where PostgreSQL has them (2026-12-20) | One schema source avoids drift; native `uuid` (Blueprint Section 8.1), `UNIQUE NULLS NOT DISTINCT`, and an ICU collation give PostgreSQL the same or stricter guarantees; smoke tests ported once, pack checks generated | `schema/postgresql/README.md` |
| MariaDB through the MySQL store crate and a generated schema, not a separate adapter (2026-12-20) | Same wire protocol and driver; the differences found by testing are two syntax forms in the schema (generated) and one upsert form (now portable); one code path and one schema source avoid drift; both databases run the full suites in CI | `schema/mariadb/README.md` |
| UUIDv7 counter fixed at 26 bits, not configurable (2026-12-20) | One process cannot exhaust it (≥ 33.5 million per millisecond against a generation cost of tens of nanoseconds); pipelines such as Kafka scale by adding producers, each with its own counter; 42 bits would cut random bits from 48 to 32 and double the layouts every binding must implement; a setting can be added later on measured need without data migration | Blueprint Section 8.1 |
| Manual, replica-based key rotation with a short planned cutover | Controlled change | Blueprint Section 11 |
| Composite signatures per RFC 10073, assembled in the core | Components may come from different providers; PQ part inside a validated module | Blueprint Section 6.2, 9.2; contracts 4.2 |
| Classical algorithms only as components of post-quantum hybrids; Ed25519 and RSA-4096 standalone verify-only; ECDSA composite opt-in | New keys are post-quantum; EdDSA preferred | Blueprint Section 7.2; pack 2026.12.3 |
| Registry lifecycle `candidate` → `supported` → `deprecated` → `withdrawn` | Disable, then remove in a later major release | Blueprint Section 7.2; schema 01 |
| Packs revise preloaded defaults only where never changed by the organization | Never override an organization's own settings | Blueprint Section 7.6; `setting_revisions` |
| Opaque key handles bound to one provider and one algorithm | Keys stay inside providers; enforces key isolation | Contracts 4.1, 4.2 |
| ECDSA P-384 composite component stored as DER `ECPrivateKey` (RFC 10073) | Byte-for-byte compatibility with the RFC and other implementations | Blueprint Section 9.2 |
| Stored ML-KEM keys in FIPS 203 expanded form | Portable across all current providers | Blueprint Section 9.2 |
| KMAC256 with 512-bit output and empty customization string | Domain separation lives in the canonical input | Blueprint Section 9.3 |
| Rust MSRV 1.89 | Current patch releases of RustCrypto crates | `pqc-agility-rust` README |
| No panics in Rust library code | Production robustness; panics must not cross into host applications | Engineering standards 3.1 |
| OpenSSL backend outside the default workspace members; built and tested in its own CI job against OpenSSL 3.5.9 with the FIPS provider | Most systems lack OpenSSL 3.5 development files; the default build stays portable | `pqc-agility-rust` README |
| `unsafe` only in the OpenSSL provider and C ABI crates, confined and reviewed | Needed for FFI; everything else forbids it | Engineering standards 3.2 |
| Prepared statements (bound parameters) mandatory; typed filters in document stores; ORMs only with the same guarantees | Injection resistance across SQL and NoSQL adapters | Engineering standards S13 |
| Sans-I/O core: synchronous, no I/O, the FFI surface; resolution and persistence behind ports with sync and async adapters; no library-owned async runtime | One design for sync and async Rust hosts and every FFI language | Contracts (Execution Model); Blueprint Section 6.4 |
| UUIDv7 by default and UUIDv8 for custom layouts; no UUIDv4 | Uniform, time-ordered surrogate keys; distribution in sharded databases comes from hashing by the database or a bucketed UUIDv8 prefix | Blueprint Section 8.1 (update pending) |
| Native implementations and the Rust core are parallel; each algorithm is enabled only where its implementation and dependencies are validated | Maximum reach without weakening any deployment | Blueprint Section 6.4; capability check |

## Open Questions
* None blocking.
