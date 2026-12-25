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

## 5. Configuration

* One deployment configuration format for every language: [`deployment-config-v1.schema.json`](../interfaces/schemas/deployment-config-v1.schema.json), with [valid and invalid examples](../interfaces/examples/deployment/) checked in CI: profile, `crypto`, `io`, database (kind, `env_prefix`, authentication method), secrets store, key wrapping, cache, provisioning. The file holds no secrets and nothing environment-specific: hosts, credentials, and tokens come from environment variables named by each `env_prefix`, so one file serves every environment.
* Options an implementation does not yet provide are refused at startup by name, never ignored.
* Precedence: library defaults, then the deployment configuration, then a small set of environment variables (`PQCA_CRYPTO_BACKEND`).
* Credentials never appear in configuration text: password files, environment variables, workload identity (Kubernetes service accounts, cloud instance and workload roles), or short-lived database credentials from a secrets store.
* The development secrets store requires `"profile": "development"`.

## 6. Concurrency and Runtime Guidance

| Runtime | Guidance |
| :--- | :--- |
| Python | Synchronous API; asyncio programs call it with `asyncio.to_thread` until a native asyncio I/O layer exists; C ABI calls release the GIL |
| Java | Synchronous API; safe with virtual threads; no thread pinning in native calls |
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

## 8. Checklist for a New Language

1. Create the repository from Section 3, with the spec submodule.
2. Implement the API and configuration (Sections 1 and 5) with the `core` backend through the C ABI first: the quickest path to full functionality.
3. Pass the conformance vectors and adapter scenarios.
4. Add native implementations algorithm by algorithm, each passing `core-operations-v1` byte for byte and the cross-backend tests (both directions, real randomness, edge inputs); each is enabled by configuration, never by default.
5. Add native I/O adapters, each passing the adapter scenarios.
6. Package the library with the core's C library for every supported platform; publish a beta.
7. Benchmarks and documentation; add the language to the website and the compatibility matrix.

**Order:** Python (reference), PHP, Node.js, Java, Go, then .NET, Ruby, and Swift. Each starts on the Rust core over the C ABI; native implementations follow only after the core integration is complete.
