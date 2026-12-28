# Policy Data Packs

Versioned, dated reference data for the policy model of [Blueprint v8.2](../docs/pqc_cryptographic_agility_architecture_blueprint_v8_2.md), Section 7: policy authorities, policy publications, algorithm rules, milestones, non-algorithm requirements, and preloaded default profiles.

| Pack | Version | Published | Notes |
| :--- | :--- | :--- | :--- |
| [`pqca-core`](core/2026.12.6/README.md) | **2026.12.6** | 2026-12-28 | Current. Australia (ASD ISM) and Canada (CCCS ITSP.40.111 and the ITSM.40.001 roadmap) with profiles `AU_ASD` and `CA_CCCS`; TLS guidance from BSI TR-02102-2, NIST SP 800-52r2 and NCSC; EU roadmap, NCSC timelines and RBI Q-SAFE milestones checked against the publications |
| [`pqca-core`](core/2026.12.5/README.md) | 2026.12.5 | 2026-12-23 | India: the DST roadmap (critical infrastructure by 2029, other enterprises by 2033) and CERT-In advisory CIAD-2026-0063; RBI Q-SAFE title corrected (superseding entry); CERT-In BOM guidelines checked against the publication |
| [`pqca-core`](core/2026.12.4/README.md) | 2026.12.4 | 2026-12-20 | `minimum_security_category` per profile (3 in every preloaded profile, Blueprint Section 7.7); `SLH-DSA-SHA2-128s` (Category 1) disabled by default; hash categories in the registry |
| [`pqca-core`](core/2026.12.3/README.md) | 2026.12.3 | 2026-12-18 | `MLDSA87-ECDSA-P384-SHA512` disabled in every preloaded profile (opt-in), applied to existing installations through the new `setting_revisions`; standalone `Ed25519` verify-only in the registry |
| [`pqca-core`](core/2026.12.2/README.md) | 2026.12.2 | 2026-12-18 | `EU_BSI_HYBRID` also follows NIST IR 8547, so every enabled algorithm is permitted by a followed publication |
| [`pqca-core`](core/2026.12.1/README.md) | 2026.12.1 | 2026-12-18 | Adds authority recommendations (ML-KEM-768 per NIST IR 8547) and default algorithms per purpose for each profile |
| [`pqca-core`](core/2026.12.0/README.md) | 2026.12.0 | 2026-12-18 | First pack: NIST, US federal mandates, RBI, CERT-In, EU, BSI, UK NCSC, Singapore CSA and MAS; five default profiles. Kept as published |

## Format
* **`pack.json`** is the source of truth, validated by [`policy-data-pack-v1.schema.json`](../interfaces/schemas/policy-data-pack-v1.schema.json). Entities are referenced by natural keys (authority `short_name`, publication `short_ref`, milestone and requirement `key`, profile `profile_name`); there are no identifiers in the file.
* **Identifiers** are derived at import time as deterministic UUIDv8 values from the pack name and each natural key, so every installation gets the same identifiers and an entity keeps its identifier across pack versions.
* **Provenance:** every publication, rule, milestone, and requirement records `verification_status` (`primary_source`, `secondary_source`, `needs_verification`) and a `source_reference`.
* **Dates:** ISO 8601; dates known only to the month or year carry a precision and are stored as the last day of that month or year.

## Signatures
Every pack file (`pack.json`, `pack.mysql.sql`, `pack.postgresql.sql`) carries a keyless Sigstore build-provenance attestation made by the [`policy-packs`](../.github/workflows/policy-packs.yml) workflow on each change to `main`, bound to this repository, the workflow, and the commit. Before importing a pack obtained outside a checkout of this repository, verify it:

```bash
gh attestation verify pack.json -R pqc-agility/spec
```

## Versioning
* Versions follow `YYYY.MM.N`. A new version is released when an authority publishes or changes a relevant publication.
* **Facts are never edited in place.** A changed rule, milestone, or requirement is added as a new entry whose `supersedes` names the entry it replaces; importing adds the new rows and preserves history (Blueprint Section 7.3).
* A new pack version may also raise an entry's `verification_status` after the source has been checked.
* **Preloaded settings are written once.** A later pack changes a preloaded default only through `setting_revisions`, which apply only where the organization has not changed the setting.

## Tools
| Tool | Purpose |
| :--- | :--- |
| [`tools/pack_to_mysql.py`](tools/pack_to_mysql.py) | Validates references (authorities, publications, registry algorithm names, setting coverage, defaults, date precision) and that every enabled algorithm is permitted by a followed publication (`--strict` turns this warning into an error), then generates the idempotent MySQL import |
| [`tests/pack_checks.sql`](tests/pack_checks.sql) | Post-import checks, including rule resolution over time and profile settings |

These packs may move to a dedicated repository with their own release cadence once library releases begin.
