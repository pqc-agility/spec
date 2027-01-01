# 0002. Two steps: encrypt, then sign or MAC; verify before decrypt

* Status: accepted
* Decision date-time: 2026-12-18 (in Blueprint v8.2; time not recorded)
* Documented date-time: 2027-01-01T03:50Z
* Decided by: the project author (from his published design); drafted with AI assistance

## Situation

Values are protected in databases, files, logs and messages. Some readers must decrypt; others
(auditors, receivers, verify-only services) must only check who wrote a value and that it is
unchanged. Keys for secrecy and for integrity are rotated, revoked and audited on their own
schedules.

## Options considered

### A. A single-step AEAD (AES-GCM, ChaCha20-Poly1305)
Pros: one key, one pass, widely available. Cons: the key that decrypts also forges; integrity
cannot be checked without the decryption key; no public-key signature for non-repudiation; a
nonce reused under GCM breaks both properties at once.

### B. Encrypt (AES-256-CTR), then sign or MAC the ciphertext and its context with a separate key; verify before decrypting
Pros: independent key lifecycles; verify-only readers; signatures (ML-DSA) give proof of origin;
the context (table, column, row, key version) is bound by the signed input. Cons: two keys and
two passes; longer stored values; the implementation must never decrypt unverified data.

## Decision

Option B, with verification always before decryption, so a changed or moved value is refused
before any plaintext exists.

## Consequences

* Three key tables in lock-step versions (encryption, signature, blind index).
* Stored values carry a signature or MAC; the size cost is documented.
* The canonical signed input is normative and covered by vectors.

## Where it is implemented

Blueprint Sections 2 and 9; the core's `crypto_core` and `signed_inputs`; conformance vectors
`canonical-v1.json`.
