# Backend Support Matrix

**Status:** informative reference data, **as of December 2026**, for the release after `0.1.0-beta.4`.
**Companion to:** [Runtime & Provider Compatibility Matrix](runtime-and-provider-matrix.md), [FIPS modules](fips-modules.md), [interface contracts](../../interfaces/contracts.md).

PQC Agility works with databases, secrets stores, key-management services, and cryptographic libraries that it does not control. Not every feature works on every backend, and some need a particular version or a paid edition. This page lists each feature against each backend, so developers and operations teams know before they deploy.

**How to read it:**

| Status | Meaning |
| :--- | :--- |
| **Supported** | Works, and we test it: in CI, or locally where the note says so. |
| **Supported from X** | Works from version X; earlier versions fail. |
| **Paid edition only** | The vendor offers the feature only in a commercial edition. We have not tested it unless the note says so. |
| **Not supported** | Does not work. The adapter refuses it with an error that names the requirement. |
| **Not tested** | It may work, but we have not run it. Test it before you rely on it. |

**Evidence** is our own test (named by version) or the vendor's documentation, read on the date given. An emulator test shows that our client speaks the API correctly; it does not show that the cloud service behaves the same.

When an adapter meets an unsupported backend, it fails at startup or at the first call with an error that names what is needed (for example, "needs OpenBao 2.7.0 or later; HashiCorp Vault offers ML-DSA only in Vault Enterprise"). It never falls back silently to a weaker option. This matrix is reviewed at each release.

---

## 1. Databases and connection poolers

| Feature | PostgreSQL | MySQL | MariaDB |
| :--- | :--- | :--- | :--- |
| Versions tested | 19.0 | 8.4 | 12.3.3 |
| Runtime store: protect, search, open; keys and policies | Supported | Supported | Supported |
| Provisioning, rotation jobs, policy evaluation | Supported | Supported | Supported |
| Retention-aware erasure | Supported | Supported | Supported |
| Audit hash chain | Supported | Supported | Supported |
| Erasure event hash chain (`ERASURE_EVENT:v1`, `verify_event_chain`; from 0.1.0-beta.14) | Supported | Supported | Supported |
| Legal hold records, one per hold, released by identifier or all at once (from 0.1.0-beta.14) | Supported | Supported | Supported |
| Restore replay (`replay_erasure_events`: chain check, erasures, tombstones, holds; from 0.1.0-beta.14) | Supported | Supported (window functions: MySQL 8.0 and later) | Supported (window functions: MariaDB 10.2 and later) |
| Signed checkpoints of the erasure event chain (`write_erasure_checkpoint`, `verify_event_chain` with `checkpoints`; from 0.1.0-beta.15) | Supported | Supported | Supported |
| Head rows created by the library at first use (from 0.1.0-beta.14) | Supported (inside the transaction) | Supported (before the transaction, to avoid gap-lock deadlocks) | Supported (as MySQL) |
| Signed audit checkpoints (`audit_checkpoints`) | Supported | Supported | Supported |
| Typed store errors | Supported (SQLSTATE) | Supported (MySQL error numbers) | Supported (MySQL error numbers) |
| Verified TLS to the database | Supported; required in the production profile | Supported; required in the production profile | Supported; required in the production profile |
| Post-quantum hybrid TLS (`X25519MLKEM768`) | The library offers it first; the server must also offer it (OpenSSL 3.5 or later on the server) | Same | Same |
| TLS client certificate (`<prefix>_CLIENT_CERT_FILE`, `_CLIENT_KEY_FILE`; from 0.1.0-beta.13) | Supported, with or without a password (`cert` authentication needs none); tested with PostgreSQL 19.0 | Supported, with the password (`REQUIRE X509`); tested with MySQL 8.4 | Same client as MySQL; not tested |
| Key change check before every operation (`cache.key_change_check`; from 0.1.0-beta.13) | Supported | Supported (recursive query: MySQL 8.0 and later) | Same queries as MySQL; not tested |
| Certificate revocation list for the server certificate (`<prefix>_CRL_FILE`; from 0.1.0-beta.14) | Supported: a revoked certificate, a list past its next update, or no list from an authority in the chain refuses the connection; the file is read again when it changes; tested with PostgreSQL 19.0 | Not supported: the driver offers no revocation list; use short-lived server certificates | Not supported (same client as MySQL) |
| Short-lived users from Vault or OpenBao (`vault_dynamic`) | Supported (OpenBao database secrets engine) | Supported (OpenBao MySQL plugin) | Not tested |
| Cloud IAM token sign-in (`iam_token`) | Not supported yet; refused as "not available" | Not supported yet | Not supported yet |
| Other versions | Not tested. The schema needs 15 or later (`UNIQUE NULLS NOT DISTINCT`) | Not tested | Not tested |

