# Runtime & Provider Compatibility Matrix

**Status:** informative reference data, **as of December 2026**.
**Companion to:** [Blueprint v8.2](../pqc_cryptographic_agility_architecture_blueprint_v8_2.md), Section 6.1.

Post-quantum support differs widely between languages, runtimes, and cryptographic libraries, and it changes every few months. This document is therefore maintained separately from the specification. The specification's rules do not depend on it: at startup, the library detects the providers actually available and refuses to start if the metadata store references an algorithm that is not available (Blueprint Section 6.1). **The startup capability check is authoritative; this matrix is a planning aid.**

Entries marked *unconfirmed* could not be verified against a primary source at the time of writing. Verify all versions against the vendor's current documentation before relying on them.

---

## 1. Language Runtimes

| Language / runtime | ML-KEM | ML-DSA | SLH-DSA | Composite ML-DSA (RFC 10073) | Minimum version & backend | FIPS-validated path (see [FIPS modules](fips-modules.md)) | Suggested integration path |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Java** (also Kotlin, Scala, other JVM languages) | Yes | Yes | Via Bouncy Castle | Via Bouncy Castle | JDK 24+ (JEP 496 ML-KEM, JEP 497 ML-DSA); post-quantum hybrid TLS key exchange in JDK 27 (JEP 527) | Bouncy Castle FIPS Java (PQC inside the validated boundary *unconfirmed*); or the Rust core with a validated backend | Native, or Rust core via the C ABI (Panama FFM, Java 22+; JNI earlier) |
| **.NET** (C#, F#, VB.NET) | Yes | Yes (experimental) | Yes (experimental) | `CompositeMLDsa` (experimental) | .NET 10. Windows 11 24H2 / Windows Server 2025 (CNG with PQC support), or Linux with OpenSSL 3.5+. **No PQC on macOS.** Check `MLKem.IsSupported`, `MLDsa.IsSupported`, `SlhDsa.IsSupported`. | OpenSSL FIPS provider on Linux | Native, or Rust core via the C ABI (P/Invoke) |
| **Node.js / TypeScript** | Yes (`crypto.encapsulate` / `decapsulate`) | Yes | Yes (reported) | Not built in | 24.7+; official builds bundle OpenSSL 3.5 (since 24.5.0 and 22.20.0 LTS). Linked builds need system OpenSSL 3.5+. | Node.js built against the OpenSSL FIPS provider | Native, or Rust core via the C ABI (N-API addon or FFI library) |
| **Python** | Yes (ML-KEM-768/1024) | Yes | **No** (tracked separately) | No | `cryptography` 48.0+ (OpenSSL 3.5 backend) | OpenSSL FIPS provider | Native for ML-KEM/ML-DSA; Rust core via the C ABI (`cffi`, package `pqc-agility`) for SLH-DSA and composite |
| **Go** | Yes (`crypto/mlkem`) | Yes (`crypto/mldsa`) | **No** | No | Go 1.24+ (ML-KEM), Go 1.26+ (ML-DSA) | Go Cryptographic Module v1.26.0 (`GOFIPS140=v1.26.0`) | Native; Rust core via the C ABI (cgo) for SLH-DSA and composite |
| **Rust** | Yes | Yes | Yes | Partial | `aws-lc-rs`, the `openssl` crate (OpenSSL 3.5+), or RustCrypto (`ml-kem`, `ml-dsa`, `slh-dsa`) | `aws-lc-rs` with the `fips` feature, or the `openssl` crate with the OpenSSL FIPS provider | Native (the Rust core itself) |
| **PHP** | **Not in core** | **Not in core** | — | — | Extensions: `paragonie/ext-pqcrypto` (Rust/RustCrypto); liboqs via FFI or `ext-oqs` | Rust core with a validated backend | **Rust core via the C ABI (PHP FFI)** |
| **Ruby** | *Unconfirmed* | *Unconfirmed* | — | — | Depends on the OpenSSL build behind the `openssl` gem | Rust core with a validated backend | Rust core via the C ABI (Ruby FFI) |
| **Swift** (Apple platforms) | Yes (768/1024) | Yes (65/87) | No | Post-quantum hybrid ML-DSA + EC shown in sample code | CryptoKit in iOS / iPadOS / macOS / tvOS / watchOS 26; also X-Wing post-quantum hybrid KEM | Apple corecrypto (*check status*) | Native |
| **C / C++** | Yes | Yes | Yes | Via library | OpenSSL 3.5+, AWS-LC, BoringSSL, liboqs | OpenSSL FIPS provider, AWS-LC FIPS | Native |

### 1.1 Native Coverage of the Preloaded Profile Defaults

Each language package installs with the Rust core, which serves every algorithm below and is the default backend (Blueprint Section 6.4). This table shows how much a runtime could serve natively, for developers who enable native implementations by configuration. The defaults of the preloaded profiles need, for `nist_default` (NIST_FIPS, RBI, UK_NCSC, SG_CSA_MAS): AES-256-CTR, ML-KEM-768, ML-DSA-65, HMAC-SHA512, HKDF-SHA-256, AES-256-KW, SHA-512; for `hybrid_lattice` (EU_BSI_HYBRID): additionally the post-quantum hybrid `X25519MLKEM768` and the composite `MLDSA65-Ed25519-SHA512` (RFC 10073). A composite or post-quantum hybrid can be assembled by the language package from its components when the runtime offers both; that construction is held to the same conformance vectors.

| Language | `nist_default` natively | `hybrid_lattice` natively | Only through the core |
| :--- | :--- | :--- | :--- |
| Java (JDK 24+) | Yes (AES key wrap: `AESWrap`) | Yes, assembling the composite and post-quantum hybrid from JDK primitives (Ed25519, X25519, ML-DSA, ML-KEM) | SLH-DSA without Bouncy Castle; a validated module path |
| .NET 10 (Windows, Linux) | Yes, except AES key wrap (*unconfirmed* in the base class library) | Composite via `CompositeMLDsa` (experimental); X25519 *unconfirmed* | macOS; AES key wrap if absent |
| Node.js 24.7+ | Yes (AES key wrap: `id-aes256-wrap`) | Yes, assembling composite and post-quantum hybrid from `node:crypto` primitives | A validated module path when Node.js is not built against a FIPS provider |
| Python (`cryptography` 48+) | Yes (AES key wrap: `aes_key_wrap`) | Yes, assembling composite and post-quantum hybrid from `cryptography` primitives | SLH-DSA |
| Go 1.26+ | Yes, except AES key wrap (not in the standard library) | Yes, assembling composite and post-quantum hybrid from standard-library primitives | SLH-DSA; AES key wrap |
| PHP | **No**: no ML-DSA-65 natively (`sodium_compat` offers ML-DSA-44, Category 2, outside the registry) | **No** | ML-DSA-65/87, SLH-DSA, composites |
| Ruby | **No** (native PQC *unconfirmed*) | **No** | Everything post-quantum |

Startup reports the effective algorithm set and the backend serving each algorithm, so a gap shows up before the first request, never during one.

**Observations:**
* Java, .NET, Node.js, and Go can use native PQC for most needs.
* **PHP and Ruby** rely on the Rust core for PQC.
* **SLH-DSA is missing from Python and Go** standard offerings; composite ML-DSA is built into .NET only (experimental).
* The dual-path design (single-language native or shared Rust core, Blueprint Section 6.1) exists precisely because of this uneven support.

---

## 2. Cryptographic Providers by Algorithm

| Algorithm | OpenSSL 3.5+ | AWS-LC | libsodium | liboqs / oqsprovider | RustCrypto | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `AES-256-CTR` | Yes | Yes | No | — | Yes | |
| `XCHACHA20` | **No** | No | Yes | — | Yes | Disabled in every preloaded policy profile |
| `ML-KEM-768/1024` | Yes | Yes | No | Yes | Yes | |
| Post-quantum hybrid `X25519MLKEM768` | Yes | Yes | No | Composed | Composed | Application-layer use requires `KEM_DEK:v1` derivation (Blueprint Section 9.2) |
| `ML-DSA-65/87` | Yes | Yes (`aws-lc-rs`: unstable feature) | No | Yes | Yes | |
| `SLH-DSA` | Yes | *Unconfirmed* | No | Yes | Yes | |
| Composite `MLDSA65-Ed25519-SHA512` (RFC 10073) | Composed | Composed | — | — | Composed | Built in to .NET 10 (experimental) and Bouncy Castle |
| `HQC-KEM` | No | No | No | Yes | — | Not yet a published FIPS |
| `Ed25519` | Yes | Yes | Yes | — | Yes | Not built in to .NET (use Bouncy Castle or NSec — *unconfirmed*) |
| `HKDF-SHA-256` | Yes | Yes | Yes | — | Yes | Built in to .NET 5+, Go 1.24+, Node.js; Java via the KDF API or Bouncy Castle |
| `HMAC-SHA256/384/512` | Yes | Yes | SHA-256/512 | — | Yes | |
| `KMAC256` | Yes | *Unconfirmed* | No | — | Yes | |

---

## 3. Sources
* .NET: [Post-Quantum Cryptography in .NET (.NET Blog)](https://devblogs.microsoft.com/dotnet/post-quantum-cryptography-in-dotnet/)
* Java: [JEP 496 / 497 overview (Baeldung)](https://www.baeldung.com/java-quantum-resistant-ml-kem-ml-dsa); [Post-quantum hybrid TLS in JDK 27](https://ankurm.com/post-quantum-cryptography-java-ml-kem-ml-dsa-hybrid-tls/)
* Node.js: [nodejs/node PR #59259](https://github.com/nodejs/node/pull/59259); [Node.js PQC status](https://hadamard.com/post-quantum-tracker/nodejs/)
* Python: [pyca/cryptography PQC tracking issue #14690](https://github.com/pyca/cryptography/issues/14690)
* Go: [crypto/mldsa](https://pkg.go.dev/crypto/mldsa); [Go FIPS 140-3 compliance](https://go.dev/doc/security/fips140)
* PHP: [paragonie/ext-pqcrypto](https://packagist.org/packages/paragonie/ext-pqcrypto); [secudoc/php-liboqs](https://github.com/secudoc/php-liboqs)
* Swift: [Apple CryptoKit — quantum-secure workflows](https://developer.apple.com/tutorials/data/documentation/cryptokit/enhancing-your-app-s-privacy-and-security-with-quantum-secure-workflows.md)
* Bouncy Castle: [Specifications](https://www.bouncycastle.org/specifications.html)
