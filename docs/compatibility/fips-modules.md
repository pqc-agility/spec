# FIPS 140-3 Validated Modules with Post-Quantum Algorithms

**Status:** informative reference data, **as of December 2026**.
**Companion to:** [Blueprint v8.2](../pqc_cryptographic_agility_architecture_blueprint_v8_2.md), Section 6.2.

## 1. What FIPS 140 Validation Means
FIPS 140-3 validation is a certificate issued by NIST's Cryptographic Module Validation Program (CMVP) for **one specific build of one cryptographic module**, within a defined boundary and operating environment. It is a conformance and assurance process, not a judgement of code quality. Many widely trusted libraries (for example, libsodium and the RustCrypto crates) are not validated simply because no validation has been undertaken for them; such libraries remain suitable for deployments that do not require validated modules.

Validation applies to the **module**, not to a programming language. A Rust, Java, or Go application uses validated cryptography when it calls a validated module through its approved interface.

## 2. Modules Relevant to this Blueprint

| Module | Certificate | PQC inside the validated scope | Coverage of the NIST profile |
| :--- | :--- | :--- | :--- |
| **OpenSSL FIPS Provider 3.5.9** | CMVP **#5586**, issued 13 November 2026, Level 1 | ML-KEM (KeyGen, Encap/Decap); ML-DSA and SLH-DSA (KeyGen, SigGen, SigVer), per the published security policy | Complete: also provides AES-256-CTR, HMAC-SHA-2, HKDF, KMAC, SHA-2 |
| **AWS-LC FIPS 3.0** | Validated mid-2026 (sources cite #5298 and #5314, possibly the dynamic and static builds) | ML-KEM | Partial: ML-DSA is in later AWS-LC FIPS modules (4.0 / 5.0) submitted for validation |
| **Go Cryptographic Module v1.26.0** | CMVP **#5581** (reported November 2026) | ML-KEM; ML-DSA-44/65/87 | Key establishment and signatures; select with `GOFIPS140=v1.26.0` (`GOFIPS140=certified` still selects v1.0.0, which lacks ML-DSA) |
| **Go Cryptographic Module v1.0.0** | CMVP #5247 | ML-KEM | Key establishment only |
| **Bouncy Castle FIPS Java 2.1.1** | CMVP #4943 | *Unconfirmed* whether PQC is inside the approved boundary | Check the module's security policy |
| **Windows CNG / SymCrypt** | — | *Not found* | Unknown |
| **Apple corecrypto** | — | *Not checked* | Unknown |

Certificate numbers and dates above combine primary sources (CMVP security policies) with secondary reports. **Confirm each entry on the [NIST CMVP validated modules search](https://csrc.nist.gov/projects/cryptographic-module-validation-program/validated-modules/search) before relying on it**, including the tested operating environments.

### Observed in Testing
Observations from the `pqc-agility-rust` test suites, which run against these modules; they complement, and never replace, the security policies.

| Module (build) | Offered with FIPS enforced | Not offered | Notes |
| :--- | :--- | :--- | :--- |
| **OpenSSL FIPS Provider 3.5.9**, built from source with `enable-fips` and `fipsinstall`, `default_properties = fips=yes` | ML-KEM-768/1024, ML-DSA-65/87 (context strings accepted), SLH-DSA-SHA2-128s/192s/256s, AES-256-CTR, AES-256 key wrap, HMAC-SHA-2, KMAC256, HKDF, SHA-2, SHAKE256, Ed25519, Ed448, ECDSA P-384 | X25519 | Passes the NIST ACVP and RFC 10073 vectors in the conformance suite with the FIPS provider enforced |
| **AWS-LC FIPS module** (`aws-lc-rs` with the `fips` feature) | ML-KEM, AES, HMAC, HKDF, AES key wrap, SHA-2; ML-DSA without context strings | ML-DSA context strings (RFC 10073 composites) | ML-DSA is not claimed as validated (Section 2) |

## 3. Post-quantum hybrid Schemes in FIPS Mode
NIST IR 8547 (§3.2) allows a post-quantum hybrid key-establishment mode or dual signature to be FIPS 140-validated when at least one component is NIST-approved. A post-quantum hybrid `X25519MLKEM768` KEM or a composite `MLDSA65-Ed25519-SHA512` signature can therefore be used in FIPS mode, provided the ML-KEM or ML-DSA component runs inside the validated module.

## 4. Sources
* [OpenSSL FIPS Provider security policy, CMVP #5586](https://csrc.nist.gov/CSRC/media/projects/cryptographic-module-validation-program/documents/security-policies/140sp5586.pdf)
* [Cosmian KMS issue referencing CMVP #5586](https://github.com/Cosmian/kms/issues/1502)
* [AWS Security Blog — PQC updates with AWS-LC](https://aws.amazon.com/blogs/security/make-post-quantum-cryptography-updates-routine-with-aws-lc/)
* [AWS-LC and s2n-tls FIPS timeline](https://hidekazu-konishi.com/entry/aws_lc_and_s2n_tls_history_and_timeline.html)
* [Go FIPS 140-3 compliance](https://go.dev/doc/security/fips140)
* [Bouncy Castle specifications](https://www.bouncycastle.org/specifications.html)
* [NIST IR 8547](https://nvlpubs.nist.gov/nistpubs/ir/2026/NIST.IR.8547.pdf)
