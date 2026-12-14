# From Classical Authenticated Encryption to Post-Quantum Cryptographic Agility: A Reference Architecture & Polyglot Library Blueprint (v8.1)

---

## 1. Executive Summary & Evolution of the Pattern

In distributed commerce and regulated data exchange—such as transaction workflows between a **Payment Gateway and a Merchant**—**two-step Authenticated Encryption (`Encrypt-then-Sign` / `Encrypt-then-MAC`)** using **strictly separated encryption and signature key pairs** has long served as the gold standard for confidentiality, integrity, and non-repudiation.

Today, organizations face a structural shift: **NIST IR 8547 (October 2026)** (*Transition to Post-Quantum Cryptography Standards*), **Executive Order 14412**, **OMB Memorandum M-26-15**, **India's Reserve Bank of India (RBI) Q-SAFE / SETU framework (December 2026)**, and **European Union** mandates (**Coordinated PQC Roadmap**, **GDPR Art. 32**, **DORA**, **NIS2**, **Cyber Resilience Act**) establish concrete deadlines for cryptographic inventories (CBOM) and migrating away from quantum-vulnerable public-key algorithms (`RSA`, `ECDSA`, `EdDSA`, `DH`, `ECDH`) to protect sensitive data against both immediate breaches and **Harvest Now, Decrypt Later (HNDL)** attacks.

In practice, development and operations teams frequently resist sweeping architectural overhauls—and rightly so when modernization is framed as an all-or-nothing rewrite. Enterprise architects evaluate modernization strategies across multiple dimensions—such as **Domain-Driven Design (DDD)**, **service-oriented or event-driven architectures**, **modularization**, **operational risk reduction**, and **measurable business outcomes**—rather than defaulting to a single architectural style. Organizations need a practical, incremental mechanism to eliminate PQC and data-exposure risks from their **enterprise risk register** *today*, without destabilizing existing core workflows or delaying multi-year modernization programs.

This blueprint defines a **topology-agnostic (Monoliths, Modular Monoliths, Microservices & B2B Gateways), 100% algorithm-agnostic, vendor-agnostic, PQC-ready security architecture** and **reusable polyglot library design** built for seamless adoption from startups and non-profits to regulated global enterprises.

---

## 2. Core Architectural Principles

1. **Topology Agnosticism (Monoliths, Modular Monoliths & Microservices):**
   * Operates identically inside a single monolithic application, a modular monolith, a multi-tenant SaaS microservice (`org_id` scoped), or a B2B gateway exchange—allowing teams to mitigate PQC and data-exposure risks immediately while pacing broader modernization according to business priorities.
2. **Complete Algorithm, Encoding & Mode Agnosticism:**
   * Business logic never hardcodes ciphers, KEMs, signature schemes, hash functions, or encodings (`HEX` vs. `BASE64`). New algorithms (`ML-KEM-768/1024`, `ML-DSA-65/87`, `SLH-DSA`, `HQC-KEM`, `HMAC-SHA256/384/512`) are registered dynamically and driven by metadata.
3. **Opinionated Policy Guardrails (Agility Without Downgrade):**
   * Cryptographic agility must never allow insecure defaults or algorithm-downgrade attacks. Incoming payloads carry *only* key reference identifiers (`org_id`, `key_label`, `key_version`)—never trusted algorithm headers. The library resolves authoritative algorithm policies exclusively from the metadata store and enforces a hard denylist against broken or disallowed primitives (`none`, `MD5`, `SHA-1`, `DES`, `3DES`, `RC4`, `AES-ECB`, or static IV reuse on stream/counter ciphers).
4. **Strict Cryptographic Separation of Duties & Protection Against Insider / Ops Exposure:**
   * **Encryption / KEM Keys** are isolated from **Signature / Authentication Keys**.
   * **Digital Signature Keys (`*_ds`)** and **Blind-Index Keys (`*_bi`)** use **separate, independent key material**, eliminating cross-protocol key reuse and enabling independent rotation schedules.
   * **Application-Layer Cryptography vs. Infrastructure TDE:** Database administrators (DBAs) and database operations teams routinely query production databases through SQL consoles, diagnostic tools, and backup pipelines. Encrypting sensitive fields at the application layer ensures DB operations personnel see only opaque ciphertext—while **authorized end-users view decrypted plaintext strictly through RBAC-controlled application UIs and APIs**.
5. **Two-Step `Encrypt-then-Sign` / `Encrypt-then-MAC`:**
   * Sensitive database fields, streaming files, B2B payloads, and real-time wire messages (`WebSockets`, `WebTransport`, `Webhooks`) are encrypted first, then authenticated. Signature/MAC verification *always* precedes decryption.
6. **Reusable Wrapper Library (Monolithic Native & Polyglot Rust FFI):**
   * Organizations can deploy the reusable wrapper library either as a **monolithic native implementation** in a single programming language (leveraging OS-installed C/C++ cryptographic libraries such as OpenSSL, libsodium, or `liboqs` where appropriate) or as a **polyglot library backed by a shared Rust cryptographic core and Rust FFI** consumed natively across **Node.js/TypeScript, .NET 9, Java, Python, and PHP** (Section 6.2).

