# Policy Data Pack `pqca-core` 2026.12.5

**Published:** 2026-12-23 · **Supersedes:** [2026.12.4](../2026.12.4/README.md) · **Format:** `pqca-policy-pack/v1`

Version 2026.12.5 contains everything in 2026.12.4 and adds two Indian publications, each checked against the publication itself. No preloaded default changes.

## What Changed

**DST roadmap (new authority and publication).** The Department of Science and Technology's [Report on Quantum-Safe Ecosystem in India: Roadmap to Quantum Resiliency](https://www.dst.gov.in/static/uploads/2026/07/dba5f97fa8f4c8db5ef668306548a470.pdf) (May 2026), from the National Quantum Mission Task Force. Six milestones: critical information infrastructure (government, strategic, defence, power, telecom, transport, and banking, financial services and insurance) builds foundations by 2027, migrates high-priority systems by 2028, and completes adoption by 2029; other enterprises by 2028, 2030, and 2033. Requirements: vendor CBOMs from FY 2027–28, a cryptographic asset repository for every ministry and regulator, no new classical-only deployments from milestone 2, and crypto-agility. The report states that it "does not constitute a legal or regulatory mandate"; it is recorded as advisory.

**CERT-In advisory CIAD-2026-0063 (new publication).** [Advancing Cryptographic Security in the Era of Artificial Intelligence (AI) and Quantum Computing](https://www.cert-in.org.in/s2cMainServlet?pageid=PUBVLNOTES02&VLCODE=CIAD-2026-0063) (4 December 2026), advisory. Requirements: a cryptographic inventory, TLS 1.3 with `X25519MLKEM768` (P-384 key exchange as an interim measure), and cryptographic agility. Its suggested algorithms are recorded as `recommended`: `ML-KEM-1024`, `ML-DSA-87`, `SHA-384`, `SHA-512`. Its other suggestions (AES-256 without a mode, LMS and XMSS, which are not in the registry) are in the publication notes.

**RBI Q-SAFE title corrected.** The report is the *Report of the Expert Committee on Quantum Secure and Adaptive Financial Ecosystem (Q-SAFE) on Quantum Technology* (RBI press release 2026-2027/1676, 9 December 2026). A new publication `RBI Q-SAFE Report` supersedes `RBI Q-SAFE`, with its two milestones and three requirements carried over unchanged (still `secondary_source`: the report PDF was not readable here).

**CERT-In BOM Guidelines v2.0 checked.** Version 2.0 dated 09.07.2025 and Table 8 (p. 44) confirmed in the PDF; the publication and its requirement are now `primary_source`, with the applicability stated in the guidelines (recommended for government, public sector and essential services organizations). As the versioning rules allow, this raises the verification status in place: new installations receive it, existing ones keep their rows.

**RBI profile** also follows the DST roadmap and the CERT-In advisory, as watch items. Its algorithm settings and defaults are unchanged (`ML-KEM-768`, `ML-DSA-65`).

No setting revisions.

## Importing
```bash
python policy-packs/tools/pack_to_mysql.py policy-packs/core/2026.12.5/pack.json \
       --registry schema/mysql/05_seed_algorithm_registry.sql --strict > policy-packs/core/2026.12.5/pack.mysql.sql
mysql -u <policy-admin> -p < policy-packs/core/2026.12.5/pack.mysql.sql
mysql -u root -p --table < policy-packs/tests/pack_checks.sql
```

Validated on MySQL 8.4, MariaDB 12.3 LTS, and PostgreSQL 19 under the policy-admin role, as a fresh import and as an upgrade through 2026.12.0–2026.12.4 (each final import repeated).
