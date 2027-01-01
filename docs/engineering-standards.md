# Engineering Standards (library development)

**Applies to:** every implementation of this specification—the Rust core ([`pqc-agility/pqc-agility-rust`](https://github.com/pqc-agility/pqc-agility-rust)), native implementations in other languages, language bindings, and reference adapters (for example, the MySQL schema). They suit any library like it: a reusable, security-sensitive component that other applications embed.
**Status:** normative: every change to these repositories follows it, and a deviation is recorded under [Gaps](#9-gaps) with its reason. Each rule names where it is enforced; rules without automated enforcement are listed there too.
**Related:** [Application development](application-development.md) and [Framework development](framework-development.md) apply the same approach to those kinds of work. Interface-first design and adapters at every level are the rule here, because a library must fit many hosts; they are a choice, not a rule, for applications.

The library is a reusable component embedded in other applications. Several widely used guidelines—OWASP ASVS and Top 10, the OWASP Top 10 for LLM Applications, and the Twelve-Factor App methodology—are written for whole applications. This document states what each means at **library scope**: what the library itself guarantees, and what it leaves to the host application.

---

## Approach
How this project is built, written so that any software team, building a library or an application, can use it. People and AI assistants work together; the human gates and reviews are what keep that safe.

**The six steps**
1. **Understand the requirements, the concept and the design first.**
   * The project's or product's requirements and, where applicable, its dependencies on other systems and teams in the organisation.
   * Threat model, OWASP ASVS and Top 10, Twelve-Factor, primary sources. Every claim traces to a source.
2. **Build on mature code from each ecosystem:** pinned, at least two weeks old, checked for advisories and licences. No new dependency without approval.
   * In an application: use only libraries that the organisation's policy allows (licence, source, maintenance, support).
   * In a library, in-house or open source: depend only on stable, maintained libraries with compatible licences. Teams that adopt it inherit everything it brings, and they will check its licence and stability before using it in their applications. Make that check easy with a clear licence, an SBOM, the support status and version policy, and a changelog.
3. **Use AI to put it together, test, validate, fix and test again:** a test that fails before each fix, fresh environments as in CI, every platform, and a light load on shared CI.
4. **Cross-check:** each part against its contract and against the other parts, the core against published test vectors, and alternative implementations for identical output.
5. **Keep human gates along the way:** written plans, approvals for interface, data-format, dependency and release changes, and source checks.
6. **Finish with human code review, combined with humans testing it.**

**Focus areas across all steps**
* **DevSecOps pipeline:** every change passes the same automated checks: unit, integration and end-to-end tests; SAST on our own code; SCA on dependencies, with an SBOM; secret scanning; fuzzing of whatever parses untrusted input; and DAST on running applications. Tools are pinned, and their findings are triaged in one place. The tools this project uses are in [Security Tooling](#81-security-tooling); DAST applies to applications, and so to this project's sample applications.
* **Red-team review:** before a release, someone with no stake in the change (a person or an AI agent) tries to break it. Findings are recorded and kept private until a release fixes them. Each fix comes with a regression test, and the fixes are checked again. An AI agent's review reads code and documents but runs nothing, and a model reviewing work written with the same model may share its blind spots; so its findings are checked against the code before fixing, the checks that run code ([Section 8](#8-testing-standards)) stay the evidence, and a review by a different model or a person is preferred where it matters. An independent expert review is on the roadmap.
* **Newcomer review:** someone new to the work (a developer, architect, tester or support engineer joining the team) reaches a working result from the published documents alone. Every place they get stuck is a finding, in the documents or in an error message. The same check tells you how well new team members will be onboarded.
* **One findings register:** every finding from reviews, tests and newcomers goes in one list with its status: open, planned, fixed in a version, or not fixed with a reason.
* **Fewer, larger releases:** the DevSecOps pipeline runs on every commit, and sample applications are tested in a test environment, DAST included, but a release is cut only after people have validated a whole batch. So adopters face fewer versions to evaluate and update to, human review covers the batch rather than a stream of small releases, and the project stays within the limits that package registries set for free accounts (releases, storage or published size; some registries grant open-source projects an exemption on request). This holds whether the library is open source or under another licence. Rehearse each release, automate repeated steps, and say in each release what to check when updating.
* **Operability:** errors name the cause without leaking secrets, and warnings are structured log lines. Scheduled jobs can be switched on and off and tuned without a deployment.

What each practice has caught here is in [Lessons and Practices](#82-lessons-and-practices).

## 1. Architecture Principles

| Principle | Rule | Where it lives |
| :--- | :--- | :--- |
| **Interface-first** | Every capability is defined as a language-neutral contract before any implementation. Implementations conform to the contract, not to each other. | [`interfaces/contracts.md`](../interfaces/contracts.md) |
| **Adapter pattern at every level** | Cryptographic providers, secrets stores, metadata repositories, storage bindings, audit logs, identifier generators, and replay guards are ports with interchangeable adapters. Hosts choose adapters through configuration. | Contracts Section 4 (ports); `CryptoProvider` and `ProviderChain` in the Rust core |
| **Portability by conformance** | Byte formats are canonical and versioned. Every implementation must reproduce the published conformance vectors; CI in each repository runs them. | [`conformance/`](../conformance/README.md); `pqc-agility-rust` pins this repository as a submodule |
| **Opinionated secure defaults** | Preloaded profiles enable only vetted algorithms; defaults are the recommended choice (for example, `ML-KEM-768`, `ML-DSA-65`, `AES-256-CTR`, `HMAC-SHA512`). Configuration can narrow or extend within the registry, never below it. | Blueprint Section 7.2; policy packs |
| **No insecure options** | A denylist (`none`, `MD5`, `SHA-1`, `DES`, `3DES`, `RC4`, `AES-ECB`, IV reuse) is fixed in code and cannot be configured. Classical public-key algorithms exist only as components of post-quantum hybrids or for verify-only legacy data. | Blueprint Section 7.2; pack validation rejects enabling component-only or verify-only algorithms |
| **Agility without downgrade** | Stored data carries key references, never algorithm names; algorithms are resolved from the metadata store. | Blueprint Section 2 (Principle 3) and Section 9 |
| **Zero trust at library scope** | Nothing the library reads is trusted for where it came from: every stored value, envelope and file is verified before it is decrypted; database and key service connections use TLS with the server's certificate checked, and the production profile refuses them without it; each part uses its own least-privilege database role. Following [NIST SP 800-207](https://doi.org/10.6028/NIST.SP.800-207) | [Threat model](threat-model.md) |
| **Authenticated encryption, verified first** | Encryption alone does not stop tampering. Every value is encrypted, then signed or MACed over the ciphertext and its context (encrypt-then-sign, encrypt-then-MAC), and the signature or MAC is verified before anything is decrypted; a failure gives one reason and no partial plaintext | Section 4.2 (ASVS 11.3.2 to 11.3.5); Blueprint Section 9 |
| **Upgrades without downtime** | A new version works beside the previous one during a rolling upgrade: byte formats are versioned, so old values keep opening; schema changes are additive and are applied before the new code; release notes say which part to update first | Changelogs; `schema/*/upgrades/` |
| **Policy as data** | Authority rules, deadlines, and defaults ship as versioned data packs; a change in a rule never needs a code change. | Blueprint Section 7; [`policy-packs/`](../policy-packs/README.md) |

## 2. Secure Coding Rules (All Languages)

| # | Rule | Enforcement |
| :--- | :--- | :--- |
| S1 | **No crashes across the public API.** Library code never panics, aborts, or lets an exception escape for a condition caused by input or environment; failures are returned as errors. | Rust: Clippy deny lints (Section 3). Other languages: equivalent linters and tests |
| S2 | **One uniform external error.** Callers see a single generic error for cryptographic failures; the specific internal reason is logged under a correlation identifier (no padding- or MAC-oracle signals). | Blueprint Section 9.6; contracts error model |
| S3 | **Verify before decrypt.** No plaintext is produced, and no decapsulation is performed, before the signature or MAC verifies. | End-to-end tests with a spy provider (`pqc-agility-rust`, `tests/end_to_end.rs`) |
| S4 | **Secrets never leave through side channels.** Key material never appears in errors, logs, debug output, or panics; secret buffers are zeroized on drop; keys are held in opaque handles bound to one provider and one algorithm. | `KeyHandle` (no material in `Debug`); `Zeroizing`; key-isolation tests |
| S5 | **Constant-time comparison** for MACs, tags, and any secret-dependent equality. | Provider `mac_verify`; library primitives only |
| S6 | **Validate at every boundary.** Lengths, encodings (canonical lowercase UUIDs, `key_label` pattern), algorithm/key binding, and stored-key integrity (for example, the FIPS 203 hash check on ML-KEM keys) are checked before use. | Unit and conformance tests |
| S7 | **Fail closed.** An unknown algorithm, an unresolved capability, or a missing validated module stops startup; it never silently falls back. | Startup capability check (`ProviderChain::check`) |
| S8 | **Fixed, canonical encodings.** Signed and derived inputs use the length-prefixed canonical encoding with domain tags; no ambiguous concatenation. | Blueprint Section 9.1; conformance vectors |
| S9 | **Least privilege.** Runtime, provisioning, policy administration, auditing, and erasure use separate credentials and roles; the runtime role cannot change keys or policy. | Reference schema roles and grant checks (`schema/mysql/09_roles_and_grants.sql`, `tests/grant_checks.sh`) |
| S10 | **Tamper-evident audit.** Key lifecycle and policy events are appended to a hash-chained audit log. | `AUDIT_EVENT:v1` vectors; schema smoke tests |
| S11 | **No hidden state, no printing.** The library keeps no global mutable state and writes nothing to standard output; it reports through return values and injected interfaces. The only exception is a short list of warning lines on standard error, one JSON object each (`tls12_allowed`, `inventory_not_recorded`, `inventory_row_skipped`), documented in the contracts and written with errors ignored. | Rust: `print_stdout`, `print_stderr`, `dbg_macro` denied; the warning lines are written explicitly and tested |
| S12 | **Pinned, reviewed dependencies.** Lockfiles are committed; dependency versions are explicit; cryptography comes only from vetted libraries, never hand-rolled primitives (constructions such as KMAC on cSHAKE are checked against published vectors). | `Cargo.lock`; known-answer tests Dependency advisories, licenses, and sources are checked in CI (`cargo deny`, `cargo audit`), with every exception documented in `deny.toml`; Python tool dependencies are pinned with hashes. |
| S13 | **Parameterized database access only.** Every SQL statement—hand-written or generated by an ORM, including for the security-critical key, policy, and audit tables—uses prepared statements (bound parameters); identifiers such as table and column names come only from validated configuration, never from input; no SQL text is built from data. Document-store adapters build typed filters and never pass caller-supplied objects or operators (for example, `$where` or `$expr` from input) into queries. ORMs are welcome where they widen database support, provided they guarantee bound parameters, explicit transactions, row locking or conditional updates, and no schema changes at run time; explicit SQL is used where control over locking or latency matters more than breadth. | Adapter conformance suite ([planned](project-status.md)); code review |

## 3. Rust-Specific Rules

### 3.1 No Panics in Library Code
Workspace Clippy lints (`pqc-agility-rust/Cargo.toml`, `[workspace.lints.clippy]`) **deny**: `unwrap_used`, `expect_used`, `panic`, `unreachable`, `todo`, `unimplemented`, `indexing_slicing`, `string_slice`, `arithmetic_side_effects`, `panic_in_result_fn`, `exit`, `mem_forget`, `dbg_macro`, `print_stdout`, `print_stderr`, and `undocumented_unsafe_blocks`. Library code uses `?`, `get(..)`, `split_at_checked`, and `checked_*` arithmetic instead. Tests may panic, because a failed assertion is how a test fails (`clippy.toml` and an `allow` block at the top of each integration test file). Every new crate sets `[lints] workspace = true`.

### 3.2 Unsafe Code
* **Default:** `unsafe_code = "forbid"` for every crate.
* **Permitted exceptions (two crates only):**
  1. The OpenSSL provider crate (`pqc-agility-rust/crates/pqc-agility-provider-openssl/src/ffi.rs`, in use), for direct calls to OpenSSL functions not yet exposed safely by the `openssl` crate (KEM encapsulation, message signing with a context string, SLH-DSA keys, KMAC, FIPS status). The crate also denies `clippy::multiple_unsafe_ops_per_block`, so each `unsafe` block holds one operation, and CI runs its tests under Valgrind with the FIPS provider enforced.
  2. The C ABI crate used by language bindings, whose exported functions necessarily accept raw pointers. Handles are numbers checked against a table the library owns, not pointers (C ABI 2.0); the design, and what was learned from UniFFI, is in [`crates/pqc-agility-ffi/DESIGN.md`](https://github.com/pqc-agility/pqc-agility-rust/blob/main/crates/pqc-agility-ffi/DESIGN.md).
* **Rules for those crates:**
  - `unsafe` is confined to one module (`ffi.rs` in the OpenSSL provider, `abi.rs` in the C ABI crate, plus the C ABI crate's own tests and its fuzz target `fuzz/fuzz_targets/c_abi.rs`, which call its C functions); the crate otherwise denies it. CI fails if `unsafe` code appears anywhere else (`ci/check-unsafe.sh`) and reports the amount.
  - Every `unsafe` block carries a `// SAFETY:` comment stating why it is sound (lint-enforced).
  - Every C object is owned by a Rust wrapper that frees it on drop, including on error paths.
  - Every return code and pointer is checked; buffer lengths come only from Rust slices.
  - The C ABI exposes opaque handles, never Rust types, and catches any unwinding from dependencies at each entry point, returning an error code.
  - CI runs these crates' tests under a memory-error detector (Valgrind): the OpenSSL provider's tests that reach every function in `ffi.rs`, and the C ABI's boundary tests plus an end-to-end test of its functions against PostgreSQL.
  - Safe wrappers are contributed upstream; the local `unsafe` module is removed once they are released.

### 3.3 Toolchain
* Minimum supported Rust version: **1.89** (edition 2024), tested in CI on Linux, Windows, and macOS.
* `cargo fmt --check` and `cargo clippy --all-targets -- -D warnings` must pass.

## 4. OWASP Mapping

### 4.1 OWASP Top 10:2025
The [OWASP Top 10:2025](https://top10.owasp.org/2025/) categories at library scope. Categories the host application owns are marked as such.

| Category | Library-scope response |
| :--- | :--- |
| A01 Broken Access Control | The host's, for its users. Within the library: separate database roles for runtime, provisioning, policy administration and erasure, each refused what the others may do; a rotation is approved by a different person than the one who planned it (`same_actor`) |
| A02 Security Misconfiguration | Preloaded secure profiles; fail-closed startup; pack validation rejects unsafe settings; the production profile refuses the development secret store; policy evaluator reports non-conformance |
| A03 Software Supply Chain Failures | Pinned dependencies with lockfiles or hashes, at least two weeks old when added; RustSec advisories, licenses and sources checked in CI on every change and weekly (`cargo deny`, `cargo audit`); OSV-Scanner; a CycloneDX SBOM per crate; build provenance attestations and SHA-256 sums for release archives; language packages load a native library only if its SHA-256 matches the list they ship |
| A04 Cryptographic Failures | Vetted algorithms only; denylist; two-step authenticated encryption with verify-before-decrypt; three-way key isolation; fresh IV per encryption; known-answer, NIST ACVP and conformance tests |
| A05 Injection | Values are always bound as statement parameters; the only names placed into statements (schema names) must match `[a-z0-9_]{1,63}`; requests are strict JSON (a repeated name is refused) |
| A06 Insecure Design | Threat model (Blueprint Section 3 and [threat-model.md](threat-model.md)); interface-first contracts; fail-closed startup |
| A07 Authentication Failures | The host's, for its users. The library authenticates to its databases and secrets stores over verified TLS, with short-lived dynamic credentials where the store offers them; credentials come from the environment or the secrets store, never from configuration |
| A08 Software or Data Integrity Failures | Signatures bound to `record_pk` and context; hash-chained audit log with signed checkpoints; policy pack signing is a [gap](#9-gaps) |
| A09 Security Logging and Alerting Failures | Audit events for key lifecycle and policy; uniform external errors with internal reasons logged; transition actions for keys that no longer meet their profile. Alerting on those events is the host's |
| A10 Mishandling of Exceptional Conditions | No panics in library code, none across the C ABI; every failure is a typed error with a stable reason; partly built values that may hold secrets are wiped; checks fail closed |

### 4.2 OWASP ASVS 5.0
Each requirement of [OWASP ASVS 5.0.0](https://owasp.org/www-project-application-security-verification-standard/) that a library can meet or help meet, with the level it belongs to (L1 to L3). **Library:** met by the library, as described. **Partly** or **Gap:** not, or not fully, met, with the reason. **Shared:** the library provides the means; the application configures or completes them. **Application:** the host's, for its own system. Requirements not listed belong to the application.

**V11 Cryptography**

| Requirement | Level | Status | How |
| :--- | :--- | :--- | :--- |
| 11.1.1 Key management policy and lifecycle | L2 | Shared | Key versions with statuses, rotation, revocation and erasure, every change audited (Blueprint Sections 8 and 11); the organisation's key policy is its own |
| 11.1.2 Cryptographic inventory | L2 | Library | Live CBOM export (CycloneDX 1.6) of keys, algorithms, modules and connections |
| 11.1.3 Discovery of all cryptography | L3 | Shared | The CBOM covers what the library protects; an inventory scan covers the rest of the system |
| 11.1.4 Migration plan to new standards | L3 | Library | Policy packs with authority deadlines; the evaluator proposes transition actions; rotation moves stored data |
| 11.2.1 Industry-validated implementations | L2 | Library | aws-lc (with its FIPS 140-3 module, required where configured) and RustCrypto; no hand-written primitives (S12) |
| 11.2.2 Crypto agility | L2 | Library | Stored data names key versions, not algorithms; algorithms change by policy and rotation, without code changes |
| 11.2.3 At least 128 bits of security | L2 | Library | Registry minimum security category enforced for new keys; verify-only legacy algorithms are Ed25519 and RSA-4096 |
| 11.2.4 Constant-time operations | L3 | Shared | Library comparisons of MACs and tags are constant-time (S5); primitives rely on the providers' implementations |
| 11.2.5 Secure failure, no oracles | L3 | Library | One uniform error for cryptographic failures (S2); verify before decrypt (S3) |
| 11.3.1 No insecure modes or padding | L1 | Library | ECB and PKCS#1 v1.5 are on the fixed denylist |
| 11.3.2 Approved ciphers and modes | L1 | Library | AES-256-CTR in encrypt-then-sign or encrypt-then-MAC (11.3.3, 11.3.5); every value is authenticated |
| 11.3.3 Protection against modification | L2 | Library | Every value, file chunk list and message is signed or MACed over its ciphertext and binding |
| 11.3.4 Nonces never reused | L3 | Library | A fresh IV for each encryption, and a fresh data key for each value in Mode B |
| 11.3.5 Encrypt-then-MAC | L3 | Library | The signature or MAC covers the ciphertext |
| 11.4.1 Approved hash functions | L1 | Library | SHA-2 and SHA-3 families only; MD5 and SHA-1 on the denylist |
| 11.4.3 Collision-resistant hashes for integrity | L2 | Library | SHA-2 or SHA-3 with at least 256-bit output in signed inputs; MACs are HMAC-SHA256 to HMAC-SHA512 or KMAC256 |
| 11.4.2, 11.4.4 Password storage and password-based keys | L2 | Application | The library stores no passwords and derives no keys from passwords |
| 11.5.1 CSPRNG for secrets | L2 | Library | Keys, IVs and data keys come from the providers' CSPRNG; identifiers (UUIDv7) are not secrets |
| 11.5.2 Random generation under load | L3 | Library | The providers' generators, seeded by the operating system |
| 11.6.1 Approved key generation and signatures | L2 | Library | ML-DSA, ML-KEM and composites per FIPS 203, 204 and RFC 10073; key checks on import |
| 11.6.2 Approved key exchange | L3 | Library | ML-KEM-768 or X25519MLKEM768 for messages; hybrid key exchange in TLS 1.3 where the server offers it |
| 11.7.1 Full memory encryption | L3 | Application | A property of the platform |
| 11.7.2 Data minimisation in memory | L3 | Shared | Secret buffers are zeroized on drop (S4), request text is wiped in the C ABI; in Python, PHP, Node.js and Java a decrypted string stays in the runtime's memory until it is collected |

**V12 Secure Communication** (the library's own connections to databases, secrets stores and key services)

| Requirement | Level | Status | How |
| :--- | :--- | :--- | :--- |
| 12.1.1 Latest TLS versions | L1 | Library | TLS 1.3 only in production; TLS 1.2 is a named opt-out that writes a warning line |
| 12.1.2 Recommended cipher suites | L2 | Library | rustls defaults; the suites and groups offered are recorded in the inventory and checked by a test |
| 12.3.1 Encryption on every connection | L2 | Library | Production refuses connections without TLS and plain-HTTP secrets stores |
| 12.3.2 Certificates validated | L2 | Library | Server certificates are verified, against `<prefix>_CA_FILE` where set |
| 12.3.4 Trusted certificates internally | L2 | Shared | The application supplies its internal CA file |
| 12.1.4 Certificate revocation | L3 | Partial | PostgreSQL: the server certificate is checked against the revocation lists in `<prefix>_CRL_FILE` (from 0.1.0-beta.14). MySQL, MariaDB and the HTTP clients (OpenBao, Vault, AWS) are not: their clients offer no revocation list. Use short-lived server certificates for those |
| 12.3.5 Strong authentication between services | L3 | Shared | Credentials per part; short-lived credentials where the store offers them; TLS client certificates for PostgreSQL and MySQL (`<prefix>_CLIENT_CERT_FILE`, `<prefix>_CLIENT_KEY_FILE`, from 0.1.0-beta.13) |
| 12.1.3, 12.1.5, 12.2.1–12.2.2, 12.3.3 | L1–L3 | Application | The application's own services and endpoints |

**V13 Configuration**

| Requirement | Level | Status | How |
| :--- | :--- | :--- | :--- |
| 13.1.1 Communication needs documented | L2 | Library | Configuration guide: each connection, its variables and its TLS |
| 13.1.2, 13.1.3 Connection limits and resource management | L3 | Library | Pool size, timeouts and retries per connection, documented with defaults |
| 13.1.4 Critical secrets documented | L3 | Library | Each part's credentials and key references, documented per part |
| 13.2.2 Least privilege between components | L2 | Library | Separate database roles for runtime, provisioning, policy, erasure and audit (S9) |
| 13.3.1 Secrets management solution | L2 | Library | OpenBao or Vault, AWS Secrets Manager, AWS KMS |
| 13.3.2 Least privilege for secrets | L2 | Shared | One token per part, and readers need no signing key; the store's policy is the application's |
| 13.3.3 Cryptography in an isolated module | L3 | Shared | Key wrapping and checkpoint signing can run in AWS KMS or Vault Transit; field encryption runs in the process |
| 13.3.4 Secret rotation | L3 | Shared | Key rotation built in; database credentials rotate where the store issues dynamic ones |
| 13.4.2 Debug modes off in production | L2 | Library | No debug output; the production profile refuses the development secrets store |
| 13.2.1, 13.2.3–13.2.6, 13.4.1, 13.4.3–13.4.7 | L1–L3 | Application | Deployment and the application's own services |

**V14 Data Protection**

| Requirement | Level | Status | How |
| :--- | :--- | :--- | :--- |
| 14.1.1, 14.1.2 Data classified, protection per level | L2 | Shared | Each field policy records a classification, key and search mode; profiles set the algorithms; deciding the classification is the application's |
| 14.2.4 Controls for encryption, integrity and retention | L2 | Library | Field, file and message protection, rotation, and erasure |
| 14.2.7 Retention and deletion | L3 | Shared | Erasure of one person's Mode C data by destroying their key; other values are the application's to delete |
| 14.2.1–14.2.3, 14.2.5, 14.2.6, 14.2.8, 14.3 | L1–L3 | Application | Requests, caches and clients |

**V15 Secure Coding and Architecture**

| Requirement | Level | Status | How |
| :--- | :--- | :--- | :--- |
| 15.1.1 Remediation time frames for vulnerable components | L1 | Partly | Priority by severity ([Section 8.3](#83-support-and-remediation)); no fixed time frame, as a personal project |
| 15.1.2 SBOM | L2 | Library | CycloneDX SBOM for each crate and release |
| 15.1.3 Resource-demanding functions documented | L2 | Library | Size limits (Blueprint Section 9.9) and the performance page |
| 15.1.4, 15.1.5 Risky components and dangerous functionality | L3 | Library | `unsafe` code confined to two modules (Section 3.2); the components with C code are aws-lc and, where chosen, OpenSSL |
| 15.2.1 Components within remediation time | L1 | Library | Advisories checked on every change and weekly ([Section 8.1](#81-security-tooling)) |
| 15.2.2 Defences against resource exhaustion | L2 | Library | Size limits checked before parsing; bounded caches; timeouts |
| 15.2.3 Only required functionality in production | L2 | Library | Development-only stores and keys are refused in the production profile |
| 15.2.4 Dependencies from the expected repository | L3 | Library | Sources checked by cargo-deny; packages load a native library only if its SHA-256 matches |
| 15.3.3, 15.3.5 Allowed fields and strict types | L2 | Library | One strict parser: unknown keys and repeated names refused, types checked |
| 15.4.1–15.4.4 Concurrency | L3 | Library | Shared state behind locks; thread-safe providers; stress tests with many threads; ThreadSanitizer on C ABI changes |
| 15.3.1, 15.3.2, 15.3.4, 15.3.6, 15.3.7, 15.2.5 | L1–L3 | Application | The application's own data, requests and proxies |

**V16 Security Logging and Error Handling**

| Requirement | Level | Status | How |
| :--- | :--- | :--- | :--- |
| 16.1.1 Logging inventory | L2 | Library | Audit events and the documented warning lines (S11) |
| 16.2.1 Log metadata | L2 | Library | Audit events record actor, time, object and change |
| 16.2.4 Common log format | L2 | Library | JSON lines on standard error; audit events in tables |
| 16.2.5 Sensitive data in logs | L2 | Library | No key material or plaintext in errors or logs (S4) |
| 16.3.3, 16.3.4 Security events and control failures | L2 | Shared | Key and policy changes are audited; a failed verification or backend failure is returned with its reason; failure counts by reason and operation (`security_counts`, from 0.1.0-beta.13) for the application to export to its monitoring and alert on |
| 16.4.1 Log injection | L2 | Library | Lines are JSON-encoded; recorded names refuse control characters |
| 16.4.2 Logs protected from change | L2 | Library | Hash-chained audit log with signed checkpoints |
| 16.5.1 Generic error messages | L2 | Library | Uniform external errors (S2) |
| 16.5.2, 16.5.3 Secure operation when resources fail | L2 | Library | Fails closed (S7); an inventory record that cannot be written only warns |
| 16.5.4 Last-resort error handler | L3 | Library | No panics in library code; any unwinding is caught at the C ABI |
| 16.2.2, 16.2.3, 16.3.1, 16.3.2, 16.4.3 | L2 | Application | Authentication, authorisation, time sources and log shipping |

**V8 Authorization:** 8.3.2 (changes take effect at once) is Library from 0.1.0-beta.13: before every operation each engine reads the audit chain head and the erasure counter (`cache.key_change_check`, on by default) and drops the keys changed since, so a key revoked, a partner suspended, or a person erased through the library is refused by every engine from its next operation. Changes made by hand in SQL bypass the audit chain and are not seen; with the check off, a change waits for the key cache lifetime (`cache.key_ttl_seconds`, per label `cache.key_ttl_seconds_by_label`) or for `invalidate_keys`.

**V5 File Handling:** 5.1.1 and 5.2.1 (documented and enforced size limits) are met by the library for protected files (chunk and footer limits); the rest is the application's. **V1–V4, V6–V10 and V17** (encoding, validation, web front end, APIs, authentication, sessions, authorisation, tokens, OAuth, WebRTC) are the application's.

## 5. AI Agents and LLM Applications
Applications built on large language models and autonomous agents may call the library as a tool and may read its logs and errors. Mapping to the **OWASP Top 10 for LLM Applications (2025)**:

| Risk | Library-scope response |
| :--- | :--- |
| LLM02 Sensitive Information Disclosure | No key material or plaintext in errors, logs, or debug output (S4); decrypted values are returned only to the caller |
| LLM03 Supply Chain | Pinned dependencies with CI advisory, license, and source checks; CycloneDX SBOMs; conformance vectors; provenance on every policy fact |
| LLM05 Improper Output Handling | Library outputs are bytes or fixed encodings; hosts treat decrypted content as untrusted input |
| LLM06 Excessive Agency | An agent should hold only the runtime credential: it can protect and open data but cannot change keys, policy, or rotation, which require separate roles and are triggered manually (S9) |
| LLM10 Unbounded Consumption | Normative maximum sizes (Blueprint Section 9.9) for fields, stored values, signatures, names, wire envelopes and payloads, file chunks and footers, and policy packs, checked before decoding or cryptographic work; caches are bounded (at most 10,000 data subjects' keys per engine) |

An agent cannot weaken cryptography through configuration, because insecure options do not exist and policy changes require the policy-administration role.

## 6. Twelve-Factor Methodology at Library Scope
| Factor | Library-scope rule |
| :--- | :--- |
| I. Codebase | One repository per component (`spec`, `pqc-agility-rust`, and one per language package: Python, PHP, Node.js, Java); the Rust repository pins the specification by commit, and each package pins the Rust release it loads |
| II. Dependencies | Declared explicitly with committed lockfiles; the only external system dependency is an optional FIPS module |
| III. Config | Injected by the host (backend, profile, adapters). The library reads no hidden files; it reads only the environment variables the host's configuration names (database settings under `env_prefix`) and, in the language packages, the documented library path (`PQCA_LIBRARY`). Secrets come from the secrets-store adapter or the environment, never from configuration |
| IV. Backing services | Secrets stores, metadata stores, and audit logs are adapters selected by configuration |
| V. Build, release, run | Library releases ship the algorithm registry; policy data packs are versioned separately and imported at run time |
| VI. Processes | Stateless; caches (for example, keys under the key-cache lifetime) are bounded and disposable |
| VII. Port binding | Not applicable to the library; the optional sidecar service follows it |
| VIII. Concurrency | Providers are thread-safe (`Send + Sync`); no global locks |
| IX. Disposability | Fast startup (the capability check, and one inventory row written when an engine opens); no background threads (the daily inventory refresh runs within the next call after it is due); nothing to flush on shutdown except the host's own resources |
| X. Dev/prod parity | Same code paths everywhere; development keys live in a separate store; conformance vectors are identical in every environment |
| XI. Logs | Events go to injected interfaces (audit log, logger); the library prints nothing to standard output and writes only the documented warning lines to standard error (S11), for the host to collect |
| XII. Admin processes | Provisioning, rotation, erasure, and pack import are separate one-off operations with their own credentials |

## 7. Configuration Philosophy
Opinionated where security depends on it (denylist, verify-before-decrypt, key isolation, canonical encodings, classical algorithms only as components of post-quantum hybrids); configurable where organizations legitimately differ (policy profile, algorithm choice within the registry, key modes, storage binding, secrets store, crypto backend, validated-module requirement). Every configuration change made through provisioning methods records its own reason and is audited.

## 8. Testing Standards
* Known-answer tests from published sources (NIST, RFCs) for every primitive a provider implements.
* Conformance vectors for every byte format, run in each implementation's CI.
* Cross-provider tests: deterministic outputs match, keys are portable, and data protected by one backend opens with another.
* End-to-end tests for every protect/open flow, including tampering of every stored field and a check that nothing is decrypted after a failed verification.
* Behavioural database tests (smoke tests, grant checks, pack imports on fresh and upgrade paths, each repeated for idempotency).
* The adapter conformance suite (`conformance/adapters`) for every storage adapter, including concurrent-writer scenarios and a check that a faulty adapter fails it.
* A mutation check for critical guards (for example, removing verification must make the end-to-end tests fail).
* Coverage-guided fuzzing of every parser and decoder that handles untrusted bytes (wire envelopes, files, stored values and their text, policy packs, stored key material), with short runs on every change and longer runs weekly; size limits (Blueprint Section 9.9) are checked before any parsing.

### 8.1 Security Tooling
Each tool has one job and one place. CI runs are kept few (weekly where a push adds nothing); findings go to code scanning, which only maintainers can see. Tool versions are pinned and at least two weeks old.

| Tool | Job | Code | Where and when |
| :--- | :--- | :--- | :--- |
| cargo-deny, cargo-audit, cargo-cyclonedx | Advisories, licenses, sources; SBOM | Rust | CI on every change and weekly (`supply-chain`) |
| OSV-Scanner | Known vulnerabilities in lock files | Rust, Python, PHP, website (npm) | CI weekly; exceptions mirror `deny.toml` (`osv-scanner.toml`) |
| CodeQL | Data flow and injection in our own code | Rust, Python, GitHub Actions | CI weekly (Rust and Python repositories) |
| OpenSSF Scorecard | Repository practices | Repository | CI weekly (Rust repository) |
| zizmor; actionlint | Workflow security; workflow syntax | GitHub Actions | zizmor in CI on every change; actionlint locally before workflow changes |
| clippy; fuzzing; Miri, ThreadSanitizer, AddressSanitizer | Lints; parsers; memory safety | Rust | CI on every change; fuzz workflow; sanitizers locally on every C ABI change |
| GitHub secret scanning with push protection | Secrets in pushes and history | All | Always on (repository setting) |
| OWASP ZAP (DAST) | A running application, from outside | Sample applications | Locally when a sample application changes (the FastAPI customer-records sample so far); the library has no network interface of its own |

**Locally before each release** (containers, pinned images): Psalm taint analysis (PHP, which CodeQL does not cover), Bandit and pip-audit (Python), composer audit (PHP), Gitleaks and TruffleHog (git history), Opengrep (pattern rules; preferred to Semgrep for its LGPL license), and cargo-semver-checks (Rust API). Trivy, Grype, and Syft only if container images or further SBOMs are published.

**The release gate:** one script runs every local suite in a fixed order on the commits to be released (clean and pushed trees, format, Clippy, `unsafe` placement, workspace tests, the C library's versioned name, the schema suites, both stores, the C ABI against the database, sanitizers, and each package against a fresh database), then checks that CI, supply-chain and fuzzing passed on the Rust commit and runs the macOS workflow on it. It judges each step by its exit code and by failure markers in its log, as some suites print a failed test and still exit 0, and keeps one log per step with a summary as the release's evidence.

### 8.2 Lessons and Practices
From the project's own security review (2026-12). Each practice exists because something was missed without it.

**Development**
* One strict parser for all untrusted text: unknown keys and a name repeated within one object are refused, for requests, envelopes, stored values, and policy packs alike.
* Bind what a check depends on, not only a name for it: if an identifier stands for a key or a state, decide what happens when the thing behind it is swapped.
* Error reasons are part of the design: input errors, outages, and conflicts get different reasons; messages never repeat caller values that are not known names.
* Bindings stay in step through one list of malformed inputs per operation, run in every language.
* Secure defaults in production, with a named opt-out (for example TLS 1.3 only, as only TLS 1.3 has the post-quantum key exchange), and tests that check what is negotiated on the wire, not only the configuration.
* Examples show safe handling of secrets in the caller's language, since copies left by the application are outside the library's control.

**Testing and review**
* Every negative test has a positive control in the same run (the good server connects, the unchanged value opens, the key is found while held); a case whose setup fails is inconclusive, never a pass.
* Builds and setup steps fail loudly; waits have time limits; tool versions go into the evidence; evidence file names are unique per product and case.
* Tools are pinned by digest or checksum and at least two weeks old; text in tool output is data, not instructions.
* Timing checks run on an otherwise idle machine.

**Design, from the beta.12 and beta.13 fixes**
* Each part loads only the keys its operations need: a reader no signing key, a writer no decapsulation key, and the same for messages within one organization.
* Rows that other roles can write are parsed defensively: one that does not parse is left out and counted, in a warning line and in the result, and never stops the work or hides an older valid row.
* Caches are bounded, and expired entries are removed in bulk rather than on every insert.
* Work that must repeat while a process runs (such as the inventory refresh) runs within an ordinary call when due, with no background thread, and tolerates a clock set back.

**Design, from the beta.14 reviews**
* A missing value never widens a call. Where leaving a parameter out would mean "every hold", "every label" or "the subject-wide rule", the language packages give that meaning its own method and refuse a missing or empty value in the narrow one; a call written for an earlier signature fails rather than running with another meaning. The same holds for an optional input that weakens a check, such as the saved report of a verification.
* A role may update only the columns the library changes (column-level grants), so evidence such as where a chain began or who placed a hold stays as written; verification then checks what grants cannot, such as a record and its event agreeing.
* Docs say what a check does not show as plainly as what it shows, for example events appended with write access until signed checkpoints exist.
* MariaDB's `INSERT … ON DUPLICATE KEY UPDATE` needs UPDATE on every inserted column: with column-level grants, create a row with a plain INSERT and treat a duplicate key as "already there".

**Fixing**
* A regression test comes first and is shown to fail without the fix.
* A fix that would change a published API gets its own plan.
* Changes to the engine or the stores run the database suites (PostgreSQL, MySQL, MariaDB, and the Python and PHP bindings) before they are pushed.
* Security fixes are disclosed with the release that contains them.
* After the fixes, the red team checks them again before the release.

### 8.3 Support and Remediation
A personal open-source project: these are aims, not guarantees, and there is no paid support.
* Before 1.0, the latest beta receives fixes; each release says what to check when updating.
* Vulnerable dependencies: advisories are checked on every change and weekly ([Section 8.1](#81-security-tooling)). An advisory that affects the library is fixed with a priority set by its severity: a critical or high one before other work, in a release of its own if needed; medium and low ones with the next planned release. No fixed time frame is promised. An advisory that does not affect the library is recorded with its reason (`deny.toml`, mirrored in `osv-scanner.toml`).
* Reported vulnerabilities follow each repository's `SECURITY.md`: acknowledged, normally within seven days; fixed privately; disclosed with the release that contains the fix.
* Releases are fewer and larger, so each gets a full review; a security fix can be released on its own.

## 9. Gaps
Tracked in the [project status and roadmap](project-status.md):
* Signed policy data packs and signed library releases.
* DAST against the sample applications.
* ASVS 12.1.4: no certificate revocation lists for the MySQL, MariaDB and HTTP connections (their clients offer none; PostgreSQL has `<prefix>_CRL_FILE`); short-lived server certificates are the mitigation.
* Java package (pre-release), against Section 6: handles a program never closes are closed by a `java.lang.ref.Cleaner`, which runs on one JVM daemon thread (IX: the library starts no other threads); on Windows the packaged native library is extracted once per version to the user's temporary folder and reused, as a loaded DLL cannot be deleted (VI).
