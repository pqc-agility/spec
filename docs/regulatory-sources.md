# Regulatory and standards sources

Status: working register, started 2026-12-28. Every statement on pqcagility.dev about what a
regulator or standards body requires is taken from a source in this register. Policy packs record
the same sources in `publications` and `milestones`, with `verification_status`.

How each entry was read:
* **primary**: the authority's own document, read in full or in the cited section.
* **primary, partial**: the authority's own document, only the cited part read.
* **secondary**: reported by others; not to be stated on the website without "reported".
* **not read**: the document is known but could not be read yet; nothing is taken from it.

Quotes are short and verbatim. Dates are as the document gives them.

## 1. TLS versions

| Jurisdiction | Source | Read | What it says about TLS 1.2 and 1.3 |
| :--- | :--- | :--- | :--- |
| Germany | BSI TR-02102-2, version 2026-01 (2026-01-27) | primary | Table 2: TLS 1.3 "2032+", TLS 1.2 "2031". "TLS 1.3 should be used in preference." "TLS 1.2 is only recommended until the end of 2031, since, based on current knowledge, no quantum-safe key agreement mechanisms will be standardized for TLS 1.2." |
| United States (federal) | NIST SP 800-52 Rev. 2 (August 2019), Section 3.1 | primary | Servers "shall be configured to use TLS 1.2 and should be configured to use TLS 1.3". "Agencies shall support TLS 1.3 by January 1, 2024." "TLS 1.2 may be disabled on servers that support TLS 1.3 if it has been determined that TLS 1.2 is not needed". |
| United States (federal) | NIST, "NIST to Revise SP 800-52 Rev. 2" (2026-11-19) | primary | The revision "will recommend that servers 'may' support, rather than 'should' support, TLS 1.2"; "The CMVP will define a timeline after which cryptographic modules must have a strong justification in order to include TLS 1.2"; "Add support for post-quantum algorithms". No date yet. |
| United States (national security systems) | IETF draft-becker-cnsa2-tls-profile-06 (October 2026, NSA authors) | primary, partial; a draft | A CNSA 2.0 connection is TLS 1.3; a connection "negotiated to TLS version 1.2 or lower cannot be CNSA compliant". Not final. |
| United Kingdom | NCSC, "Using TLS to protect data", version 1.2 (2026-10-15) | primary | "Only TLS 1.3 provides protection against quantum attacks when configured correctly." "If you use TLS 1.2, develop a plan to migrate to TLS 1.3 so you can adopt PQC." Hybrid key agreement "as an interim measure"; clients to offer "X25519MLKEM768 and secp256r1". No end date for TLS 1.2. |
| Canada | CCCS ITSP.40.062, version 3 (January 2025), Section 3 | primary, partial | "we recommend configuring TLS servers and clients to use TLS 1.3." TLS 1.2 "is sufficient if it is required for wider compatibility". End dates, if any, are in ITSP.40.111 (not read). |
| Payment cards | PCI SSC FAQ 1491 (July 2026) | primary | PCI DSS does not name TLS versions; SSL and TLS 1.0/1.1 are not strong cryptography; post-quantum key exchange is "best practice". |
| Payment cards | PCI DSS v4.0.1, requirement 4.2.1 | not read | The PDF is served only after accepting the PCI SSC license agreement in a browser. |
| France | ANSSI, TLS recommendations (ANSSI-PA-035) | not read | The site renders only with JavaScript. |
| Australia | ASD Information Security Manual, "Guidelines for cryptography" (December 2026, first published 03 December 2026) | primary | "Secure Sockets Layer and TLS version 1.2 and earlier are no longer considered suitable for use as an AACP. As such, an organisation implementing TLS should use only the latest version of TLS (i.e. TLS version 1.3)." ISM-1139: "Only the latest version of TLS is used for TLS connections." ISM-1369: AES-GCM for TLS. The strictest TLS rule found. |
| India | CERT-In Advisory CIAD-2026-0063, "Advancing Cryptographic Security in the Era of Artificial Intelligence (AI) and Quantum Computing" (2026-12-04, severity Critical) | primary | Website operators, hosting providers and CAs: "Upgrade TLS servers, load balancers and content delivery networks to TLS 1.3 and enable the hybrid post-quantum key exchange group X25519MLKEM768"; "Enable P-384 for TLS key exchange as an interim measure"; migrate ECDSA P-256 keys "to ECDSA P-384 or higher". All organisations: a cryptographic inventory, time-bound migration, "Ensure cryptographic agility across applications, hardware, firmware, network devices and security solutions", testing of "PQC and hybrid cryptographic implementations". No end date for TLS 1.2. |
| Web browsers (not a regulator) | Chrome Security Team, "Keeping HTTPS connections safe in Chrome" (2026-12-03) | primary | From 15 March 2027 Chrome intends to stop trusting ECDSA P-256 CA keys chaining to the Chrome Root Store; it does not concern TLS versions; private PKIs are not affected. |

