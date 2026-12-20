# Policy Data Pack `pqca-core` 2026.12.4

**Published:** 2026-12-20 · **Supersedes:** [2026.12.3](../2026.12.3/README.md) · **Format:** `pqca-policy-pack/v1`

Version 2026.12.4 contains everything in 2026.12.3 and adds a minimum NIST security category to every preloaded profile.

## What Changed

**Minimum security category (new profile field).** Each profile now carries `minimum_security_category` (1–5, NIST IR 8547 Tables 1–8; Blueprint Section 7.7). Every preloaded profile uses **3**, the level of the defaults `ML-KEM-768` and `ML-DSA-65`. A new key version's cipher, key encapsulation, signature, and key wrap must reach it. Pack validation rejects a profile that enables an algorithm of those types below its minimum. Packs before 2026.12.4 declare no minimum; the database column defaults to 3.

**`SLH-DSA-SHA2-128s` is disabled by default.** It is Category 1 (NIST IR 8547 Table 3), below the preloaded minimum. It stays in the registry and remains permitted by NIST IR 8547 and FIPS 205; `SLH-DSA-SHA2-192s` (Category 3) and `SLH-DSA-SHA2-256s` (Category 5) remain enabled. Existing installations receive the change through `setting_revisions`, only where the setting still holds the preloaded value. An organization that needs it lowers its profile's minimum to 1 and enables it through the provisioning methods.

No authority rule changed.

**Registry (library data, `05_seed_algorithm_registry.sql`):** `SHA-256`, `SHA-384`, and `SHA-512` record their collision categories (2, 4, 5; NIST IR 8547 Table 8). Hashes are outside the profile minimum, because their uses are fixed by the formats.

## Importing
```bash
python policy-packs/tools/pack_to_mysql.py policy-packs/core/2026.12.4/pack.json \
       --registry schema/mysql/05_seed_algorithm_registry.sql --strict > policy-packs/core/2026.12.4/pack.mysql.sql
mysql -u <policy-admin> -p < policy-packs/core/2026.12.4/pack.mysql.sql
mysql -u root -p --table < policy-packs/tests/pack_checks.sql
```

Validated in CI on MySQL 8.4, MariaDB 12.3 LTS, and PostgreSQL 19 under the policy-admin role, as a fresh import and as an upgrade through 2026.12.0–2026.12.3 (each final import repeated).
