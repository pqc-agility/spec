# Conformance Vectors

**Companion to:** [Blueprint v8.2](../docs/pqc_cryptographic_agility_architecture_blueprint_v8_2.md) (Part II and Appendix B) · [Interface contracts](../interfaces/contracts.md)

Machine-readable test vectors that every implementation of the library—the shared Rust core, each FFI binding, and each native implementation—must reproduce byte for byte. They are the contract that makes implementations interchangeable (Blueprint Section 6.3).

## Suites

| File | Covers | Operations |
| :--- | :--- | :--- |
| [`vectors/canonical-v1.json`](vectors/canonical-v1.json) | Canonical byte encoding (Section 9.1) for `DB_FIELD:v1`, `DB_FIELD_SUBJECT:v1` and `v2` with the subject key commitment, `BLIND_INDEX:v1`, `WIRE:v1`, `LOG_FIELD:v1`, `KEM_DEK:v1`, `FILE:v1`, the `AUDIT_EVENT:v1` hash chain, and `AUDIT_CHECKPOINT:v1` | `canonical_mac`, `canonical_distinct`, `hkdf_sha256`, `subject_key_commitment_v1`, `file_object_v1`, `audit_chain_v1`, `audit_checkpoint_v1` |
| [`vectors/identifiers-v1.json`](vectors/identifiers-v1.json) | UUID normalization (accept either case, emit lowercase, reject other forms), `record_pk` canonical forms (UUID, integer, composite, sidecar storage), `key_label` naming rule | input → expected |
| [`vectors/wire-envelope-v1.json`](vectors/wire-envelope-v1.json) | `WIRE:v1` JSON envelopes: one valid envelope (Appendix B.5) and nine that must be rejected | validate against [`wire-envelope-v1.schema.json`](../interfaces/schemas/wire-envelope-v1.schema.json) |
| [`vectors/external/rfc10073/composite-sigs.json`](vectors/external/rfc10073/composite-sigs.json) | Published RFC 10073 vectors (from the IETF LAMPS working group repository, commit recorded in the file) for `MLDSA65-Ed25519-SHA512`, `MLDSA87-ECDSA-P384-SHA512`, `MLDSA87-Ed448-SHAKE256`, and ML-DSA-65/87; trimmed by [`tools/trim_rfc10073.py`](tools/trim_rfc10073.py), values unchanged | Verify `s` (empty context) and `sWithContext` (context `ctx`); import `sk`, sign, verify under `pk`; export `sk` byte for byte |
| [`vectors/external/acvp/`](vectors/external/acvp/) | NIST ACVP vectors (ACVP-Server, commit recorded in each file) trimmed by [`tools/trim_acvp.py`](tools/trim_acvp.py) to the registry's parameter sets (ML-KEM-768/1024, ML-DSA-65/87, SLH-DSA-SHA2-128s/192s/256s) and the external/pure signature interface; values unchanged | ML-KEM key generation, encapsulation, decapsulation (including implicit rejection), decapsulation- and encapsulation-key checks; ML-DSA key generation, signature generation (deterministic and with given randomness), verification; SLH-DSA key generation and verification |
| [`vectors/policy-resolution-v1.json`](vectors/policy-resolution-v1.json) | Policy evaluation against policy pack `pqca-core` 2026.12.4 (with NIST security categories and profile minimums): rule over time, strictest-wins status, recommendations, enabled-for-new-keys, profile defaults, earliest milestones | profile + algorithm + date → expected |

### Field types (canonical suite)
| Type | Encoding |
| :--- | :--- |
| `utf8` | UTF-8 bytes |
| `uuid` | lowercase 36-character string, as UTF-8 bytes |
| `uint32` | 4-byte big-endian |
| `uint64` | 8-byte big-endian; the value is given as a decimal string (JSON numbers lose precision above 2^53) |
| `hex` | raw bytes, given in hex |
| `absent` | zero-length field |

Each field is encoded as `uint32_be(byte_length) || bytes`, and fields are concatenated in the listed order. A conforming implementation needs only this rule plus the operation definitions to run every canonical vector generically.

### What the vectors do not cover
* **Randomized algorithms** (ML-DSA and SLH-DSA signatures, ML-KEM encapsulation, random IVs) cannot be checked byte for byte. Implementations verify them through round trips and rely on their providers' NIST ACVP known-answer tests; the vectors fix every input that is deterministic, including the derivation step after encapsulation (`kem-dek-001`).
* Ciphertexts in the vectors are opaque test bytes: the vectors check framing, binding, and authentication, not AES itself.

## Adapter scenarios

[`adapters/adapter-scenarios-v1.json`](adapters/adapter-scenarios-v1.json) lists the behaviour every storage adapter must show, for SQL and NoSQL databases and in any language. The vectors above fix bytes; the scenarios fix behaviour.

| Level | Scenarios | How they run |
| :--- | :--- | :--- |
| `port` | Key metadata (KM), field policies (FP), replay protection (RG, including concurrent receivers), data-subject keys (DS, including concurrent first writes, rewrap compare-and-set, legal holds, tombstones), storage bindings (SB), rotation reads (RS) | A generic runner drives the adapter through the port interfaces only. The adapter supplies a fixture for setup (provisioning key versions, statuses, field policies, business rows for inline binding) and, where it splits privileges, one port implementation per database role, so the scenarios run as deployed. Every scenario uses fresh identifiers and can run repeatedly against a shared database. |
| `store` | Lock-step key versions, history snapshots, the audit hash chain, least-privilege roles, policy-pack import, uniqueness and identifier rules, retention-aware erasure, rotation jobs | Schema and provisioning-service behaviour; each database adapter re-implements these checks. The catalogue lists the MySQL evidence for each. |

The Rust runner is the crate `pqc-agility-adapter-conformance` in [`pqc-agility/pqc-agility-rust`](https://github.com/pqc-agility/pqc-agility-rust); it runs against the in-memory reference adapters, MySQL 8.4, MariaDB 12.3, and PostgreSQL 19, includes a test that a deliberately faulty adapter fails, and fails if a `port` scenario in this catalogue has no implementation.

## Tools

| Tool | Purpose |
| :--- | :--- |
| [`tools/generate_vectors.py`](tools/generate_vectors.py) | Generates every suite from first principles (policy vectors from the current policy pack) |
| [`tools/verify_vectors.py`](tools/verify_vectors.py) | A separate implementation that recomputes every vector, cross-checks the values printed in Appendix B, validates the wire-envelope cases when `jsonschema` is installed, and checks the structure of the adapter scenario catalogue |

```bash
python conformance/tools/generate_vectors.py .     # regenerate (output must not change unless the spec changes)
python conformance/tools/verify_vectors.py .       # 96 checks
```

## Continuous Integration
[`.github/workflows/conformance.yml`](../.github/workflows/conformance.yml) runs on every push and pull request:
1. **Vectors, schemas, and generated files:** vectors regenerate identically, the independent verifier passes, every policy pack validates against its JSON Schema, the current pack passes strict validation and its committed MySQL import is up to date, and the generated history tables are up to date.
2. **MySQL 8.4:** [`schema/mysql/tests/run_all.sh`](../schema/mysql/tests/run_all.sh) builds the schema, runs the 55 smoke tests and 20 grant checks, and imports the policy packs (fresh and upgrade paths, each twice) under `pqca_policy_admin`, followed by the pack checks.

Language bindings run these same vector files in their own CI.
