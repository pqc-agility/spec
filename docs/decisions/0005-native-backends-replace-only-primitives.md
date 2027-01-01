# 0005. Native backends replace only cryptographic primitives

* Status: accepted
* Decision date-time: 2026-12-30 (time not recorded); the Rust core as default backend from
  2026-12-25
* Documented date-time: 2027-01-01T03:50Z
* Decided by: the project author; drafted with AI assistance

## Situation

Language runtimes are adding post-quantum algorithms (Java from JDK 24, Node.js through OpenSSL
3.5). Using them avoids shipping a native library where the runtime already has the algorithm,
and lets an organization use its runtime's validated module. But the library also keeps shared
state: provisioning, the audit and erasure chains, checkpoints, holds, the replay, the key change
check and identifiers, where two implementations must agree on every byte and every lock.

## Options considered

### A. Native backends replace the whole library in that language
Pros: no native library at all. Cons: two implementations of shared state that must agree on
every byte and lock; every change made twice; drift in chains is a security failure.

### B. Native backends replace only the cryptographic primitives of data operations; everything with shared state stays in the Rust core
Pros: one implementation of shared state; the native part is small and checked by vectors.
Cons: the Rust core is still shipped; two code paths for primitives to test.

## Decision

Option B. The Rust core is the default (`crypto.backend = core`); native implementations are
enabled per algorithm by configuration, and only where the implementation and its dependencies
are validated. Any other implementation of shared state must match the vectors.

## Consequences

* Cross-backend tests: values written by one backend open with the other.
* The specification is checked with native-backend experience before its first tag.

## Where it is implemented

Blueprint Section 6.4 (changes 97 and 105); language-packages.md.
