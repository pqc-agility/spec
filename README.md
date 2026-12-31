# Post-Quantum Cryptographic Agility — Reference Architecture & Library Blueprint

A topology-, algorithm-, and vendor-agnostic blueprint for **application-managed, two-step authenticated encryption** (`Encrypt-then-Sign` / `Encrypt-then-MAC`). It extends HTTPS (TLS 1.3) and database Transparent Data Encryption (TDE) for the post-quantum era.

HTTPS protects data on the wire and TDE protects it on disk, but neither stops database consoles, diagnostic queries, backups, or stored procedures from reading sensitive fields in plaintext. This blueprint describes a reusable wrapper library that encrypts and signs sensitive fields, files, and messages at the application layer. It is driven by a central Cryptographic Metadata Store, so algorithms (classical, post-quantum hybrid, or pure post-quantum) can change through configuration and data migration rather than code changes.

## Documents

| Document | Status |
| :--- | :--- |
| [Blueprint v8.2](docs/pqc_cryptographic_agility_architecture_blueprint_v8_2.md) | **Current.** See "What Changed in v8.2" at the top of the document. |
| [Blueprint v8.1](docs/pqc_cryptographic_agility_architecture_blueprint_v8_1.md) | Kept unchanged as the version referenced by the published article. |
| [Engineering standards](docs/engineering-standards.md) | Rules for every implementation: interface-first architecture, secure coding, no panics, `unsafe` policy, OWASP, LLM/agent, and Twelve-Factor mapping at library scope, with gaps. |
| [Application development](docs/application-development.md) | The same approach for applications: choosing an architecture and design patterns, security, data, operations, testing and releases. |
| [Framework development](docs/framework-development.md) | The same approach for frameworks and platforms that other teams build on: extension points, compatibility, and support for event-driven and microservice applications. |
| [Language packages](docs/language-packages.md) | Template for PQC Agility in each language: naming, repository layout, backends (native, core, auto) and I/O settings, configuration, concurrency, quality and release requirements, and the order of languages |
| [Stability and versioning](docs/stability-and-versioning.md) | What stays stable between releases (formats, vectors, schema upgrades, C ABI), what may change before 1.0, version numbers, deprecation and removal, and older versions. |
| [Security policy](SECURITY.md) | How to report security problems in the specification privately. |
| [Project status and roadmap](docs/project-status.md) | Completed work, next steps, backlog, and the decisions log for resuming work. |
| [Interface contracts](interfaces/contracts.md) | Language-neutral contracts for runtime, provisioning, erasure, policy, and adapter ports; [JSON Schema for the wire envelope](interfaces/schemas/wire-envelope-v1.schema.json). |
| [Conformance vectors](conformance/README.md) | Machine-readable vectors every implementation must reproduce: canonical encodings, identifiers, wire envelopes, policy resolution; independent verifier and CI. |
| [Policy data packs](policy-packs/README.md) | Versioned policy reference data with provenance; current pack `pqca-core` 2026.12.4 with five preloaded profiles. |
| [Reference MySQL schema](schema/mysql/README.md) | MySQL 8.4 reference adapter with behavioural smoke tests, and the re-validation of the v8.1 key tables. |
| [MariaDB schema](schema/mariadb/README.md) | MariaDB 12.3 LTS variant, generated from the MySQL schema; the same suite runs against it. |
| [PostgreSQL schema](schema/postgresql/README.md) | PostgreSQL 19 variant, generated from the MySQL schema (native `uuid`, `NULLS NOT DISTINCT`, ICU collation); smoke tests, grant checks, and pack imports. |
| [Runtime & provider compatibility matrix](docs/compatibility/runtime-and-provider-matrix.md) | Dated reference data: PQC support across Java, .NET, Node.js, Python, Go, Rust, PHP, Ruby, Swift, C/C++, and cryptographic libraries. |
| [FIPS 140-3 validated modules](docs/compatibility/fips-modules.md) | Dated reference data: validated modules that include post-quantum algorithms. |
| [Backend support matrix](docs/compatibility/backend-support.md) | Which feature works with which database, pooler, secrets store, key service, and cryptographic provider, with the evidence; reviewed at each release. |
| [Architecture diagram](docs/assets/Topology-Agnostic-Post-Quantum-Cryptographic_Agility-Architecture.jpeg) | Overview of topologies, the wrapper library, three-way key isolation, and storage adapters. |