**What PQC Agility infers:** no authority sets one end date for TLS 1.2 for everyone. Australia's
ASD already requires TLS 1.3 only; BSI's end of 2031 is the other firm date found. Every source read prefers TLS 1.3, and the UK NCSC and BSI tie that to
post-quantum key exchange, which exists only for TLS 1.3. So the library defaults to TLS 1.3, keeps
TLS 1.2 as a visible opt-out, and leaves deadlines to the policy pack of each regime.

## 2. Post-quantum migration milestones

| Jurisdiction | Source | Read | Milestones |
| :--- | :--- | :--- | :--- |
| European Union | NIS Cooperation Group, "A Coordinated Implementation Roadmap for the Transition to Post-Quantum Cryptography", Part 1, version 1.1 (2025-06-11) | primary | National strategies "by the end of 2026"; high-risk use cases "no later than the end of 2030"; "By 2035, the transition should be completed for as many systems as practically feasible". "quantum-vulnerable public-key mechanisms shall not be used stand-alone after the end of 2030" for high-risk use cases, "after the end of 2035 for medium-risk use cases". Hybrid "whenever feasible and suitable". |
| European Union | Commission Recommendation C(2024) 2393 (2024-04-11) | primary, partial | Calls for a coordinated roadmap; hybrid schemes in public administration and critical infrastructure. |
| European Union | NIS Cooperation Group, "EU Roadmap on PQC – Frequently Asked Questions" (2026-04-15) | primary, partial | Defines hybrid as a post-quantum plus a classical scheme; different guidance for hybrid KEMs and hybrid signatures. |
| United Kingdom | NCSC, "Timelines for migration to post-quantum cryptography" (2025-03-20) | primary | 2028: discovery and initial plan; 2031: highest-priority migrations; 2035: migration complete. |
| India (banking) | RBI, "Q-SAFE Committee Report: Framework for a Quantum Secure and Adaptive Financial Ecosystem" (2026-12-09) | primary | Recommendations timed "Short-term actions - December 2027", "Medium-term actions - December 2028", "Long-term actions - December 2029", aligned with the DST roadmap ("foundations by 2027, high-priority migration by 2028, and full PQC adoption by 2029 for CII sectors, including BFSI"). 4.3.21: "Entities should establish a baseline CBOM for their critical systems no later than December 31, 2027". Workstream table: networks "Test hybrid TLS/VPN" in 2026-2027. Pillar 3 is "Cryptographic Agility and Resilience". No TLS version guidance. |
| India (all sectors) | DST, National Quantum Mission, "Report on Quantum-Safe Ecosystem in India: Roadmap to Quantum Resiliency" (May 2026) | primary | "Milestone 1 – Build Foundations (CII: by 2027, Enterprises: by 2028)", including inventory, PQC/hybrid signatures for critical software, CBOMs in procurement and "mandate CBOM submissions from vendors starting FY 2027–28"; "Milestone 2 – Migrate High-Priority Systems (CII: by 2028, Enterprises: by 2030)", including "no new classical-only deployments" and libraries upgraded to PQC-ready versions; "Milestone 3 – Full PQC Adoption (CII: by 2029, Enterprises: by 2033)". Crypto-agility as "a guiding principle". BFSI is a CII sector on the accelerated track. |
| Canada (federal) | CCCS, "Roadmap for the migration to post-quantum cryptography for the Government of Canada (ITSM.40.001)" (June 2025, effective 2025-06-23) | primary | "April 2026: Develop an initial departmental PQC migration plan"; annual progress reports; "End of 2031: Completion of PQC migration of high priority systems"; "End of 2035: Completion of PQC migration of remaining systems", meaning quantum-vulnerable algorithms "disabled, isolated or tunnelled". No algorithms or TLS versions named (see ITSP.40.111 and ITSP.40.062). |
| India | CERT-In, "Technical Guidelines on SBOM, QBOM & CBOM, AIBOM and HBOM", version 2.0 (2025-07-09) | primary, partial | Section 8 and Tables 8 and 9 set the minimum elements of a CBOM; for algorithms: name, asset type, primitive, mode, crypto functions, classical security level, OID; for keys: name, asset type, id, state and more. These match CycloneDX 1.6 cryptographic properties. |
| Australia (finance) | APRA, as reported by RBI Q-SAFE | secondary | Transition plans by end-2026, critical systems from 2028, migration complete by 2030, "in line with Australian Signals Directorate (ASD) milestones". |
| G7 | G7 Cybersecurity Working Group, "Preparing for the Post-Quantum Era: A Call to Action" (September 2026) | primary | No dates and no TLS guidance. Organisations "should begin planning their PQC transition now and should aim to complete their transitions within any the timelines set out by their national cybersecurity authorities"; inventory, dependencies, a phased and risk-based plan; PQC as "a foreseeable evolution of cryptographic best practices rather than a standalone compliance obligation". |
| Canada (federal) | CCCS, "Cryptographic algorithms for UNCLASSIFIED, PROTECTED A, and PROTECTED B information (ITSP.40.111)", version 5 (effective 2026-05-29) | primary, partial (verbatim to Section 11.1) | ML-KEM (512, 768, 1024), ML-DSA (44, 65, 87) and SLH-DSA are recommended, with no preferred parameter set; ML-KEM "will replace" RSA, FFC and ECC key establishment "for most use cases". RSA, FFC DH, ECC CDH, ECDSA and EdDSA "without a post-quantum ... scheme should be phased out by the end of 2035"; P-224, binary curves, DSA, SHA-224 and SHA3-224 by the end of 2030; RSA and FFC at least 3072 bits by the end of 2030. AES-128, 192 and 256; CTR, CBC, GCM, CCM; SHA-2 and SHA-3; HMAC and KMAC with keys of at least 128 bits by the end of 2030. Hybrid schemes are not mentioned. |
| Australia | ASD ISM, "Guidelines for cryptography" (December 2026) | primary | ML-KEM-768 and ML-KEM-1024 approved, "preferably ML-KEM-1024" (ISM-1995); ML-DSA-65 and ML-DSA-87, "preferably ML-DSA-87" (ISM-1991); "ML-KEM-768 will not be approved beyond 2030", likewise ML-DSA-65; ECDH, ECDSA, RSA and DH "will not be approved beyond 2030"; "SHA-224 and SHA-256 will not be approved beyond 2030"; AES-128 and AES-192 likewise; HMAC-SHA256 likewise (IPsec section). SHA-3 and SHAKE approved only inside ML-DSA and ML-KEM. Hybrid schemes: "not recommended; however, it is not prohibited"; ISM-1996: at least one component is ASD-approved. ISM-1917: new libraries "ensure support for the use of ML-DSA-87, ML-KEM-1024, SHA-384, SHA-512 and AES-256 by no later than 2030". ISM-2073: a PQC transition plan. |
| United States | NIST IR 8547; CNSA 2.0 | see policy pack `core/2026.12.6` | Recorded with their verification status in the pack. |

