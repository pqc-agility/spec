# Application Development

**Applies to:** applications a team builds and runs, in any language: web and API applications, batch and scheduled jobs, event-driven and service-based systems.
**Status:** guidance. A team adopts it, decides which parts apply, and records each deviation with its reason.
**Related:** [Engineering standards](engineering-standards.md) (library development, normative for PQC Agility) and [Framework development](framework-development.md).

Library development fixes some choices, such as interface-first design and adapters at every level, because a library must fit many hosts. An application chooses its architecture and patterns for its own requirements. This document says how to choose, and what holds whichever way you choose.

---

## 1. Approach
The six steps and focus areas of the [approach](engineering-standards.md#approach) apply unchanged. For an application, the emphasis is:
* **Requirements first:** the product's or project's requirements, and its dependencies on other systems and teams in the organisation, before any design.
* **Dependencies the organisation allows:** libraries and services that its policy permits (licence, source, maintenance, support), pinned and checked.
* **Red team:** a penetration test and DAST against a running test environment before going live, and again after significant changes.
* **Newcomer:** a developer, tester or support engineer new to the team reaches a working result from the documents alone. Where they get stuck is a finding.

## 2. Choosing an Architecture
Start with the simplest structure that meets the requirements; change it when a need is shown, not when one is expected. Record each choice as an architecture decision record: the context, the decision, and its consequences.

| Architecture | Fits when | Costs |
| :--- | :--- | :--- |
| **Modular monolith** (layered, or organised by feature) | One team or a few; one deployment is acceptable; data is closely related | Modules need enforced boundaries, or they blur over time |
| **Ports and adapters** (hexagonal) | An external dependency must be replaceable, or tested without the real one | Extra interfaces; not worth it for a dependency that will not change |
| **Event-driven** (queues, publish and subscribe, workers) | Work can happen later or elsewhere; load arrives in bursts; several consumers react to one event | Delivery is usually at least once; ordering, duplicates and failed messages must be designed for |
| **Microservices** | Parts must deploy, scale or be owned independently | Network failures, data consistency across services, and much more to operate and observe |
| **Scheduled jobs and batch** | Periodic work: rotation, reports, clean-up, synchronisation | Overlapping runs, partial failures, and runs missed while a host was down |
| **Serverless functions** | Short, stateless work driven by events, with uneven load | Start-up latency, execution limits, and dependence on one provider's services |

Several usually combine: a modular monolith with queue workers and scheduled jobs serves many applications well.

**Domain-driven design** helps whichever architecture is chosen, when the business rules are rich: model the domain with the people who know it, in one shared vocabulary used in code, documents and conversation; split the system into bounded contexts, each with its own model and vocabulary; keep each aggregate's rules inside it, changed in one transaction. Bounded contexts are the natural boundaries for modules, and later for services. For simple data entry and reporting, plain CRUD is enough.

## 3. Design Patterns
Use a pattern for a named reason, and name the pattern in the code or the decision record. The tables list the patterns most applications meet, grouped by the problem they solve; the [Azure Architecture Center pattern catalogue](https://learn.microsoft.com/en-us/azure/architecture/patterns/) describes these and more (gateways, deployment stamps, sharding, leader election) in detail, independent of any cloud. Patterns marked † are from [microservices.io](https://microservices.io/patterns/).

**Code structure**

| Pattern | Use when | Watch for |
| :--- | :--- | :--- |
| Repository, unit of work | Data access must be kept apart from business rules, or must change within one transaction | A repository per table that only forwards calls adds nothing |
| Strategy, factory | The behaviour or the implementation is chosen by configuration or by the data | Choices that never vary do not need one |
| Adapter, facade, anti-corruption layer | An external or legacy system is wrapped so the rest of the code does not depend on its details or its model | The wrapper must translate, not just rename |

**Data**

| Pattern | Use when | Watch for |
| :--- | :--- | :--- |
| Database per service † | Services must deploy and change independently; each owns its data, and others reach it only through its interface | Queries and consistency across services need events, sagas or materialised views |
| CQRS | Reads and writes differ widely in shape or load, so each gets its own model | Two models to keep in step; the read side is usually eventually consistent. Not for plain CRUD |
| Event sourcing | The history of changes is itself needed: audit, rebuilding state at any point, or several views from one stream | Event formats are permanent and need versioning; snapshots for long streams; erasing one person's data needs a plan (keys per person, or data kept outside the events) |
| Materialised view | A query needs data shaped differently from how it is stored, or joined across stores | Rebuilt from its sources; may lag them |
| Cache-aside | Data is read far more than written; on a miss, load from the store after the usual authorisation checks, then cache | Invalidate on every write, in the code that writes; the lifetime of cached sensitive data is a security setting, shorter for more sensitive data |
| Write-through cache | Readers must see a write at once; the writer updates the store, then the cache, in the same code path | Writes that bypass the application (scripts, other services) leave the cache stale: route them through it, or invalidate from change data capture where it exists |
| Transactional outbox † | A database change and the event announcing it must not diverge | A relay publishes the outbox; consumers must be idempotent |

**Messaging and workflows**

| Pattern | Use when | Watch for |
| :--- | :--- | :--- |
| Publish and subscribe, observer | Several parts react to one event without the producer knowing them | Delivery is usually at least once; subscribers fail independently |
| Competing consumers | Several workers share one queue to scale out processing | Order is not kept; handlers must be idempotent |
| Queue-based load levelling, priority queue | Load arrives in bursts, or some work must go first | Queue depth needs a limit and an alert |
| Idempotent consumer, idempotency key | A request or message may arrive twice and must take effect once | Keep the keys for longer than retries can last |
| Dead-letter queue (DLQ) | A message still fails after its limited retries, or cannot be read; it is moved aside, with the reason, so the queue keeps flowing | Someone owns it: alerts on its depth, a way to inspect, fix and replay messages, and a retention limit; messages may carry personal data, so protect them like the main queue |
| Sequential convoy | Messages of one group (an order, an account) must be handled in order, without blocking other groups | Partition by the group key |
| Claim check | A message would carry a large payload | The payload store needs its own access control and clean-up |
| Saga, compensating transaction | One business action spans several services, each with its own data, and needs compensating steps on failure | Compensation is a new action, not a rollback; design it for each step |
| Choreography | A few services react to each other's events, with no central coordinator | The flow is hard to see and change as it grows; trace it end to end |
| Orchestration | A central coordinator drives the steps, so the flow lives in one place | The coordinator must be reliable and must not hold business rules that belong to the services |
| Asynchronous request and reply | Work takes longer than a caller can wait | The caller polls or receives a callback; results expire |

**Resilience**

| Pattern | Use when | Watch for |
| :--- | :--- | :--- |
| Timeout, retry with backoff | A call crosses the network; every such call has a timeout | Retries limited, with jitter, and only for operations that are idempotent |
| Circuit breaker | A dependency may fail for a while; stop calling it and fail fast until it recovers | Tune the thresholds; report the open state |
| Bulkhead | One slow dependency or tenant must not take all threads, connections or memory | Pool sizes per dependency |
| Rate limiting | Your calls to a service must stay within its limits | Coordinate the limit across instances |
| Throttling | Your service must protect itself, or share capacity fairly between clients or tenants | Return a clear "try later" (HTTP 429 with Retry-After) |
| Health endpoint monitoring | Orchestrators and monitors need to know if an instance is alive and ready | Readiness and liveness separate; no secrets in the response |

**Deployment and integration**

| Pattern | Use when | Watch for |
| :--- | :--- | :--- |
| Sidecar | Cross-cutting work (TLS, telemetry, log shipping, secrets fetching, configuration reload) runs in a separate process or container beside each instance, sharing its lifecycle, in any language | One more component per instance to run, update, secure and size; calls to it add a little latency; it shares the instance's trust, so give it only the access it needs |
| Ambassador | Outbound calls to other services go through a local proxy that adds retries, circuit breaking, routing or TLS | The proxy's retries and timeouts must agree with the application's own |
| Service mesh | Many services need the same network behaviour: mutual TLS between them with certificates issued and rotated automatically, traffic policies (retries, timeouts, canary releases) and telemetry, without changing their code. Proxies beside each instance (sidecars) or per node (sidecar-less) carry the traffic, managed from one control plane | Worth it only with many services; a platform to run, upgrade and debug. Mutual TLS proves which service is calling, not that the call is allowed: services still check authorisation. Settle retries in one place, mesh or application, so they do not multiply. Check which TLS versions and key-exchange groups the mesh offers, post-quantum hybrids included |
| API gateway (gateway routing, offloading, aggregation) | Clients reach several services through one entry point. It routes each request to its service, can offload shared work (TLS termination, authentication, rate limits, request size limits, logging), and can combine several calls into one response | A single point of failure and a bottleneck unless it is redundant and scaled; keep business rules out of it; services still check authorisation themselves and do not trust a request just because it came through the gateway |
| Backends for frontends (BFF) | Web, mobile and partner clients need different APIs, each owned by the team of that client. For browser applications, the BFF also keeps OAuth tokens on the server and gives the browser only a secure, HTTP-only session cookie | Shared business rules belong in the services behind, not copied into each BFF; with cookies, protect against cross-site request forgery |
| External configuration store | Configuration is shared, or changes without a deployment | Access control and audit of changes; a fallback when it is down |
| Federated identity, valet key | Authentication by an identity provider; short-lived, narrowly scoped access to one resource | Token lifetime and scope |
| Strangler fig | A legacy system is replaced piece by piece | A routing layer, and a plan to finish |

Avoid patterns for their own sake, deep inheritance, and global objects that hold state.

## 4. Security
* **Verification standard:** choose an OWASP ASVS level for the application and test against it; check the OWASP Top 10, and the OWASP API Security Top 10 for APIs.
* **Access:** authentication and authorisation in one place, denied by default; every request checked, not only the user interface.
* **Authorisation of every object, function and field** (the first, third and fifth risks of the [OWASP API Security Top 10](https://owasp.org/API-Security/editions/2023/en/0x11-t10/)): an identifier in a request proves nothing, so check that this caller may use this object (broken object level authorisation, BOLA, also called insecure direct object reference, IDOR); check the caller's role for each operation, administrative ones above all (broken function level authorisation, BFLA); return and accept only the fields this caller may see or change (broken object property level authorisation, which covers mass assignment). Test each with two users of the same role and with users of different roles, and prefer identifiers that cannot be guessed, as a second line, never the only one.
* **Zero trust** ([NIST SP 800-207](https://doi.org/10.6028/NIST.SP.800-207)): no request is trusted because of where it comes from, inside the network included; each one is authenticated and authorised, with credentials that are short-lived and least-privilege, over encrypted connections, and monitored.
* **Input and output:** validate input at every boundary; encode output for where it goes; database access through bound parameters only.
* **Secrets:** from a secrets store or the environment, never in code or in the configuration repository; each component has its own credential with the least privilege it needs.
* **Data protection:** TLS 1.3 in transit; sensitive fields encrypted at the application level where the threat model needs it; no secrets or personal data in logs or errors.
* **Authenticated encryption only:** encryption alone does not stop tampering. Use an AEAD mode (AES-GCM, ChaCha20-Poly1305) or encrypt-then-MAC (or encrypt-then-sign, where others must verify who wrote it), so the tag or signature covers the ciphertext and is verified before anything is decrypted. Use a vetted library for this; never combine primitives yourself.
* **Dependencies:** only those the organisation's policy allows, pinned, with advisories checked on every change.
* **Microservices:** follow the security strategies of [NIST SP 800-204](https://doi.org/10.6028/NIST.SP.800-204): authentication and authorisation at the gateway and again at each service, mutual TLS between services, monitoring at both, and the gateway and service mesh configured securely. [Framework development](framework-development.md#5-security) lists them.

## 5. Data
* Classify data before designing tables: what is personal, sensitive or regulated, and who owns each store.
* Use surrogate identifiers, never personal data, as keys.
* Version schema migrations, make them safe to repeat, and keep them compatible with the previous release (expand, then contract).
* Design retention and deletion in, including deletion of one person's data.
* Test backups by restoring them.

## 6. Operations
* **Twelve-Factor:** configuration from the environment, backing services as attached resources, stateless processes, logs as event streams.
* **Observability:** structured logs with a correlation identifier; metrics and traces (OpenTelemetry); alerts on warnings that need action.
* **Health:** readiness and liveness checks; graceful shutdown that finishes or returns work in progress.
* **Scheduled jobs:** each job can be switched on and off and tuned (batch size, window) from settings that operators control, without a deployment; runs are idempotent, safe to repeat, and prevented from overlapping.
* **Queue workers:** idempotent handlers, limited retries, and a dead-letter queue that someone watches.
* **Changes in production:** feature flags for risky changes; a rollback plan for every release.

## 7. Testing
* **Unit tests** for rules, fast and without backing services.
* **Integration tests** against real backing services in fresh environments (containers), as in CI.
* **Contract tests** between services, so a change in one is caught before it reaches the other.
* **End-to-end tests** for the main user journeys, through the user interface or the public API.
* **Performance tests** for the paths that carry load, each with a target agreed in advance (for example, the 95th percentile latency at a given request rate):
  * **load tests** at the expected peak, to confirm the target holds;
  * **stress tests** beyond it, to find the breaking point and check that the system degrades and recovers cleanly;
  * **soak tests** at normal load for hours, to find leaks and slow growth;
  * **spike tests** with sudden bursts, to check autoscaling and queues.
* **Front-end performance:** a budget for the size of scripts, styles, images and fonts, checked in CI; the page loading and responding metrics (Core Web Vitals: loading, interaction latency, layout stability) measured in the pipeline under a throttled network and device, and from real users in production; assets compressed, cached with versioned names, and served from a CDN.
* Every negative test has a positive control in the same run.
* In the pipeline, on every change: SAST, SCA with an SBOM, and secret scanning. DAST runs against a running test environment.

## 8. Releases
* **Release cadence is the team's choice,** following its CI/CD practice: continuous deployment of small changes, or fewer, larger releases. Either way, the pipeline (SAST, SCA, secret scanning, tests) runs on every change, DAST runs against a test environment, and the human approvals the team requires stay in place.
* Release notes say what to check when updating.
* Migrations run before the new version, and the old version still works with the migrated schema.
* **Zero-downtime deployment:** rolling, blue-green or canary releases; instances drain their connections and finish work in progress before stopping, and receive traffic only when ready; APIs, messages and schemas stay compatible across the two versions that run side by side (expand, then contract); a release can be rolled back without data loss.

## 9. Documentation
* A getting-started guide, tested by a newcomer.
* A runbook for support: what each alert means and what to do.
* Architecture decision records for every significant choice.
* API documentation generated from the source, so it cannot drift.

## 10. AI-Assisted Development
* AI assistants write, test and fix; people approve plans, interface and data changes, dependencies and releases.
* Assistants and agents get the least privilege they need, and never production credentials.
* AI-written code is reviewed and tested like any other contribution.
* Features built on large language models follow the OWASP Top 10 for LLM Applications.
