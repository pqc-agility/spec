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
| **Modular monolith** | Module boundaries that are checked (bounded contexts, in domain-driven design), and per-module configuration |
| **Event-driven** | A message abstraction with its delivery guarantee stated (usually at least once); idempotency helpers; a transactional outbox; dead-letter handling; versioned event schemas (for example CloudEvents) |
| **Microservices** | Service-to-service authentication (mutual TLS, and signed, short-lived tokens); default timeouts, limited retries and circuit breakers; rate limits; health checks; trace propagation; the security strategies of [NIST SP 800-204](https://doi.org/10.6028/NIST.SP.800-204) (Section 5) |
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
* Make authorisation of each object, function and field easy and the default (the [OWASP API Security Top 10](https://owasp.org/API-Security/editions/2023/en/0x11-t10/)): a hook that checks the caller against the object a request names, role checks per operation, and explicit lists of the fields each operation may return or accept, so mass assignment is not possible.
* Support zero trust ([NIST SP 800-207](https://doi.org/10.6028/NIST.SP.800-207)): every request authenticated and authorised, whether it comes from outside or from another service; workload identities and short-lived credentials; encrypted connections.
* Offer only authenticated encryption (AEAD, or encrypt-then-MAC or encrypt-then-sign), from a vetted library, with verification before decryption.
* A security advisory process, and a support window for each release line.

For a framework that supports microservices, [NIST SP 800-204](https://doi.org/10.6028/NIST.SP.800-204) (Security Strategies for Microservices-based Application Systems, 2019) sets out the strategies; the framework provides them or leaves a documented place for them:
* **Authentication** (MS-SS-1): signed or verifiable tokens, not API keys alone, for services that reach sensitive data; short token lifetimes; signing keys from a secrets store, never in code.
* **Authorisation** (MS-SS-2, MS-SS-12): coarse checks at the gateway, fine-grained checks at or near the service; internal tokens scoped to the one transaction, exchanged for narrower ones between gateways; mutual authentication so no one reaches a service by going around the gateway. A cached policy is used only while the access server is unavailable, and expires.
* **Communication** (MS-SS-4): clients call the gateway, not services directly; mutual TLS from client to gateway and between services (TLS 1.3 today), with connections kept alive between services that talk often.
* **Service discovery** (MS-SS-3): the registry is reached over TLS, accepts only legitimate services, and registers an instance only after a health check, by a third party rather than the service itself.
* **Monitoring** (MS-SS-5): at the gateway and at each service, including input validation failures, unexpected parameters and token reuse, with a baseline of normal behaviour to compare against.
* **Resilience** (MS-SS-6 to MS-SS-8): circuit breakers preferably in a proxy (a gateway or a mesh) rather than in each client; load balancer health checks in the background; rate limits from defined usage plans, and replay detection for high-security services.
* **Releases and sessions** (MS-SS-9, MS-SS-10): canary releases routed and monitored through a central point; session data stored securely; internal tokens never returned to users, and users' session tokens not passed beyond the gateway.
* **Internet-facing attacks** (MS-SS-11): limits on login attempts, and detection of credential stuffing and token reuse.
* **Service mesh** (MS-SS-13): access control on by default; resource limits for the mesh's own components; for highly sensitive systems, network segmentation beneath the mesh, in case a sidecar proxy is bypassed.

The later publications in the series, SP 800-204A to 204D, cover service meshes, attribute-based access control in a mesh, DevSecOps for microservices, and software supply chain security in CI/CD pipelines.

## 6. Testing
* The framework's own unit and integration tests, on every supported platform and runtime.
* Reference applications in CI for each supported architecture.
* Test kits for adopters: fakes for the adapters, and helpers for the extension points.
* Fuzzing of everything that parses untrusted input; benchmarks with limits that fail the build on a regression; load, stress and soak tests of the reference applications, so adopters know the framework's own overhead and limits.
* In the pipeline, on every change: SAST, SCA with an SBOM, and secret scanning.

## 7. Documentation
* A getting-started guide, tested by a newcomer.
* A guide for each supported architecture, and one for writing extensions.
* An upgrade guide for each release that needs one.

## 8. Releases
* **Fewer, larger releases**, open source or under another licence: the DevSecOps pipeline runs on every commit, the reference applications are tested in a test environment (DAST included), and people validate a whole batch before it is released. Adopters then face fewer versions to evaluate and update to, and the project stays within the limits package registries set for free accounts (releases, storage or published size), with or without an exemption that some registries grant open-source projects.
* A long-term support line where adopters need one.
* Release notes say what to check when updating.
* Zero-downtime upgrades for adopters: graceful shutdown and readiness hooks, and compatibility across two adjacent versions running side by side (rolling upgrades).