**Connection poolers** (tested on 21 December 2026, TLS on both sides, 64 clients; details in the [configuration guide](https://pqcagility.dev/docs/configuration/#pgbouncer-and-proxysql)):

| Pooler | Database | Status |
| :--- | :--- | :--- |
| PgBouncer 1.24.1, transaction mode | PostgreSQL 19 | Supported |
| ProxySQL 3.0.13 | MySQL 8.4 | Supported; `0.1.0-beta.4` needs the setting in the configuration guide |
| ProxySQL | MariaDB | Not tested |

## 2. Secrets stores

| Feature | OpenBao | HashiCorp Vault (community) | AWS Secrets Manager | Development store (`dev_database`) |
| :--- | :--- | :--- | :--- | :--- |
| Versions tested | 2.7.3 | 2.2.2 | moto 5.2.6 emulator only | the database's own schema |
| Key material (`secrets.kind`) | Supported (`vault_kv`, KV version 2) | Supported (`vault_kv`, KV version 2) | Supported (`aws_secrets_manager`); not tested against AWS itself | Development profile only; refused in production |
| Token sign-in | Supported | Supported | Not applicable (AWS credentials) | Not applicable |
| Kubernetes service-account sign-in | Supported (tested with kind and OpenBao) | Not tested | Not applicable | Not applicable |
| Post-quantum hybrid TLS (`X25519MLKEM768`) | Offered first | Offered first | Offered first | Not applicable |
| TLS 1.3 only, in production | Supported | Supported | Supported; AWS endpoints negotiate TLS 1.3 with `X25519MLKEM768` (checked 24 December 2026) | Not applicable |
| Certificate revocation list for the server certificate | Not supported: the HTTP client offers none; use short-lived server certificates | Same | Not applicable (AWS endpoints) | Not applicable |

## 3. Key wrapping (`key_wrapping`)

| Backend | Status | Evidence |
| :--- | :--- | :--- |
| Local AES-256-KW (`local`) | Supported | Our tests |
| OpenBao Transit (`vault_transit`) | Supported | Tested with OpenBao 2.7.3 |
| HashiCorp Vault Transit, community (`vault_transit`) | Supported | Tested with Vault 2.2.2 |
| AWS KMS (`aws_kms`) | Supported; not tested against AWS itself | Tested with the `local-kms` 3.11.7 emulator. TLS 1.3 only in production, as for Secrets Manager. |

## 4. Object storage for protected files (`FILE:v1`)

One S3 client serves Amazon S3 and every S3-compatible store; the same rules apply to all of them. Unlike the settings above, applications build this client's configuration themselves, so it uses TLS 1.3 only by default, in every profile. `allow_tls12` is the explicit opt-out for a store whose TLS endpoint lacks TLS 1.3.

| Backend | Status | Evidence |
| :--- | :--- | :--- |
| SeaweedFS (S3 API) | Supported | Tested with SeaweedFS 4.56 in CI: ranged reads with `If-Match`, Signature Version 4 checked by the server |
| RustFS | Supported | Tested with RustFS 1.0.7 in CI, the same tests as SeaweedFS. Apache-2.0 and actively maintained ([rustfs/rustfs](https://github.com/rustfs/rustfs)); a self-hosted alternative to MinIO |
| Amazon S3 | Supported; not tested against AWS itself | Same S3 API and signing as the SeaweedFS and RustFS tests |
| Ceph Object Gateway (RGW) | Not tested | Should work: it implements ranged `GET` with `If-Match` and Signature Version 4. Its TLS version depends on the RGW frontend or the proxy in front of it |
| MinIO | Not tested | The community edition is in maintenance mode and its repository is archived; it is distributed as source code only ([minio/minio](https://github.com/minio/minio)). The S3 API is the same, so it should work, but prefer a maintained store, such as RustFS or SeaweedFS, for new deployments |
| Cloudflare R2, other S3-compatible stores | Not tested | Should work if they support ranged `GET` with `If-Match` and Signature Version 4 |
| Post-quantum hybrid TLS (`X25519MLKEM768`) | Offered first, to every store | Negotiated only if the store's TLS endpoint offers it; Amazon S3 does (checked 24 December 2026) |
| TLS 1.3 only | Supported, by default in every profile | `allow_tls12` for a store without TLS 1.3 |

## 5. Signed audit checkpoint signers (`audit_checkpoints.signer`)

Checkpoints are signed with ML-DSA-65 ([interface contracts, Section 4.5](../../interfaces/contracts.md)).

| Backend | Status | Evidence |
| :--- | :--- | :--- |
| Key file (`key_file`) | Supported | Our tests. The private key is in the process's memory; prefer a KMS in production. |
| AWS KMS (`aws_kms`) | Supported; not tested against AWS itself | Key spec `ML_DSA_65`, usage `SIGN_VERIFY`; `Sign` with message type `RAW` (up to 4096 bytes) and `ML_DSA_SHAKE_256`, which signs with an empty context ([AWS KMS: post-quantum keys](https://docs.aws.amazon.com/kms/latest/developerguide/pqkeys.html), [Sign](https://docs.aws.amazon.com/kms/latest/APIReference/API_Sign.html), [offline operations](https://docs.aws.amazon.com/kms/latest/developerguide/offline-operations.html), read December 2026). Tested with a local stand-in for the KMS API. |
| OpenBao Transit (`vault_transit`) | **Supported from OpenBao 2.7.0** | Key type `mldsa-65` ([OpenBao Transit API](https://openbao.org/docs/api/secret/transit/)). Tested with 2.7.3; earlier versions answer "unknown key type". |
| HashiCorp Vault Transit | **Paid edition only** (Vault Enterprise) | Key type `ml-dsa` with a parameter set ([Vault Transit API](https://developer.hashicorp.com/vault/api-docs/secret/transit), read December 2026). The community edition refuses it (tested with 2.2.2). This adapter does not support the Enterprise key type; it refuses with an error that says so. |
| `local-kms` emulator 3.11.7 | Not supported | `CreateKey` refuses `ML_DSA_65` (checked). |

## 6. Cryptographic providers (`crypto.core_providers`)

| Algorithm or feature | aws-lc (`aws-lc-rs`) | RustCrypto | OpenSSL 3.5 or later |
| :--- | :--- | :--- | :--- |
| AES-256-CTR, AES-256-KW, HMAC-SHA2, SHA-2, HKDF-SHA-256 | Supported | Supported | Supported |
| XChaCha20 | Not supported | Supported | Not supported (not in OpenSSL) |
| ML-KEM-768/1024, X25519 | Supported | Supported | Supported |
| ML-DSA-65/87, Ed25519 | Supported | Supported | Supported |
| ML-DSA context strings (RFC 10073 composites) | Supported, except in FIPS mode | Supported | Supported, also with the FIPS provider |
| SLH-DSA-SHA2-128s/192s/256s, KMAC256, SHAKE256, Ed448, ECDSA-P384 | Not supported | Supported | Supported |
| FIPS 140-3 validated module | With the `fips` feature (see [FIPS modules](fips-modules.md)) | No | With the OpenSSL FIPS provider 3.5.9 (CMVP #5586) |
| Platforms we test | Linux, Windows, macOS. On Windows the post-quantum algorithms run 3 to 6 times slower ([aws-lc#3989](https://github.com/aws/aws-lc/issues/3989)) | Linux, Windows, macOS | Linux only |

An algorithm that one provider lacks is routed to the next provider in the chain. If no configured provider has it, the library refuses it at startup by name.

## 7. Language bindings

| Binding | Status | Notes |
| :--- | :--- | :--- |
| Python | Supported | Platforms and versions in the [Python guide](https://pqcagility.dev/docs/python/). |
| PHP | Supported | PHP 8.3 to 8.6, 64-bit. Preloading is not available on Windows (a PHP limitation). Tested in CI with PHP-FPM, Workerman, Swoole, FrankenPHP and AMPHP (`Engine` in amphp/parallel workers); RoadRunner is not tested. See the [PHP guide](https://pqcagility.dev/docs/php/). |

## 8. Emulators used in tests

Emulators let CI run without cloud accounts. A feature tested only against an emulator is marked so above.

| Emulator | Used for | Limits we found |
| :--- | :--- | :--- |
| `local-kms` 3.11.7 | AWS KMS key wrapping | No ML-DSA keys, so checkpoint signing is tested with a stand-in instead |
| moto 5.2.6 | AWS Secrets Manager | None found for the calls we use |
