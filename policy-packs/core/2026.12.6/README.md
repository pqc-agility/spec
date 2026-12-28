# Policy Data Pack `pqca-core` 2026.12.6

**Published:** 2026-12-28 · **Supersedes:** [2026.12.5](../2026.12.5/README.md) · **Format:** `pqca-policy-pack/v1`

Version 2026.12.6 contains everything in 2026.12.5 and adds Australia, Canada, and TLS guidance, each checked against the publication itself (see the [register of regulatory sources](../../../docs/regulatory-sources.md)). Two new preloaded profiles; the defaults of the existing profiles do not change.

## What Changed

**Australia: ASD (new authority, publication, and profile `AU_ASD`).** The [Information Security Manual, Guidelines for cryptography](https://www.cyber.gov.au/ism/2026-12) (December 2026).
* Rules: ML-KEM-1024 and ML-DSA-87 are approved and preferred (ISM-1995, ISM-1991); ML-KEM-768, ML-DSA-65, SHA-256, HMAC-SHA256, ECDH (`X25519`), ECDSA and RSA are approved until the end of 2030 and recorded as `disallowed` from 2031-01-01 ("will not be approved beyond 2030"). The hybrid `X25519MLKEM768` is `acceptable` until then (ISM-1996: hybrid schemes "not recommended; however, it is not prohibited").
* Milestones: support for ML-DSA-87, ML-KEM-1024, SHA-384, SHA-512 and AES-256 by 2030 (ISM-1917); traditional algorithms not approved beyond 2030. Requirements: a PQC transition plan (ISM-2073), TLS 1.3 only (ISM-1139), and the hybrid rule (ISM-1996).
* Profile `AU_ASD`: pure `ML-KEM-1024` and `ML-DSA-87` by default, `SHA-512` for files, `HMAC-SHA512`, and minimum security category 5. Hybrid and composite algorithms, `SHA-256`, `HMAC-SHA256`, `KMAC256` and SLH-DSA are disabled.
* **To confirm:** the ISM names no key-derivation function. The library's only one, `HKDF-SHA-256`, is recorded as approved with `needs_verification` and no end date, because whether the end date for SHA-256 covers it is not stated.

**Canada: CCCS (new authority, two publications, and profile `CA_CCCS`).**
* [ITSP.40.111](https://www.cyber.gc.ca/en/guidance/cryptographic-algorithms-unclassified-protected-protected-b-information-itsp40111), version 5 (effective 2026-05-29): ML-KEM, ML-DSA and SLH-DSA approved with no preferred parameter set; AES-256, SHA-2, HMAC, KMAC, AES key wrap and the two-step KDF approved. RSA, ECDSA and EdDSA are `approved_hybrid_only` from 2036-01-01 (phased out "without a post-quantum ... scheme" by the end of 2035). Milestones for 2030 (key sizes; P-224, DSA and SHA-224 phased out) and 2035.
* [ITSM.40.001](https://www.cyber.gc.ca/en/guidance/roadmap-migration-post-quantum-cryptography-government-canada-itsm40001), the Government of Canada roadmap: departmental plans by April 2026, high-priority systems by the end of 2031, the rest by the end of 2035; an inventory requirement.
* Profile `CA_CCCS`: follows both, with the NIST baselines (FIPS 203, 204, 205, NIST IR 8547) and the `nist_default` settings. ITSP.40.111 does not mention hybrid schemes, so the hybrid algorithms are permitted through NIST IR 8547. Where both address an algorithm, the stricter rule decides, so classical signatures are `disallowed` from 2036 through NIST IR 8547.

**TLS (three new publications).** No regime sets one end date for TLS 1.2. Each date or rule is recorded as published, and the library itself carries no date:
* [BSI TR-02102-2](https://www.bsi.bund.de/SharedDocs/Downloads/EN/BSI/Publications/TechGuidelines/TG02102/BSI-TR-02102-2.pdf) (2026-01): TLS 1.2 recommended only until the end of 2031. Followed by `EU_BSI_HYBRID`.
* [NIST SP 800-52r2](https://doi.org/10.6028/NIST.SP.800-52r2): agencies support TLS 1.3 from 2024-01-01, and TLS 1.2 may be disabled. NIST announced a revision on 2026-11-19. Followed by `NIST_FIPS`.
* [NCSC, Using TLS to protect data](https://www.ncsc.gov.uk/guidance/using-tls-to-protect-data) (version 1.2): only TLS 1.3 protects against quantum attacks; plan a migration from TLS 1.2. Followed by `UK_NCSC`.
* Already in the pack: CERT-In CIAD-2026-0063 (TLS 1.3 with `X25519MLKEM768`).

**Checked against the publications.** As the versioning rules allow, these entries are raised in place (new installations receive them; existing installations keep their rows):
* the EU roadmap and its three milestones (NIS Cooperation Group roadmap, Part 1, version 1.1);
* the NCSC migration timelines and their three milestones;
* the RBI Q-SAFE baseline CBOM (by 31 December 2027), the long-term milestone (December 2029), and the crypto-agility requirement (Pillar 3).

A new RBI milestone records the medium-term actions (December 2028).

No setting revisions.

## Importing
```bash
python policy-packs/tools/pack_to_mysql.py policy-packs/core/2026.12.6/pack.json \
       --registry schema/mysql/05_seed_algorithm_registry.sql --strict > policy-packs/core/2026.12.6/pack.mysql.sql
mysql -u <policy-admin> -p < policy-packs/core/2026.12.6/pack.mysql.sql
mysql -u root -p --table < policy-packs/tests/pack_checks.sql
```

Validated on MySQL 8.4, MariaDB 12.3 LTS, and PostgreSQL 19 under the policy-admin role, as a fresh import and as an upgrade through 2026.12.0–2026.12.5 (each final import repeated).
