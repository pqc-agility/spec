# Reference MySQL Schema

**Companion to:** [Blueprint v8.2](../../docs/pqc_cryptographic_agility_architecture_blueprint_v8_2.md) · [Interface contracts](../../interfaces/contracts.md)
**Target:** MySQL 8.4 LTS (minimum 8.0.16 for `CHECK` constraints). Validated on MySQL 8.4.13.

This is the reference **MySQL adapter** for the repository ports defined in the interface contracts. Other databases (PostgreSQL, MariaDB) implement the same logical model as separate adapters.

## Files

| File | Database | Contents |
| :--- | :--- | :--- |
| `01_security_keys_core.sql` | `security_keys` | Algorithm registry, counterparties, `message_encryption_keys`, `message_digital_signature_keys`, `message_blind_index_keys`, append-only hash-chained `key_lifecycle_audit_log` |
| `02_policy.sql` | `security_keys` | Policy data packs, authorities, publications, append-only rules / milestones / requirements with `v_current_*` views, policy profiles, algorithm settings, assignments, transition actions |
| `03_operations.sql` | `security_keys` | Field crypto policies, wire channel policies, rotation jobs and validation results, provider inventory (CBOM evidence) |
| `04_erasure.sql` | `security_subject_keys`, `security_keys` | Mode C `data_subject_keys` (own database, own short backup retention); append-only `data_subject_erasure_events` |
| `05_seed_algorithm_registry.sql` | `security_keys` | Registry seed: ciphers, KEMs, signatures, composites (RFC 10073), MACs, KDF, key wrap, hashes |
| `06_dev_only.sql` | `security_keys_dev` | **Development/test only** secret store for the `dev_database_table` adapter |
| `07_application_templates.sql` | each service's database | `crypto_envelopes` (sidecar), `wire_replay_guard`, `wire_sequence_state`, inline-binding example table |
| `08_roles_and_grants.sql` | — | Roles: `pqca_runtime`, `pqca_provisioning`, `pqca_policy_admin`, `pqca_erasure_operator`, `pqca_auditor` |
| `tests/smoke_tests.sql` | `pqca_tests` | 37 behavioural tests for constraints, foreign keys, triggers, and views |

Run the files in numeric order, then the smoke tests. Every result row must show `passed`.

```bash
# Kubernetes (e.g., Rancher Desktop / k3s)
kubectl create namespace pqca-schema-test
kubectl -n pqca-schema-test run mysql --image=mysql:8.4 --env=MYSQL_ROOT_PASSWORD=<test-only> --restart=Never
for f in 0*.sql tests/smoke_tests.sql; do kubectl -n pqca-schema-test exec -i mysql -- mysql -uroot -p<test-only> --table < "$f"; done
kubectl delete namespace pqca-schema-test

# Docker
docker run -d --name pqca-mysql -e MYSQL_ROOT_PASSWORD=<test-only> mysql:8.4
for f in 0*.sql tests/smoke_tests.sql; do docker exec -i pqca-mysql mysql -uroot -p<test-only> --table < "$f"; done
```

## Conventions
* Identifiers: UUIDv7/UUIDv8 generated in the application, lowercase `CHAR(36)`.
* Audit columns: `*_datetime` (`DATETIME(6)`, UTC), `*_datetime_epoch` (milliseconds), `*_by_sm_memb_id`.
* Algorithm columns are foreign keys to `crypto_algorithm_registry`.
* **Production tables hold no secret key material**—only secrets-store references and public-key fingerprints.
* Policy facts and audit events are **append-only**, enforced by triggers; a change is a new row that points to the row it supersedes.

## Validation of the v8.1 Key Tables
The two key metadata tables originated in an RSA/ECC-era design. Each column was re-validated for post-quantum agility:

| v8.1 column(s) | Finding | v8.2 schema |
| :--- | :--- | :--- |
| `encryption_algorithm`, `kem_algorithm`, `ds_algorithm`, `blind_index_algorithm` (free text) | Any string accepted, including broken algorithms | Foreign keys to `crypto_algorithm_registry`; unknown or denylisted values are rejected by the database |
| `algorithm_type`, `kem_mode`, `pqc_mode`, `classical_algorithm`, `pqc_algorithm` | Duplicated what the algorithm implies; could contradict it (e.g., a hybrid algorithm stored with `pqc_mode = 'none'`) | Removed; derived from the registry entry (`pqc_mode`, `components_json`) |
| `key_strength`, `bi_key_strength` | Bit-strength is an RSA/ECC concept and does not describe ML-KEM, ML-DSA, or SLH-DSA | Removed; the registry records the NIST security category and exact sizes |
| `iv_usage_definition_scope` | Only one permitted value (`per_message`) | Removed; per-message IVs are a fixed rule |
| `symmetric_encryption_decryption_key`, `private_key`, `public_key`, `certificate`, `ds_hmac_secret_key`, `bi_hmac_secret_key` (inline values) | Secret material in production tables, even if documented as dev-only | Removed from production tables; development uses the separate `security_keys_dev.dev_secret_store` |
| `*_kms_provided_ref`, `*_kms_ref` (TEXT, inconsistent names) | Name implied KMS although refs point to Secrets Manager / Vault; TEXT cannot be indexed | `secret_key_ref`, `public_key_ref`, `signing_key_ref`, `verification_key_ref`, `bi_key_ref`, `certificate_ref` (`VARCHAR(2048)`) |
| `key_storage_location_options` (six values incl. `database_table`, `application_server`) | Mixed hosting model with insecure storage locations | `secret_store_provider` (adapter id) + `secret_store_hosting` (self-hosted, third-party managed, third-party hosted with self-managed keys) |
| Blind-index columns inside the signature table (`blind_index_algorithm NOT NULL DEFAULT 'HMAC-SHA512'`, `bi_key_strength NOT NULL`) | Forced blind-index config onto counterparty keys and non-searchable purposes; mixed two key types with different consumers and lifecycles in one row | Moved to a third table, `message_blind_index_keys`: self keys only, rows only for searchable purposes, lock-step `key_version` |
| — | No database-level rules for counterparty keys | `CHECK`: counterparty rows carry public material and fingerprints only |
| — | Mode A / Mode B consistency unenforced | `CHECK`: Mode A requires `secret_key_ref`; Mode B requires `public_key_ref` and `public_key_fingerprint` |
| `key_version int` | Negative and zero versions possible | `INT UNSIGNED`, `CHECK (key_version >= 1)` |
| `is_active_status` (utf8mb4 enum) | — | Unchanged values (`destroyed` added in v8.2); ASCII enum |
| `metadata_schema_version` default 1 | — | Default 2 for the v8.2 layout |
| `UNIQUE (org_id, key_label, key_version)` | Kept; NULL `org_id` uniqueness remains an application-layer check | Unchanged |

## New Tables
`crypto_algorithm_registry`, `counterparties`, `message_blind_index_keys`, `key_lifecycle_audit_log`, the policy tables (`02_policy.sql`), `field_crypto_policies`, `wire_channel_policies`, `rotation_jobs`, `rotation_validation_results`, `crypto_provider_inventory`, `data_subject_keys`, `data_subject_erasure_events`, `dev_secret_store`, and the application templates.
