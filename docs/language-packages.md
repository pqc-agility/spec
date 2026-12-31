# Language Packages: Template and Conventions

**Status:** normative for every PQC Agility language package. **Companion to:** [Blueprint v8.2](pqc_cryptographic_agility_architecture_blueprint_v8_2.md), Section 6.4; [interface contracts](../interfaces/contracts.md).

PQC Agility is delivered as one library per programming language, each with the same API, configuration, byte formats, and policy behaviour. This document is the template each language follows, so that every new language repeats a proven approach instead of inventing its own. The Python package is the reference.

---

## 1. What a Language Package Is

* **PQC Agility for \<language\>** is a *library* that applications (and other libraries) use. It is never the application.
* It has **one API** and two settings (Blueprint Section 6.4):
  * `crypto.backend`: `native` (the runtime's own cryptography), `core` (the Rust core through the C ABI), or `auto` (per algorithm, in a provider order; per-algorithm pins allowed);
  * `io`: `native` (the language's own database drivers, secrets-store SDKs, and concurrency model) or `rust` (the Rust adapters behind the C ABI).
* **Installation:** every package installs with the Rust core (its C library for the platform), which is the default backend: the most algorithms and, in most workloads, the highest throughput. Native implementations are optional, offered only for algorithms the runtime has, and enabled by the application developer in the configuration (`algorithm_backends`, or `backend: native` / `auto`). Application code is the same whichever backend runs an algorithm.
* **Same outcome:** a native implementation gives the core's output for the same input and steps in the same order: byte for byte with the same randomness ([`core-operations-v1`](../conformance/vectors/core-operations-v1.json)), and with real randomness each opens or verifies what the other produced, with the same content, and both refuse the same invalid inputs with the same reason. An algorithm is offered natively only after it passes both.
* **Overrides never widen what is allowed:** the effective algorithm set is the registry ∩ the assigned policy profiles (including the minimum security category) ∩ what the installed backends serve. A missing pinned or required backend fails startup; startup reports which backend serves each algorithm.

### Ways to consume

| Consumer | How |
| :--- | :--- |
| Rust applications and libraries | The Rust crates directly (`pqc-agility-core` and the adapter crates) |
| Applications in other languages | PQC Agility for their language |
| Libraries and frameworks | Integrations built on the language package (ORM field types, framework starters), in their own repositories |
| Operating-system distributions | Packaged stable releases (later): for example `python3-pqc-agility`, `libpqc-agility0`, `libpqc-agility-dev` |

## 2. Naming

| Ecosystem | Repository | Package | Import / namespace |
| :--- | :--- | :--- | :--- |
| Rust | `pqc-agility/pqc-agility-rust` (renamed from `core-rust` on 2026-12-21) | `pqc-agility-core`, `pqc-agility-store-postgres`, … (crates.io) | `pqc_agility_core` |
| Python | `pqc-agility/pqc-agility-python` | `pqc-agility` (PyPI) | `pqc_agility` |
| Java | `pqc-agility/pqc-agility-java` | `dev.pqcagility:pqc-agility` (Maven Central) | `dev.pqcagility` |
| .NET | `pqc-agility/pqc-agility-dotnet` | `PqcAgility` (NuGet) | `PqcAgility` |
| Node.js | `pqc-agility/pqc-agility-node` | `@pqc-agility/pqc-agility` (npm) | `@pqc-agility/pqc-agility` |
| Go | `pqc-agility/pqc-agility-go` | module `pqcagility.dev/go` | `pqcagility` |
| PHP | `pqc-agility/pqc-agility-php` | `pqc-agility/pqc-agility` (Packagist) | `PqcAgility\` |

* The product is written **PQC Agility**; the domain is `pqcagility.dev`. Display names are "PQC Agility for Python", "PQC Agility for Java", and so on.
* The domain backs the Maven namespace (`dev.pqcagility`, verified by a DNS TXT record) and the Go vanity import path (`pqcagility.dev/go`).
* Registry organizations (npm `@pqc-agility`, NuGet prefix reservation, PyPI organization, Maven namespace) are created before the first release; names are secured by publishing the real beta, not placeholders.

## 3. Repository Layout

```text
pqc-agility-<language>/
  README.md               quick start, installation tiers, configuration, support matrix
  SECURITY.md             private vulnerability reporting
  spec/                   pqc-agility/spec as a git submodule, pinned (conformance vectors, schemas, policy packs)
  src/…                   the package: API, configuration, startup capability check
    backends/native/      formats and rules + cryptography from the runtime
    backends/core/        loader for the Rust core's C ABI (optional component)
    io/                   metadata store, secrets store, key wrapping, policy (native I/O)
  tests/
    conformance/          runs spec/conformance vectors against every backend
    adapters/             adapter scenarios (spec/conformance/adapters) against real databases in CI
  benchmarks/
  .github/workflows/      CI: unit, conformance, adapters, supply chain, packaging, release
```

The core component never vendors Rust source: it downloads the signed, per-platform C library from a release of the Rust repository, pinned by version and hash.

## 4. What Each Layer Must Do

| Layer | Native implementation obligations | Verified by |
| :--- | :--- | :--- |
| Formats and rules | Canonical encoding, signed inputs, envelopes, denylist, verify-before-decrypt, size limits, identifier layout (UUIDv7, 26-bit counter) | `spec/conformance/vectors/*` byte for byte |
| Cryptography | Only registry algorithms; composites and hybrids assembled from components exactly as RFC 10073 and Section 9 specify | Conformance vectors; ACVP where the runtime allows |
| I/O | Repository ports of the contracts; prepared statements only; history, audit chain, and locking rules as the reference adapters | `spec/conformance/adapters/adapter-scenarios-v1.json` (port and store scenarios) |
| Policy | Snapshot loading, resolution, new-key checks (status and minimum security category), findings | `spec/conformance/vectors/policy-resolution-v1.json` |

The `core` backend gets formats, rules, and cryptography from the Rust core; with `io = native` it uses the C ABI's sans-I/O form (`pqca_core_*`), with `io = rust` the engine form (`pqca_engine_*`). A native backend running `auto` delegates individual algorithms through the provider form on the same core handle.

### The binding as an adapter

A binding is the inbound adapter for the C ABI ([interface contracts, Section 4.6](../interfaces/contracts.md#46-inbound-port-the-c-abi)). Every binding has the same three layers, so each rule lives in one known place in every language:

| Layer | In Node.js | In Python | In PHP | In Java |
| :--- | :--- | :--- | :--- | :--- |
| Loader: find the library, check its SHA-256, declare the functions | `src/ffi.js` | `_ffi.py` | `Library.php` | `NativeLib.java` |
| Boundary: handles, the operation list, writing requests, the adapter's refusals, reading answers, errors | `Handle` in `src/index.js` | `_Handle` in `__init__.py` | `Handle.php` | `Handle.java` (with `Json.java`) |
| Facades: the language's API | `Engine`, `Provisioning`, `Erasure`, `Core` | the same | the same | the same |

* **The core judges every request.** The boundary refuses only the five conditions of the contract, in its order, with its exact reasons and messages; facades build plain requests and refuse nothing the core judges.
* **Answers** are read with the language's own JSON reader (the core writes valid I-JSON). A binding with a reader of its own (Java) passes [`json-text-v1`](../conformance/vectors/json-text-v1.json) exactly.
* **Proof:** every binding runs [`binding-requests-v1`](../conformance/bindings/binding-requests-v1.json) in CI from its `rust/spec` submodule, mapping each case to its own values and naming the cases its language cannot express.
* A new language (.NET, Go) starts from these three layers and these suites.

## 5. Configuration

* One deployment configuration format for every language: [`deployment-config-v1.schema.json`](../interfaces/schemas/deployment-config-v1.schema.json), with [valid and invalid examples](../interfaces/examples/deployment/) checked in CI: profile, `crypto`, `io`, database (kind, `env_prefix`, authentication method), secrets store, key wrapping, cache, provisioning. The file holds no secrets and nothing environment-specific: hosts, credentials, and tokens come from environment variables named by each `env_prefix`, so one file serves every environment.
* Options an implementation does not yet provide are refused at startup by name, never ignored.
* Precedence: library defaults, then the deployment configuration, then a small set of environment variables (`PQCA_CRYPTO_BACKEND`).
* Credentials never appear in configuration text: password files, environment variables, workload identity (Kubernetes service accounts, cloud instance and workload roles), or short-lived database credentials from a secrets store.
* The development secrets store requires `"profile": "development"`.

### Backend map (design agreed 2026-12-30; not implemented yet)

Each installation has a backend map: which implementation runs each algorithm. The settings in
the Blueprint (Section 6.4: `crypto.backend`, `algorithm_backends`, `core_providers`) are its
first part; the rest arrives with the first native backend, and the configuration schema gains
these settings then.

* **Two levels.** The package uses `core` (the Rust core through the C ABI) or `native` (the
  runtime's own cryptography). Inside each, a library does the work:

  | Backend | Libraries |
  | :--- | :--- |
  | `core` | AWS-LC (C), OpenSSL (C), RustCrypto (pure Rust) |
  | `native`, Node.js | `node:crypto` (OpenSSL, C) |
  | `native`, Python | `cryptography` (OpenSSL, C) |
  | `native`, Java | the JDK's providers (pure Java) |
  | `native`, PHP | `openssl` and `sodium` (C) |

  A C library integrated directly by a package would be one more entry in the map.
* **The developer chooses, per algorithm.** Reasons differ: performance, scale, reliability, or a
  known bug in one implementation that is not fixed yet. Each choice is one of:
  * `prefer`: use this implementation; if it is not available, use the core and warn at startup,
    naming the algorithm and what is missing;
  * `require`: use this implementation or refuse to start, naming the missing prerequisite (as
    `algorithm_backends` pins do today).
* **Exclusions.** An implementation can be excluded by backend, library and version range, set by
  the developer or shipped in the signed policy pack (for example, a library version with a known
  bug). An excluded implementation is never chosen; a `require` for it refuses to start.
* **Defaults.** Where only one implementation serves an algorithm, it is selected and reported.
  The core is always the fallback, and always installed.
* **Profiles and policy state requirements, not implementations** (algorithms, minimum security
  category, validated module). The backend map picks an implementation that meets them; it never
  widens what is allowed.
* **Same results.** Every implementation in the map gives byte-identical results for the core's
  reference values ([`core-operations-v1`](../conformance/vectors/core-operations-v1.json)), and
  each opens and verifies what the others produced (Section 8).
* **Prerequisites differ by language** and are checked at startup:
  * Node.js native: Node.js linked to OpenSSL 3.5 or later. FIPS mode is needed only where
    validated modules are required.
  * Java native: JDK 24 or later (ML-KEM, ML-DSA). SLH-DSA stays on the core.
  * Where a prerequisite is missing, `prefer` falls back to the core with a warning, and
    `require` refuses to start.
* **Encodings follow the same convention.** The developer chooses the output encoding per key
  version (`output_encoding`, `ds_output_encoding`, `bi_output_encoding`: `HEX` or `BASE64`); the
  library does the work, and every backend gives the same output.
* **Configuration history.** Each service start records its effective backend map and settings
  with their SHA-256, when they took effect, and which set they replaced. Records are never
  overwritten and hold no secrets. Provisioning changes go into the audit chain. The CBOM shows
  the current settings and their history.

### What a native backend replaces, and what stays in the core

A native backend replaces the cryptographic primitives of the data operations only: protecting
and opening fields, files, and messages, signatures, and blind indexes. Everything that writes
records other services rely on stays in the Rust core, in every language and whatever the
backend map says:

* provisioning and the key lifecycle audit chain (`AUDIT_EVENT:v1`) with its checkpoints;
* retention-aware erasure: requests, legal holds and their records, tombstones, replay after a
  restore, and the erasure event chain (`ERASURE_EVENT:v1`);
* the key change check and identifier generation (UUIDv7).

These records are verified across services and languages, so one implementation writes them.
They are not on the data path, so running them in the core costs no throughput.

A language that ever implements one of them itself must match the core byte for byte: the
vectors `audit-chain-001`, `audit-checkpoint-001` and `audit-checkpoint-002` (audit chain and
checkpoints), `erasure-chain-001` (erasure event chain), `erasure-checkpoint-001`
(erasure chain checkpoints), and
[`identifiers-v1`](../conformance/vectors/identifiers-v1.json) (identifiers), and pass the store
scenarios of [`adapter-scenarios-v1`](../conformance/adapters/adapter-scenarios-v1.json). Those
vectors are the contract: an implementation that differs from them in any byte is wrong, even
when its own records verify against each other.

## 6. Concurrency and Runtime Guidance

| Runtime | Guidance |
| :--- | :--- |
| Python | Synchronous API; asyncio programs call it with `asyncio.to_thread` until a native asyncio I/O layer exists; C ABI calls release the GIL |
| Java | Synchronous API; handles are shared between threads. A native call pins a virtual thread to its carrier thread for the whole call, database round trip included, so applications on virtual threads bound how many calls run at once (a semaphore or a fixed pool). Event-loop frameworks (ActiveJ, Vert.x, Netty) never call on the loop thread: they move calls to a worker pool |
| .NET | `async` I/O methods; CPU-bound cryptography on the thread pool for large or slow operations |
| Node.js | Promise-based API; cryptography and C ABI calls off the event loop (worker threads or the libuv pool) |
| Go | Synchronous API; goroutine-safe; cgo calls bounded in duration |
| PHP | Request-scoped handles; persistent caches only where the runtime keeps them safely |

Handles are thread-safe; slow operations (SLH-DSA signing, large files) are documented with their expected duration.

## 7. Quality, Security, and Release Requirements

* **Tests:** conformance vectors for every backend; adapter scenarios against real databases in CI; fault injection for network adapters (unreachable, slow, refusing servers); the startup report checked for every backend combination.
* **Security:** no secrets or personal data in errors, logs, or metrics; wipe key material where the runtime allows and document where it does not (immutable strings); fail closed on every malformed input.
* **Supply chain:** dependencies pinned to versions at least two weeks old, with hashes where the ecosystem supports it; every lockfile change reviewed; SBOM per release; vulnerability scanning in CI.
* **Release:** published from CI with trusted publishing and signed provenance; packages for every supported platform (Linux glibc and musl on x64 and arm64, macOS, Windows) when the core component is included; semantic versioning with a stated stability policy.
* **Benchmarks:** latency and throughput per algorithm and operation, per backend, with the method published.

## 8. Test Scope by Layer

Each layer is tested where it can go wrong, once. A language package does not repeat the Rust core's tests of the core; it proves its own layer, and repeats the Rust steps only for what it implements natively.

**The Rust core** (tested in `pqc-agility-rust`, [engineering standards, Section 8](engineering-standards.md#8-testing-standards)): known-answer tests and NIST ACVP vectors for every primitive; conformance vectors for every byte format; cross-provider tests; end-to-end tests with tampering of every stored field; the adapter conformance suite against PostgreSQL, MySQL and MariaDB; key stores (OpenBao or Vault, AWS); fuzzing of every parser; stress with many threads and a failing network; benchmarks and soak runs; memory checks of the C ABI.

**A binding over the core** (the `core` backend, in every language package). It proves that it hands requests and answers across the C ABI correctly and safely:
1. The declarations match the C header, and every method names an operation the library lists for its handle.
2. Data conversion: bytes, large integers, optional fields, Unicode, and the error JSON (reason, message, correlation id); the adapter's refusals and their exact messages as [`binding-requests-v1`](../conformance/bindings/binding-requests-v1.json) lists them ([Section 4](#the-binding-as-an-adapter)).
3. Handle lifetimes: use after close, double close, closing while calls run, handles never closed, invented handle numbers.
4. Concurrency in the language's own model: threads, async tasks or an event loop, with a check that the loop is not blocked where there is one.
5. The spec's invalid configuration examples are refused; unknown operation names are echoed only when they look like names.
6. Every operation family once through the core: fields, blind indexes, log fields, files, messages, Mode C, provider operations.
7. End to end against a fresh PostgreSQL over TLS, each part under its own database role: provisioning, protect, search, open, transition actions, messages between two organizations.
8. Packaging: the library is found, its SHA-256 is checked, and a mismatched one is refused, on every released platform (Linux glibc and musl, macOS, Windows).
9. Runtime integration: the servers, frameworks and deployments the language is used with (for PHP: FPM, Swoole, FrankenPHP; for Java: Spring Boot, ActiveJ, servlet containers).
10. The examples and the code in the documentation run in CI.

**A native implementation in a language** (an algorithm on `backend: native`, or an `io = native` adapter). It takes the same steps the Rust core took for that algorithm or adapter, with the language's own libraries and tools:
1. Known-answer tests from the published source (NIST, RFCs), and NIST ACVP vectors where the runtime allows.
2. [`core-operations-v1`](../conformance/vectors/core-operations-v1.json) byte for byte with the same randomness.
3. Cross-backend tests in both directions with real randomness: each opens or verifies what the other produced; edge inputs (empty, largest allowed, every size boundary).
4. The shared malformed-input list for each operation, refused with the same reasons as the core.
5. Fuzzing of every parser the implementation adds, with the language's coverage-guided fuzzer.
6. For an I/O adapter: the adapter scenarios (`conformance/adapters`), fault injection (unreachable, slow, refusing servers), and stress in the language's concurrency model.
7. Benchmarks against the `core` backend on the same machine, published with the method.

An algorithm or adapter is offered natively only after all of these pass; until then the core serves it.

### Filling a missing test

1. Find the gap: compare the language's tests with the lists above and with the coverage table in the [project status](project-status.md).
2. Port the test from the reference: the Rust test for a native implementation, or the most complete binding's test for a binding (today Python's or Node.js's).
3. Show that it fails without the code it guards (remove the check, or feed the bad input), then restore the code.
4. Run it where it counts: on a freshly created database loaded as CI loads it, and on every platform in the release matrix.
5. Record it in the coverage table.

## 9. Java

Decided on 2026-12-26; the steps after the first are taken in this order, each when its condition holds.

* **Java 17 and later, through JNA** (now). JNA calls the C ABI from Java 8 upward, so one code path serves every supported Java version. The Foreign Function and Memory API (`java.lang.foreign`) is final only from Java 22.
* **Maven Central** under `dev.pqcagility`: `pqc-agility` (the API, depends on JNA), `pqc-agility-native-<platform>` (the core's C library for one platform, for example `linux-x64-gnu`), and `pqc-agility-native-all` (every platform; the default in the documentation). The library is extracted to a private temporary folder and loaded only if its SHA-256 matches the list in the package; `PQCA_LIBRARY` names a library of the application's choosing instead.
* **An FFM loader for Java 22 and later** (after the first beta, when measurements show a gain): in a multi-release JAR, with the same API and the same tests, so applications change nothing. JNA stays for Java 17 to 21.
* **A native backend** (after the core integration is complete): the JDK's ML-KEM and ML-DSA (Java 24 and later), opt-in per algorithm, after the native-implementation tests in Section 8; the core serves everything else.
* **Deployments** documented and tested: an executable Spring Boot JAR, Tomcat and Jetty, Jakarta EE servers, and container images on glibc and Alpine (musl). Redeploying a web application without restarting the server works either way, but JNA's cleaner thread (`JNA Cleaner`, JNA 5.19.1) keeps the class loader that started it in memory. Measured on Tomcat 11.0.30 after three redeploys and garbage collection (`integration/deploy/tomcat.sh` in the Java repository): with the JARs inside the WAR, one more thread and class loader stay per redeploy (4 and 4); with the JARs in the server's shared `lib` folder, one thread and one old class loader stayed, however many redeploys followed (1 and 2). The package now loads the library, which starts JNA's thread, with its own class loader as the context class loader and its own protection domain only; measured again (two redeploys, the test application answering without its JSP page), no old class loader stays in the shared layout (1 and 1), and CI checks this. A servlet that forwards to a JSP page keeps one old class loader in Tomcat 11.0.30 with or without this package. So the shared folder, or a restart per deployment (one application per container), is the recommendation.
* **Not supported yet:** GraalVM native images (JNA needs its own configuration there).

## 10. Checklist for a New Language

1. Create the repository from Section 3, with the spec submodule.
2. Implement the API and configuration (Sections 1 and 5) with the `core` backend through the C ABI first, in the three layers of [Section 4](#the-binding-as-an-adapter) (loader, boundary, facades): the quickest path to full functionality.
3. Pass the binding tests of Section 8, `binding-requests-v1`, the conformance vectors and the adapter scenarios.
4. Add native implementations algorithm by algorithm, each passing the native-implementation steps of [Section 8](#8-test-scope-by-layer) (among them `core-operations-v1` byte for byte and the cross-backend tests in both directions); each is enabled by configuration, never by default.
5. Add native I/O adapters, each passing the adapter scenarios.
6. Package the library with the core's C library for every supported platform; publish a beta.
7. Benchmarks and documentation; add the language to the website and the compatibility matrix.

**Order:** Python (reference), PHP, Node.js, Java, .NET, then Go, Ruby, and Swift. Each starts on the Rust core over the C ABI; native implementations follow only after the core integration is complete.