---

## 3. Global Compliance, Budget-Tiered Zero Trust & CBOM Governance

### 3.1 Regulatory & Standards Alignment (US NIST, India RBI, EU & Global)

| Jurisdiction / Standard | CBOM & Cryptographic Inventory Deadlines | PQC Migration & Disallowance Deadlines | Architectural Enforcement |
| :--- | :--- | :--- | :--- |
| **United States — NIST IR 8547 (Oct 2026)**, **EO 14412 (June 2026)**, **OMB M-26-15 (June 2026)** | • **Oct 2026:** Initial agency PQC migration plans.<br>• **~Mar 2027 (270 days post-EO 14412):** Minimum CBOM elements published by CISA/NIST.<br>• **Through 2027:** Cryptographic inventory & CBOM population across systems. | • **Jan 2, 2030:** Mandatory TLS 1.3 support.<br>• **Dec 31, 2030:** PQC key establishment (`ML-KEM`) for High Value Assets / High Impact Systems.<br>• **Dec 31, 2031:** PQC digital signatures (`ML-DSA` / `SLH-DSA`) for High Value Assets.<br>• **After 2030 / 2035:** Classical RSA/ECC/EdDSA **deprecated after 2030** and **disallowed after 2035**. | Native `ML-KEM-768` (Cat 3 default), `ML-KEM-1024` (Cat 5), `ML-DSA-65/87`, `SLH-DSA`, `AES-256` (Cat 5), and `SHA-384/512`; lifecycle state `verify_decrypt_only` maps directly to NIST SP 800-131A *"Legacy use"*. |
| **India — RBI Q-SAFE / SETU Framework (Dec 2026)** & **CERT-In BOM Guidelines** | • **July 2025 (CERT-In):** BOM guidelines formally define Cryptographic BOM (CBOM) structures.<br>• **Dec 2027 (RBI Q-SAFE Milestone 1):** Foundational PQC governance, cryptographic inventory/CBOM baseline of critical banking systems, and vendor PQC disclosures (FY 2027–28). | • **Dec 2028:** High-priority banking and payment systems transition to PQC.<br>• **Dec 2029:** Full PQC transition proposed under the RBI Q-SAFE / SETU roadmap for RBI-regulated financial institutions. | Separation of TDE (KMS) vs. application keys (Vault/HSM); dual-control audit trails (`created_by`, `last_updated_by`); non-repudiable `*_ds` signatures; live CBOM export. |
| **European Union — Coordinated PQC Roadmap (June 2025)**, **DORA**, **NIS2** & **CRA** | • **Dec 31, 2026 (Milestone 1):** Initial national transition plans, cryptographic dependency mapping, and standardized **CBOM** inventories. | • **Dec 11, 2027:** EU Cyber Resilience Act (CRA) main obligations take effect.<br>• **Dec 31, 2030:** PQC migration completed for high-risk use cases (critical infrastructure, DORA financial entities, HNDL-sensitive data).<br>• **Dec 31, 2035:** Medium-risk systems transition completed. | Per-message IV `AES-256-CTR` + `HMAC-SHA256/384/512` blind indexes; zero-downtime key rotation via read replicas without locking production tables. |
| **UK (NCSC)**, **Singapore (MAS / CSA)** & **G7 Cyber Expert Group** | • **2028 (UK NCSC):** Complete cryptographic discovery & inventory.<br>• **G7 CEG / MAS:** Coordinated financial-sector inventory & vendor readiness. | • **2028 (Singapore CSA):** PQC procurement requirements for Critical Information Infrastructure.<br>• **2030–2031 (Singapore MAS / CSA):** Critical financial institutions & CII PQC migration completion.<br>• **2031 / 2035 (UK NCSC):** High-priority migration by 2031; full PQC transition by 2035. | Topology- and vendor-agnostic key store adapters supporting multi-region compliance profiles. |

### 3.2 Budget-Tiered Zero Trust, On-Demand API Exposure & Data in Transit
Zero Trust maturity varies across organizations based on infrastructure budget and operational complexity—many monoliths and lean startups do not operate Kubernetes with an mTLS service mesh:

* **Tier 1 — End-to-End Transport Baseline (All Budgets & Multi-Cloud / On-Premises):**
  * Enforce **TLS 1.3** across CDNs, edge proxies, load balancers (**AWS CloudFront/ALB/NLB/API Gateway, Azure Front Door/Application Gateway, Google Cloud Load Balancing, Cloudflare, Nginx/Envoy**), and database connections (`require_secure_transport=ON` in MySQL, `sslmode=verify-full` in PostgreSQL).
  * Enable **hybrid PQC TLS 1.3 key exchange (`X25519MLKEM768`)** at edge terminators to mitigate HNDL network capture, and enforce TLS re-encryption between load balancers and backend application hosts rather than terminating to plaintext HTTP.
* **Tier 2 — Service Mesh & Workload Identity (Kubernetes / High-Budget Zero Trust):**
  * Where infrastructure budget supports service meshes (Istio, Linkerd, Consul) or SPIFFE/SPIRE, enforce **mutual TLS (mTLS)** across internal service-to-service hops.