## Key Ideas

- **Two-step authenticated encryption:** encrypt first (`AES-256-CTR`, optionally with an `ML-KEM` data key derived through HKDF), then sign (`ML-DSA`, `SLH-DSA`, or an RFC 10073 composite) or MAC (`HMAC-SHA*`, `KMAC256`). Verification always happens before decryption.
- **Three-way key isolation:** separate keys for encryption/KEM, signatures (`*_ds`), and blind indexes (`*_bi`).
- **Agility without downgrade:** data carries only key references (`org_id`, `key_label`, `key_version`); algorithms are resolved from the metadata store, never from the payload.
- **Pure PQC and post-quantum hybrid modes** for key establishment and signatures, selectable per key; post-quantum hybrid signatures follow RFC 10073 (Composite ML-DSA).
- **FIPS-validated deployments** through a profile setting that restricts the library to validated modules.
- **Regulatory mandates, cryptographic baselines & transition guidance as data:** policy authorities and publications (NIST, RBI, EU, BSI, UK NCSC, Singapore CSA/MAS), dated algorithm rules and deadlines kept as history, preloaded policy profiles, and a policy evaluator that proposes transition actions.
- **Live CBOM:** the metadata store doubles as a CycloneDX 1.6+ cryptographic bill of materials.
- **Canonical byte encoding with test vectors**, so implementations in different languages produce identical signatures.
- **Inline or sidecar storage**, a **native or polyglot Rust core**, and **replica-based key rotation** onto a separate target database, with a short, planned cutover.

## Background Reading

- Article (companion to this blueprint): [Extending HTTPS and TDE — Application-Managed Authenticated Encryption and Cryptographic Agility for the Post-Quantum Era](https://www.raghuveer.page/extending-https-and-tde-application-managed-authenticated-encryption-and-cryptographic-agility-for-the-post-quantum-era/)
- Foundational patterns:
  - [How Asymmetric Cryptographic approaches enhance Security and Accountability of Data in Web Applications / REST Web Services?](https://www.raghuveer.page/how-asymmetric-cryptographic-approaches-enhance-security-and-accountability-of-data-in-web-applications-rest-web-services/)
  - [How Authenticated Encryption using Asymmetric Keypairs Secures Transaction Workflow between a Payment Gateway and a Merchant](https://www.raghuveer.page/how-authenticated-encryption-using-asymmetric-keypairs-secures-transaction-workflow-between-a-payment-gateway-and-a-merchant/)
  - [How SQL / NoSQL databases enable Blockchain Applications to become GDPR Compliant?](https://www.raghuveer.page/how-sql-nosql-databases-enable-blockchain-applications-to-become-gdpr-compliant/) — personal data in mutable SQL/NoSQL stores, with only signatures and references in the immutable layer. The blueprint's erasure design (Section 9.8) builds on this: immutable stores hold only ciphertext, signatures, and key references; per-data-subject keys make an individual's data unreadable wherever it was copied; retention constraints, tombstones, and restore replay complete the lifecycle.


## Status

This is a working specification and a starting point. The blueprint is organized in three parts: architecture & rationale (including the threat model), the normative specification (including byte-level formats for database fields, files, logs, and wire messages, with conformance test vectors), and reference material.

In progress: the Rust core in [`pqc-agility/pqc-agility-rust`](https://github.com/pqc-agility/pqc-agility-rust), which pins this repository as a submodule and runs the conformance vectors in its CI, and PQC Agility for Python in [`pqc-agility/pqc-agility-python`](https://github.com/pqc-agility/pqc-agility-python), which calls the core through its C ABI. Completed work, the next steps, the backlog, and the decisions taken so far are tracked in [Project status and roadmap](docs/project-status.md).

## License

See [LICENSE](LICENSE).

Built by a person with AI: see [who is behind it](https://pqcagility.dev/about/#who-is-behind-it).
