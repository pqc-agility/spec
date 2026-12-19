# Policy Data Pack `pqca-core` 2026.12.3

**Published:** 2026-12-18 · **Supersedes:** [2026.12.2](../2026.12.2/README.md) · **Format:** `pqca-policy-pack/v1`

Version 2026.12.3 contains everything in 2026.12.2 with one change to the preloaded profile settings.

## What Changed

**`MLDSA87-ECDSA-P384-SHA512` is opt-in.** The composite stays in the registry and remains permitted by the publications that permit it, but it is now **disabled in every preloaded profile** (`nist_default` and `hybrid_lattice` setting sets). EdDSA does not depend on a secret per-signature nonce, and `MLDSA87-Ed448-SHAKE256` provides the same NIST security category 5 hybrid signature. Deployments whose PKI or hardware requires P-384 can enable it through the provisioning methods (Blueprint Section 7.2).

No authority rule changed: this is a change to the library's preloaded defaults, not to any publication's facts.

**Setting revisions (new pack feature).** Preloaded settings are written only when absent, so that an organization's own settings are never overwritten. To change a preloaded default in existing installations, the pack lists the change under `setting_revisions`. The import applies it only where the setting still holds the preloaded value (its `reason` begins with `Preloaded default`), sets a new `reason`, increments `record_version`, and writes a history snapshot. Settings the organization changed are left as they are.

**Registry (library data, `05_seed_algorithm_registry.sql`):** standalone `Ed25519` is now verify-only (`legacy_verify_only = 1`), like `RSA-4096`; new Ed25519 keys exist only inside `MLDSA65-Ed25519-SHA512`. `registry_status` gains `deprecated` for the lifecycle `candidate` → `supported` → `deprecated` → `withdrawn`. Pack validation now rejects enabling an algorithm that is component-only, verify-only, or not `supported`.

## Importing
```bash
python policy-packs/tools/pack_to_mysql.py policy-packs/core/2026.12.3/pack.json \
       --registry schema/mysql/05_seed_algorithm_registry.sql --strict > policy-packs/core/2026.12.3/pack.mysql.sql
mysql -u <policy-admin> -p < policy-packs/core/2026.12.3/pack.mysql.sql
mysql -u root -p --table < policy-packs/tests/pack_checks.sql
```

Validated on MySQL 8.4 under `pqca_policy_admin`, as a fresh import and as an upgrade through 2026.12.0, 2026.12.1, and 2026.12.2 (each final import repeated).