* **Application-Layer Decryption, RBAC & On-Demand UI Fetching (Avoiding Security Through Obscurity):**
  * Even when end-to-end TLS 1.3 is enforced across every network hop, transport encryption only protects bytes *on the wire*. Decrypting sensitive fields strictly inside the application layer for **RBAC-authorized requests** and returning plaintext over HTTPS closes the gap between storage security and user delivery.
  * **On-Demand Sensitive Field Pattern (SPAs & Ajax):** Rather than relying on UI masking ("security through obscurity") or eagerly returning high-sensitivity fields in bulk page-load payloads, applications should omit or redact sensitive attributes by default and expose a **dedicated, RBAC-gated API endpoint** (called on demand by an SPA or via Ajax in server-rendered apps) that decrypts and returns the specific field over HTTPS only when explicitly requested by an authorized user.
  * **Optional Two-Way Wire Authenticated Encryption:** In addition to application-layer encryption at rest, regulated B2B gateways and high-assurance environments (where mTLS/service meshes are absent or insufficient) can layer **two-way payload-level `Encrypt-then-Sign`** directly on top of TLS 1.3—acting as a compensating Zero Trust control across unmeshed internal hops and intermediaries.

### 3.3 Current-State CBOM Discovery vs. Target-State Runtime CBOM
Achieving full cryptographic visibility requires both **discovering legacy cryptography in existing codebases** and **maintaining a live runtime inventory when adopting this optional blueprint**:

1. **Current-State Discovery (Scanning Existing Applications & Containers):**
   * **PQCA CBOMkit** (originally developed by IBM and maintained under the Linux Foundation's Post-Quantum Cryptography Alliance): Performs AST analysis for **Java** (JCA/Bouncy Castle), **Python** (`pyca/cryptography`), **Go** (`crypto/*`), and **C#** (`System.Security.Cryptography`), while **CBOMkit-theia** scans Docker/OCI container images, certificates, and filesystems.
   * **Complementary Polyglot Scanners:** For languages outside CBOMkit's AST coverage (**JavaScript/TypeScript, Rust, C/C++, PHP, Ruby**), teams combine **OWASP `cdxgen`** (SBOM + CBOM with strong Node.js/TS and keystore support), **Cryptarium** (Go + Tree-sitter multi-language scanner), **`qelens`** (Rust + Tree-sitter emitting `file:line` CycloneDX 1.6 evidence), **`qScan`**, **Mondoo `xgrep`** (separating production vs. test crypto), and **Cryptagion** (AST + live TLS probing), consolidating outputs via `cyclonedx merge`.
   * **Cloud Posture Auditing:** Cloud-native posture services such as **AWS Config**, **Azure Policy**, and **GCP Security Command Center** audit KMS key rotation and TLS 1.3 PQC cipher policies.
2. **Target-State Runtime CBOM (Optional Architectural Adoption):**
   * When organizations choose to adopt this optional blueprint and migrate sensitive operations onto its **Cryptographic Metadata Store**, the created metadata tables themselves serve as a continuously accurate, real-time **CycloneDX 1.6+ CBOM**—eliminating static-analysis blind spots and dynamic configuration drift.

---

## 4. Cryptographic Metadata Store & Physical Data Model

### 4.1 Application-Layer Primary Key Generation (`UUIDv7` & `UUIDv8` in `CHAR(36)`)
Although modern databases such as **PostgreSQL 18+** offer native `uuidv7()`, generating `UUIDv7` or `UUIDv8` identifiers **inside the application / microservice layer** prior to executing `INSERT` queries provides decisive architectural and operational advantages:

1. **Zero Database Roundtrips:** The application knows the primary key in memory before executing an `INSERT`, eliminating `RETURNING id` clauses or secondary `SELECT` queries.
2. **Simplified Parent-Child & Bulk Inserts:** When persisting an aggregate (e.g., an `Order` and 50 child items), the application generates the parent UUID in memory, assigns it as the foreign key across all child rows, and executes a single bulk insert within one transaction.
3. **Native Outbox & Event-Driven Support:** Services construct domain/integration events, write both the entity and Outbox record to the database, and publish to message brokers using the exact same ID without waiting for database round-trips.
4. **Built-In Idempotency & Safe Retries:** On network timeout, the caller already holds the generated UUID and can safely retry the `INSERT` (`ON CONFLICT DO NOTHING` / `INSERT IGNORE`) without creating duplicate records.
5. **Offloaded CPU & Horizontal Scalability:** Cryptographically secure random number generation (CSPRNG) and sub-millisecond monotonic counters run on stateless, horizontally scalable application nodes rather than consuming primary database CPU.
6. **Database Agnosticism & Portability:** Keeps schemas portable across MySQL 8.x, MariaDB, and PostgreSQL versions without relying on vendor-specific functions or slow user-defined functions (UDFs).
7. **True Event Creation Timestamps:** The embedded timestamp reflects when the business event actually occurred in the application rather than when a queued database transaction committed.

* **Operational Guardrails:** Enforce strict **NTP synchronization** across application nodes against clock skew; use RFC 9562-compliant per-process **monotonic counters** to prevent intra-millisecond collisions; and optionally configure a database `DEFAULT` fallback for manual/ETL SQL scripts.
* **Storage Format (`CHAR(36)`):** Stored as human-readable `CHAR(36)` across all databases to prioritize developer readability, log triage, and operational debugging while preserving sequential B-tree insert locality.
* **`UUIDv7` vs. `UUIDv8` Selection:**
  * **`UUIDv7`:** Standard 48-bit millisecond timestamp + randomness for general entities.
  * **`UUIDv8`:** Custom 122-bit layout tailored per application data model for ultra-high-throughput multi-tenant systems, combining:
    1. **Microsecond / sub-millisecond timestamp** (high-frequency ordering)
    2. **Tenant ID (`org_id`) & Application/Service ID** (enabling shard routing and tenant-key resolution directly from the PK)
    3. **Node/Worker ID + Monotonic Sequence Counter** (guaranteeing zero collisions within the same microsecond across distributed workers)

### 4.2 Cryptographic Metadata Store Design (Two-Table Isolation)
Encryption/KEM keys and signature/blind-index keys are maintained in two separate metadata tables—supporting both **shared application-scope keys (`org_id IS NULL`)** and **tenant-dedicated keys (`org_id = <tenant_uuid>`, generated via `UUIDv7`/`UUIDv8` or the adopting application's chosen identifier convention)**, plus `metadata_schema_version` and `algorithm_metadata_json` for backward-compatible future schema evolution:

* **Application-Layer Uniqueness Guardrail (`org_id IS NULL`):** Because SQL engines such as MySQL treat `NULL` values as distinct inside composite `UNIQUE` indexes (`(org_id, key_label, key_version)`), the key provisioning workflow explicitly validates in the application layer that no duplicate `(key_label, key_version)` already exists where `org_id IS NULL` prior to inserting a new shared application-scope key version.

1. **Encryption & KEM Metadata Table (`encryption_key_metadata` / `message_encryption_keys`):**
   * Stores `key_label`, `key_version`, `org_id`, `metadata_schema_version`, `key_storage_location_options` (`database_table`, `database_server`, `application_server`, `self_hosted_key_vault`, `third_party_hosted_managed_key_vault`, `third_party_hosted_key_vault_with_self_managed_keys`), `encryption_algorithm` (`AES-256-CTR`, `AES-256-GCM`, `CHACHA20-POLY1305`), `kem_mode` (`none`, `pure_pqc`, `hybrid_pqc`), `kem_algorithm` (`ML-KEM-768`, `ML-KEM-1024`, `X25519MLKEM768`, `HQC-KEM`), `output_encoding` (`BASE64` | `HEX`), `iv_usage_definition_scope` (`per_message` default, `per_tenant`, `per_entity`), Vault/KMS references (`*_kms_provided_ref`), `algorithm_metadata_json`, audit fields, and lifecycle `is_active_status` (`active`, `verify_decrypt_only`, `compromised_revoked`, `disabled`).
2. **Signature & Blind-Index Metadata Table (`signature_auth_key_metadata` / `message_digital_signature_keys`):**
   * **Ciphertext Signature / MAC Config (`*_ds`):** `ds_algorithm` (`ED25519`, `RSA-4096`, `ML-DSA-65`, `ML-DSA-87`, `SLH-DSA`, `HYBRID-ED25519-MLDSA65`, `HMAC-SHA256/384/512`), `pqc_mode`, `ds_output_encoding` (`BASE64` | `HEX`), and dedicated asymmetric/symmetric key references (`private_key_rel_kms_provided_ref`, `public_key_kms_provided_ref`, `ds_hmac_secret_key_kms_ref`).
   * **Dedicated Blind-Index Config (`*_bi` — Separate Key Material):** `blind_index_algorithm` (`HMAC-SHA256`, `HMAC-SHA384`, `HMAC-SHA512`, `KMAC256`), `bi_output_encoding` (`BASE64` | `HEX`), and dedicated `bi_hmac_secret_key` / `bi_hmac_secret_key_kms_ref`.

*(See Appendix A for the complete, production-ready SQL DDL.)*

### 4.3 Application Data Table Column Pattern & Sizing Reference
Only **sensitive fields** receive cryptographic columns; non-sensitive fields remain standard plaintext types:

| Column Role | Naming Pattern | Data Type & Collation | B-Tree Indexed? | Sizing, Encoding & PQC Notes |
| :--- | :--- | :--- | :--- | :--- |
| **Ciphertext** | `<field>` | `TEXT CHARACTER SET ascii COLLATE ascii_bin` | No | Stores **IV + Ciphertext** when block cipher modes (e.g., `AES-256-CTR`) are used, or **Ciphertext** directly in non-IV / self-contained envelope scenarios. `ascii_bin` preserves exact Base64/Hex bytes. |
| **Ciphertext Signature** | `<field>_ds` | `TEXT CHARACTER SET ascii COLLATE ascii_bin` | **No** | Accommodates `HMAC-SHA256/384/512`, `Ed25519` (88 chars), `ML-DSA-65` (~4,412 chars Base64 / ~6,618 chars Hex), and `ML-DSA-87` (~6,172 chars Base64) without hitting MySQL (3,072B) or Postgres (2,704B) index limits. |
| **Blind Index** | `<field>_bi` | `VARCHAR(100)` or `VARCHAR(150)` with `ascii_bin` | **Yes** | • **`HMAC-SHA256`:** 44 chars (`BASE64`) / 64 chars (`HEX`) -> `VARCHAR(100)`<br>• **`HMAC-SHA384`:** 64 chars (`BASE64`) / 96 chars (`HEX`) -> `VARCHAR(100)`<br>• **`HMAC-SHA512`:** 88 chars (`BASE64`) -> `VARCHAR(100)`; **128 chars (`HEX`) -> `VARCHAR(150)`** |
| **Key Binding** | `org_id`, `key_label`, `key_version` | `CHAR(36)` / `VARCHAR(200)` / `INT` | Yes (composite) | Resolves the exact encryption, signature, and blind-index key versions for the row. |

---

## 5. Cryptographic Workflows Across Channels

### 5.1 Pure PQC (`ML-KEM-768` / `ML-KEM-1024`) & Hybrid KEM Envelope Flow
When `kem_mode` is `pure_pqc` (`ML-KEM-768` or `ML-KEM-1024`, FIPS 203) or `hybrid_pqc` (`X25519MLKEM768`, SP 800-56C / SP 800-227):

1. **Encapsulate:** Using `public_key`, encapsulate a fresh 32-byte shared secret (`DEK`) and `kem_ciphertext` (1,088 bytes for `ML-KEM-768`; 1,568 bytes for `ML-KEM-1024`). *(For high-throughput DB writes, an epoch DEK may be encapsulated once per key rotation/epoch and cached in Rust memory, or encapsulated per record/file/transaction for maximum forward secrecy.)*
2. **Encrypt:** Encrypt the payload with `AES-256-CTR` (or `ChaCha20-Poly1305`) using the `DEK` and a fresh per-message `IV`.
3. **Authenticate (`Encrypt-then-Sign`):** Sign `kem_ciphertext || IV || Ciphertext || Context` using `ds_algorithm` (`ML-DSA-65`, `ML-DSA-87`, `Ed25519`, or `HMAC-SHA512`).
4. **Verify & Decapsulate:** Verify `*_ds` first; if valid, decapsulate `kem_ciphertext` with `private_key` to recover the `DEK` and decrypt.

### 5.2 Database Field Protection (`Encrypt-then-Sign` / `Encrypt-then-MAC`)
1. **Encrypt:** Generate a fresh random IV (`iv_usage_definition_scope = 'per_message'`) and encrypt sensitive plaintext using `encryption_algorithm`. Encode per `output_encoding`.
2. **Sign (`*_ds`):**
   `SigInput = "DB_FIELD:v1:" || org_id || key_label || key_version || table || column || EncryptedPayload`
   Sign `SigInput` using `ds_algorithm` with its dedicated `*_ds` key.
3. **Blind Index (`*_bi`, for searchable fields):**
   `BIInput = "BLIND_INDEX:v1:" || org_id || key_label || key_version || table || column || normalize(plaintext)`
   Compute the deterministic MAC using `blind_index_algorithm` (`HMAC-SHA256`, `HMAC-SHA384`, `HMAC-SHA512`, `KMAC256`) with its **separate** `bi_hmac_secret_key`.
4. **Verify-First Read Flow:** Always verify `<field>_ds` against `SigInput` **before** decrypting `<field>`.

### 5.3 Constant-Memory Streaming File Protection (`Encrypt-then-Sign` / `Encrypt-then-MAC`)
For documents, media, and large binary objects stored on object storage (**AWS S3, Azure Blob, Google Cloud Storage, MinIO**) or SAN/NAS, files are never buffered wholly into memory during upload, download, or verification:

1. **File Header (`FileCryptoHeader`):** Format magic/version, `org_id`, `key_label`, `key_version`, optional `kem_ciphertext`, 16-byte random base `IV`, chunk size (e.g., 64 KB–1 MB), and algorithm identifiers.
2. **Step 1 — Constant-Memory Chunk Encryption:** Read plaintext in fixed chunks (`C_0, C_1, ..., C_n`), encrypt each chunk via counter block offsets (`base_iv + block_offset` in `AES-256-CTR`), and stream ciphertext directly to storage.
3. **Step 2 — Incremental Authentication:** Feed `FileCryptoHeader` and each ciphertext chunk (`E_0, E_1, ..., E_n`) incrementally into a streaming cryptographic digest (`SHA-512` / `SHA-384` / `SHA-256` for asymmetric `ML-DSA` / `Ed25519` / `RSA` signing, or streaming `HMAC-SHA512` for symmetric MAC) and persist the final signature/MAC in a `FileCryptoFooter` or companion DB column (`file_ds`).
4. **Constant-Memory Verification-First Download & Object Storage Offload:**
   * **Whole-File Streaming Verification:** As encrypted chunks stream from storage through a fixed I/O buffer, the verifier updates its incremental digest state in constant memory (`O(1)` RAM), finalizes at EOF, and performs a **constant-time MAC comparison** or **asymmetric signature verification over the finalized digest** against `file_ds` before releasing the verified stream.
   * **Progressive Chunked Verification (Merkle / Per-Chunk MAC):** When clients must consume or play chunks *before* reaching EOF, the file trailer stores per-chunk MAC tags (or a compact Merkle tree root signed by `*_ds`), allowing each 64 KB chunk to be verified in constant memory before releasing a single decrypted byte of that chunk.
   * **Object Storage Native / Serverless Verification:** Cloud object stores natively verify transport/storage checksums (`SHA-256` / `CRC32C`), while full `Encrypt-then-Sign` verification can also be offloaded to storage-adjacent compute (such as **AWS S3 Object Lambda**, **Azure Functions**, or **Cloud Run** streaming workers) so tampered objects are rejected before egressing to downstream clients.

### 5.4 B2B Gateways, WebSockets, WebTransport & Webhooks (`WireCryptoEnvelope`)
Extending the classic Payment Gateway <-> Merchant two-step `Encrypt-then-Sign` model to modern real-time and event-driven APIs atop RBAC-secured HTTPS / TLS 1.3:

| Channel | Transport Layer & Representative Stacks | Application-Layer `WireCryptoEnvelope` | Replay, Ordering & Context Binding |
| :--- | :--- | :--- | :--- |
| **B2B / Payment APIs** | HTTPS (TLS 1.3) + mTLS | Asymmetric KEM (`ML-KEM-768/1024`) + `AES-256-CTR` encrypted with recipient's public key, signed (`*_ds`) with sender's `ML-DSA-65` private key. | Binds `sender_org_id`, `receiver_org_id`, `idempotency_key` (`UUIDv7/v8`), and `timestamp_epoch_ms` into `SigInput`. |
| **WebSockets** (`wss://`) | TLS 1.3 + RBAC on HTTP `Upgrade` *(e.g., Socket.IO in Node.js, SignalR in .NET)* | Wraps sensitive frames with `org_id`, `key_label`, `key_version`, `IV`, `ciphertext`, and `*_ds`. | Binds `session_id` + monotonic `frame_seq` + `timestamp_epoch_ms` into `SigInput` to block frame replay or cross-session injection. |
| **WebTransport** (`https://` HTTP/3 QUIC) | QUIC / TLS 1.3 multi-stream & datagrams *(e.g., Envoy proxy, Rust `wtransport` / `quinn` gateways)* | Signs & encrypts per-stream message or unreliable datagram using the same `WireCryptoEnvelope`. | Binds `session_id` + `stream_id` + `datagram_seq` + `timestamp_epoch_ms` into `SigInput` (essential for out-of-order QUIC datagrams). |
| **Webhooks** (Inbound & Outbound HTTP POST) | TLS 1.3 + mTLS (where supported) | Encrypts sensitive payload fields (or full body) and signs canonical payload (`X-Signature-DS`, `X-Key-Label`, `X-Key-Version`, `X-Org-Id`). | Binds `X-Webhook-Id` (`UUIDv7`/`UUIDv8`) + `X-Timestamp` into `SigInput`; rejects timestamps outside a strict window (e.g., +/- 5 min) and deduplicates `webhook_id`. |

---

## 6. Storage Binding Patterns & Polyglot Rust Core

### 6.1 Inline vs. Sidecar Storage Adapters (`IStorageBindingAdapter`)
Both **greenfield** and **brownfield** applications select between two storage patterns based on enterprise governance, DBA policies, and modernization timelines:

* **Pattern A — Inline Column Binding (`InlineColumnBindingAdapter`):** `<field>`, `<field>_ds`, `<field>_bi`, `key_label`, and `key_version` reside directly on the primary domain table for single-query atomic reads/writes.
* **Pattern B — Sidecar Envelope Binding (`SidecarEnvelopeBindingAdapter`):** Primary tables remain structurally unchanged (or store only compact ciphertext), while `<field>_ds`, `<field>_bi`, `key_label`, and `key_version` reside in a standardized `crypto_envelopes` table keyed by `(service, table, record_pk, column)`. Ideal for **legacy monoliths** with rigid schemas or **enterprises** standardizing on a uniform security envelope across all applications.

### 6.2 Reusable Library Deployment Architectures (Single-Language Native & Polyglot Rust FFI)
The wrapper library exposes a uniform, algorithm-agnostic interface contract (`ICryptoAgilityEngine`, `ISecretKeyStore`, `IKeyMetadataRepository`, `IStorageBindingAdapter`) and supports two deployment architectures:

1. **Monolithic Single-Language Native Implementation:**
   * Teams standardized on a single language runtime can implement the interface contract directly in that language, delegating low-level primitives to vetted OS-installed C/C++ cryptographic libraries (e.g., OpenSSL 3.x with `oqsprovider`, libsodium, or `liboqs`).
2. **Polyglot Shared Rust Core (`crypto-agility-core`) + FFI Bindings:**
   * For multi-language organizations (**Node.js/TypeScript, .NET 9, Java, Python, PHP**), all cryptographic primitives, policy guardrails, `HEX`/`BASE64` codecs, `UUIDv7`/`UUIDv8` generators, CBOM JSON exporters, and lock-free key caches (`DashMap`/`ArcSwap` with Rayon worker offloading) live in a single memory-safe **Rust core**, exposed via native bindings (`napi-rs`, `.NET P/Invoke`, `JNI / Panama FFM`, `PyO3`, `PHP FFI`).

---

## 7. Zero-Downtime Key Rotation & Blue/Green Cutover
1. **Provision `vN+1`:** Insert `key_version = N+1` in both metadata tables (`is_active_status = 'active'`), transitioning algorithms (e.g., `AES-256-CTR` -> `ML-KEM-1024 + AES-256-CTR`, `ED25519` -> `ML-DSA-65`, `HMAC-SHA256` -> `HMAC-SHA512`) or encodings (`HEX` <-> `BASE64`). Set `vN` to `verify_decrypt_only`.
2. **Live Dual-Version Operation:** New inserts use `vN+1`; reads verify and decrypt according to each row's stored `key_version`; blind-index queries match across all `active` and `verify_decrypt_only` versions (`WHERE <field>_bi IN (:bi_vN, :bi_vN1)`).
3. **Replica-to-Target Re-Encryption:** Background workers read batches from a production read replica (`WHERE key_label = ? AND key_version < N+1`), verify & decrypt with `vN`, re-encrypt, re-sign, and recompute `*_bi` with `vN+1`, and write to the target schema. Once CDC deltas catch up and traffic cuts over, `vN` is marked `disabled`.

---

## 8. Standards & Reference Bibliography
* **NIST IR 8547 (October 2026):** *Transition to Post-Quantum Cryptography Standards* — https://doi.org/10.6028/NIST.IR.8547
* **NIST FIPS 203, 204, 205 (August 2024):** *ML-KEM, ML-DSA, and SLH-DSA Standards* — https://csrc.nist.gov/projects/post-quantum-cryptography
* **NIST SP 800-131A & SP 800-227:** *Cryptographic Algorithm Transitions & Recommendations for Key-Encapsulation Mechanisms*
* **US Executive Order 14412 & OMB Memorandum M-26-15 (June 2026):** *Execution of the Migration to Post-Quantum Cryptography*
* **Reserve Bank of India (RBI) Q-SAFE Expert Committee Report / SETU Framework (December 2026):** *Quantum-Safe Transition Roadmap for the Indian Financial Sector*
* **CERT-In SBOM & CBOM Guidelines (July 2025):** *Cryptographic Bill of Materials Specifications*
* **European Commission / NIS Cooperation Group (June 2025):** *Coordinated Implementation Roadmap for the Transition to Post-Quantum Cryptography* & **EU Digital Operational Resilience Act (DORA)**
* **PQCA CBOMkit & CycloneDX v1.6+ CBOM Specification:** https://github.com/PQCA/cbomkit & https://cyclonedx.org/capabilities/cbom/
* **RFC 9562 (May 2024):** *Universally Unique IDentifiers (UUIDs) — UUIDv7 and UUIDv8 Specifications*
* **Foundational B2B Reference:** Raghuveer Dendukuri, *How Authenticated Encryption using Asymmetric Keypairs, Secures Transaction Workflow between a Payment Gateway and a Merchant?* — https://www.raghuveer.page/how-authenticated-encryption-using-asymmetric-keypairs-secures-transaction-workflow-between-a-payment-gateway-and-a-merchant/

---

## Appendix A: Reference SQL DDL for the Cryptographic Metadata Store
```sql
CREATE DATABASE IF NOT EXISTS `security_keys`
  DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci;

USE `security_keys`;

-- Note: For shared application-scope keys where org_id IS NULL, the key-provisioning layer
-- enforces uniqueness on (key_label, key_version) explicitly in application logic, avoiding
-- vendor-specific sentinel UUID values in the database.

-- 1. Encryption & Key Encapsulation Metadata
CREATE TABLE `message_encryption_keys` (
  `mek_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'NULL for shared app-scope keys; populated (e.g., UUIDv7/UUIDv8) for tenant-dedicated keys',
  `key_label` varchar(200) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci NOT NULL,
  `key_version` int NOT NULL COMMENT 'Starts at 1; increments on key rotation',
  `metadata_schema_version` smallint UNSIGNED NOT NULL DEFAULT 1 COMMENT 'Enables backward-compatible workflow branching when new metadata options are introduced',
  `key_storage_location_options` enum('database_table','database_server','application_server','self_hosted_key_vault','third_party_hosted_managed_key_vault','third_party_hosted_key_vault_with_self_managed_keys') CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci DEFAULT NULL,
  `encryption_algorithm` varchar(75) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci NOT NULL COMMENT 'e.g., AES-256-CTR, AES-256-GCM, CHACHA20-POLY1305',
  `algorithm_type` enum('symmetric','asymmetric','kem_envelope') CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci DEFAULT NULL,
  `kem_mode` enum('none','pure_pqc','hybrid_pqc') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'none' COMMENT 'none = direct cipher; pure_pqc = ML-KEM-768/1024; hybrid_pqc = X25519MLKEM768',
  `kem_algorithm` varchar(75) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci DEFAULT NULL COMMENT 'e.g., ML-KEM-768, ML-KEM-1024, X25519MLKEM768, X448MLKEM1024, HQC-KEM',
  `output_encoding` enum('BASE64','HEX') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'BASE64',
  `symmetric_encryption_decryption_key` text CHARACTER SET ascii COLLATE ascii_bin,
  `symmetric_encr_decr_key_rel_kms_provided_ref` text CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci,
  `iv_usage_definition_scope` enum('per_message','per_tenant','per_entity') CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci NOT NULL DEFAULT 'per_message',
  `iv` varchar(100) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `auth_tag` varchar(100) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `certificate` text CHARACTER SET ascii COLLATE ascii_bin,
  `certificate_rel_kms_provided_ref` text CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci,
  `public_key` text CHARACTER SET ascii COLLATE ascii_bin,
  `public_key_kms_provided_ref` text CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci,
  `private_key` text CHARACTER SET ascii COLLATE ascii_bin,
  `private_key_kms_provided_ref` text CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci,
  `key_strength` mediumint UNSIGNED NOT NULL,
  `algorithm_metadata_json` json DEFAULT NULL,
  `valid_from_date_time` datetime(6) NOT NULL,
  `valid_to_date_time` datetime(6) DEFAULT NULL,
  `created_datetime` datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL,
  `created_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime` datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL,
  `last_updated_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `is_active_status` enum('active','verify_decrypt_only','compromised_revoked','disabled') CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci NOT NULL DEFAULT 'active',
  PRIMARY KEY (`mek_id`),
  UNIQUE KEY `uk_mek_org_label_version` (`org_id`, `key_label`, `key_version`),
  KEY `idx_mek_status` (`is_active_status`),
  KEY `idx_mek_valid_from` (`valid_from_date_time`),
  KEY `idx_mek_valid_to` (`valid_to_date_time`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_520_ci;

-- 2. Digital Signature (*_ds) & Dedicated Blind-Index (*_bi) Metadata
CREATE TABLE `message_digital_signature_keys` (
  `mdsk_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `org_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'NULL for shared app-scope keys; populated (e.g., UUIDv7/UUIDv8) for tenant-dedicated keys',
  `key_label` varchar(200) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci NOT NULL,
  `key_version` int NOT NULL,
  `metadata_schema_version` smallint UNSIGNED NOT NULL DEFAULT 1,
  `key_storage_location_options` enum('database_table','database_server','application_server','self_hosted_key_vault','third_party_hosted_managed_key_vault','third_party_hosted_key_vault_with_self_managed_keys') CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci DEFAULT NULL,
  `ds_algorithm` varchar(75) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci NOT NULL COMMENT 'e.g., ED25519, RSA-4096, ML-DSA-65, ML-DSA-87, SLH-DSA-SHA2-128s, HYBRID-ED25519-MLDSA65, HMAC-SHA256/384/512',
  `algorithm_type` enum('symmetric','asymmetric') CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci DEFAULT NULL,
  `pqc_mode` enum('none','pure_pqc','hybrid_pqc') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'none',
  `classical_algorithm` varchar(75) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci DEFAULT NULL,
  `pqc_algorithm` varchar(75) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci DEFAULT NULL,
  `ds_output_encoding` enum('BASE64','HEX') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'BASE64',
  `ds_hmac_secret_key` text CHARACTER SET ascii COLLATE ascii_bin,
  `ds_hmac_secret_key_kms_ref` text CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci,
  `private_key` text CHARACTER SET ascii COLLATE ascii_bin,
  `private_key_rel_kms_provided_ref` text CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci,
  `public_key` text CHARACTER SET ascii COLLATE ascii_bin,
  `public_key_kms_provided_ref` text CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci,
  `key_strength` mediumint UNSIGNED NOT NULL,
  `blind_index_algorithm` varchar(75) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci NOT NULL DEFAULT 'HMAC-SHA512',
  `bi_output_encoding` enum('BASE64','HEX') CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'BASE64',
  `bi_hmac_secret_key` text CHARACTER SET ascii COLLATE ascii_bin,
  `bi_hmac_secret_key_kms_ref` text CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci,
  `bi_key_strength` mediumint UNSIGNED NOT NULL DEFAULT 512,
  `algorithm_metadata_json` json DEFAULT NULL,
  `valid_from_date_time` datetime(6) NOT NULL,
  `valid_to_date_time` datetime(6) DEFAULT NULL,
  `created_datetime` datetime(6) NOT NULL,
  `created_datetime_epoch` bigint NOT NULL,
  `created_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `last_updated_datetime` datetime(6) DEFAULT NULL,
  `last_updated_datetime_epoch` bigint DEFAULT NULL,
  `last_updated_by_sm_memb_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `is_active_status` enum('active','verify_decrypt_only','compromised_revoked','disabled') CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_520_ci NOT NULL DEFAULT 'active',
  PRIMARY KEY (`mdsk_id`),
  UNIQUE KEY `uk_mdsk_org_label_version` (`org_id`, `key_label`, `key_version`),
  KEY `idx_mdsk_status` (`is_active_status`),
  KEY `idx_mdsk_valid_from` (`valid_from_date_time`),
  KEY `idx_mdsk_valid_to` (`valid_to_date_time`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_520_ci;
