# Framework Development

**Applies to:** frameworks and platforms that other teams build applications on, in any language: web and service frameworks, messaging and job frameworks, internal platforms, and SDKs that run application code.
**Status:** guidance. A team adopts it, decides which parts apply, and records each deviation with its reason.
**Related:** [Engineering standards](engineering-standards.md) (library development, normative for PQC Agility) and [Application development](application-development.md).

A framework sits between a library and an application. Like a library, its interfaces are a contract that many teams depend on, and adopters judge its licence and stability. Like an application, it runs code, owns lifecycles, threads and configuration, and must work in the architectures its adopters choose.

---

## 1. Approach
The six steps and focus areas of the [approach](engineering-standards.md#approach) apply unchanged. For a framework, the emphasis is:
* **Adopters' evaluation:** a clear licence, an SBOM, a support and version policy, and a changelog, so teams can decide whether to build on it.
* **Red team:** attacks through the framework's own features, and through applications that misuse them.
* **Newcomer:** an application developer builds a first working application from the documents alone. Where they get stuck is a finding.

## 2. Principles
* **Inversion of control with named extension points:** interfaces, hooks, middleware and plug-ins. Document what the framework calls, in what order, and on which thread or task.
* **Interface-first for extension points, adapters for backing services:** databases, queues, caches, secrets stores and identity providers differ between adopters, so here this is the right default.
* **Secure by default:** security features are on unless switched off; an insecure option needs an explicit, named opt-out, and the framework logs it.
* **Convention over configuration, never hidden:** every convention can be seen and overridden.
* **A small stable core with optional modules:** few dependencies in the core, each pinned and checked; adopters do not inherit what they do not use.
* **No hidden global state:** one instance per application; the threading and asynchronous model is documented.
* **Configuration from the environment, checked at start-up:** an invalid configuration stops start-up; it never falls back silently.
* **Observability through interfaces:** logging, metrics and tracing hooks (OpenTelemetry); the framework never prints.

## 3. Supporting Application Architectures
A framework states which of these it supports, and tests each with a reference application.

| Architecture | What the framework provides |
| :--- | :--- |
| **Modular monolith** | Module boundaries that are checked, and per-module configuration |
| **Event-driven** | A message abstraction with its delivery guarantee stated (usually at least once); idempotency helpers; a transactional outbox; dead-letter handling; versioned event schemas (for example CloudEvents) |
| **Microservices** | Service-to-service authentication (mutual TLS or tokens); default timeouts, limited retries and circuit breakers; health checks; trace propagation; guidance after NIST SP 800-204 |
| **Scheduled jobs** | A job runner whose jobs can be switched on and off and tuned without a deployment, with a lock so one instance runs each job |
| **Serverless functions** | Fast start-up, no background threads, and no state kept between calls |

## 4. Interfaces and Compatibility
* Semantic versioning; the public interface is marked, and everything else is internal.
* The extension interface is as much a contract as the calling interface.
* A deprecation period with warnings before removal, and a migration guide for each breaking change.
* Compatibility tests run against the reference applications on every change.

## 5. Security
* Built-in protections are on by default: authentication and authorisation hooks, cross-site request forgery protection, output encoding, and data access through bound parameters.
* Map which OWASP ASVS requirements the framework meets and which it leaves to the application.
* A security advisory process, and a support window for each release line.

## 6. Testing
* The framework's own unit and integration tests, on every supported platform and runtime.
* Reference applications in CI for each supported architecture.
* Test kits for adopters: fakes for the adapters, and helpers for the extension points.
* Fuzzing of everything that parses untrusted input; benchmarks with limits that fail the build on a regression.
* In the pipeline, on every change: SAST, SCA with an SBOM, and secret scanning.

## 7. Documentation
* A getting-started guide, tested by a newcomer.
* A guide for each supported architecture, and one for writing extensions.
* An upgrade guide for each release that needs one.

## 8. Releases
* Fewer, larger releases, so human review covers a whole batch; a long-term support line where adopters need one.
* Release notes say what to check when updating.