## 3. What these sources mean for PQC Agility

* **Regimes disagree on algorithms, not only on dates.** The EU roadmap and the UK NCSC recommend
  post-quantum hybrid schemes during the transition; Australia's ASD does not recommend them and
  prefers pure ML-KEM-1024 and ML-DSA-87. A single built-in default cannot satisfy both; this is
  the case for algorithms chosen by policy.
* **Canada differs from Australia.** CCCS ITSP.40.111 keeps ML-KEM-768, ML-DSA-65 and SHA-256
  without an end date and phases out traditional algorithms used *without* a post-quantum scheme
  by 2035, which allows post-quantum hybrid schemes; ASD prefers the 1024 and 87 sets and ends the
  768 and 65 sets after 2030.
* **An ASD profile.** The library already offers ML-KEM-1024, ML-DSA-87,
  AES-256, SHA-384 and SHA-512 (ISM-1917); policy pack 2026.12.6 adds the profile `AU_ASD` with them as
  defaults and the end-2030 rules for ML-KEM-768, ML-DSA-65, SHA-256 and HMAC-SHA256. Pack 2026.12.6 also adds `CA_CCCS`.
* **Fixed SHA-256 uses, to review for 2030.** Some uses are fixed by the `v1` formats or the schema,
  not chosen by policy: HKDF-SHA-256 inside the formats, and the public key fingerprint
  (`public_key_fingerprint`, SHA-256 in hex, without an algorithm label). Under ASD's rules SHA-256
  is not approved for general-purpose use beyond 2030. Each is a question for the next format
  version and for the expert review, not a change now.
* **TLS.** ASD requires TLS 1.3 only; CERT-In advises TLS 1.3 with X25519MLKEM768, the library's default; BSI ends TLS 1.2 after 2031; others prefer TLS 1.3 without
  an end date. A per-regime milestone in the policy pack covers all of them.

## 4. Still to read

* PCI DSS v4.0.1 (requirement 4.2.1): the PCI SSC document library asks for a registration form before download; until then, PCI SSC FAQ 1491 is the source.
* ANSSI TLS recommendations and PQC position papers: need downloaded copies.
* ASD ISM (December 2026 edition, https://www.cyber.gov.au/ism/2026-12): the chapter "Guidelines for cryptography".
* RBI IT and cyber security directions.
* CERT-In Section 70B directions; the CERT-In and SISA white paper "Transitioning to Quantum Cyber Readiness" (July 2025).
* Compare `export_cbom` field by field with CERT-In Table 9.
* ENISA guidance on TLS, if any.
