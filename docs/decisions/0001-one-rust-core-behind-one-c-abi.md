# 0001. One Rust core behind one C ABI for every language

* Status: accepted
* Decision date-time: 2026-12-18 (first recorded in Blueprint v8.2; time not recorded); Python
  binding form confirmed 2026-12-20
* Documented date-time: 2027-01-01T03:50Z
* Decided by: the project author; drafted with AI assistance

## Situation

The library must behave the same in Rust, Python, PHP, Node.js, Java and later .NET, Go, C and
C++: the same byte formats, the same refusals, the same key lifecycle. Each value written in one
language must open in every other. Cryptographic code is the part where two implementations
drift most easily, and every boundary between a host language and native code must be secured,
memory-checked and kept stable.

## Options considered

### A. A separate implementation per language
Pros: idiomatic, no native library to install. Cons: as many implementations of formats, chains
and locks as there are languages; every change made many times; drift found only by vectors.

### B. One Rust core with a binding per language through that language's own bridge (PyO3, napi-rs, JNI)
Pros: idiomatic bindings, fast calls. Cons: one bridge per language to secure and keep stable;
each bridge exposes a different surface; more unsafe code.

### C. One Rust core behind one C ABI, with named JSON operations; each language calls the C ABI through its standard FFI (cffi, PHP FFI, Node FFI, JNA, later FFM)
Pros: one boundary to secure, fuzz and memory-check; new features as new named operations
without ABI changes; the same surface for every language. Cons: JSON encoding costs some
throughput; a native library must be shipped and verified per platform.

## Decision

Option C. One boundary is easier to keep correct than many, and the named JSON operations let
the surface grow without breaking the ABI.

## Consequences

* Every language package ships the signed native library for its platforms, and an installer or
  package checks it.
* The C ABI is fuzzed (`core_requests`) and checked under sanitizers and Valgrind.
* Native implementations in a language are added beside the core, not instead of it (see
  [0005](0005-native-backends-replace-only-primitives.md)).
* The JSON cost is measured on the Performance page; it is small next to the cryptography.

## Where it is implemented

Blueprint Section 6.4 (change 85); `crates/pqc-agility-ffi` and `include/pqc_agility.h` in
pqc-agility-rust; the language packages.
