# Policy Data Pack `pqca-core` 2026.12.2

**Published:** 2026-12-18 · **Supersedes:** [2026.12.1](../2026.12.1/README.md) · **Format:** `pqca-policy-pack/v1`

Version 2026.12.2 contains everything in 2026.12.1 with one correction, found by the policy-resolution conformance vectors.

## What Changed

**`EU_BSI_HYBRID` now also follows NIST IR 8547.** In 2026.12.0 and 2026.12.1 this profile followed only the EU roadmap, BSI TR-02102-1, and FIPS 203/204/205. FIPS 203/204/205 approve the *pure* post-quantum algorithms, so no publication followed by the profile permitted its hybrid KEM, its composite signatures, or the symmetric algorithms (AES-256, HMAC, KMAC, HKDF, AES Key Wrap, SHA-2)—including the profile's own defaults. A policy evaluator would have reported the profile's settings as non-conformant.

NIST IR 8547 supplies the transition rules for hybrid and composite schemes (Sections 3.2.1 and 3.2.2) and for symmetric algorithms (Section 4.1.3) until BSI algorithm rules are recorded (see the verification to-do list in the [2026.12.0 README](../2026.12.0/README.md)).

**New validation:** [`pack_to_mysql.py`](../../tools/pack_to_mysql.py) now checks that every algorithm a profile enables is permitted by at least one publication the profile follows. It reports a warning by default and an error with `--strict`; CI runs the current pack with `--strict`. Packs 2026.12.0 and 2026.12.1 are kept as published and report 14 warnings each for `EU_BSI_HYBRID`.

## Importing
```bash
python policy-packs/tools/pack_to_mysql.py policy-packs/core/2026.12.2/pack.json \
       --registry schema/mysql/05_seed_algorithm_registry.sql --strict > policy-packs/core/2026.12.2/pack.mysql.sql
mysql -u <policy-admin> -p < policy-packs/core/2026.12.2/pack.mysql.sql
mysql -u root -p --table < policy-packs/tests/pack_checks.sql
```

Validated on MySQL 8.4 under `pqca_policy_admin`, as a fresh import and as an upgrade through 2026.12.0 and 2026.12.1 (each final import repeated): 36 pack checks pass.
