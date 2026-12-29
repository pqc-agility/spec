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

## 3. Design Patterns
Use a pattern for a named reason, and name the pattern in the code or the decision record.

| Pattern | Use when |
| :--- | :--- |
| Repository, unit of work | Data access must be kept apart from business rules, or must change within one transaction |
| Strategy, factory | The behaviour or the implementation is chosen by configuration or by the data |
| Adapter, facade | An external system or library is wrapped so the rest of the code does not depend on its details |
| Observer, publish and subscribe | Several parts react to one event without the producer knowing them |
| Retry with backoff, timeout, circuit breaker | A call crosses the network; every such call has a timeout, and retries are limited |
| Idempotency key | A request or message may arrive twice and must take effect once |
| Transactional outbox | A database change and the event announcing it must not diverge |
| Saga | One business action spans several services, each with its own data, and needs compensating steps on failure |

Avoid patterns for their own sake, deep inheritance, and global objects that hold state.

## 4. Security
* **Verification standard:** choose an OWASP ASVS level for the application and test against it; check the OWASP Top 10, and the OWASP API Security Top 10 for APIs.
* **Access:** authentication and authorisation in one place, denied by default; every request checked, not only the user interface.
* **Input and output:** validate input at every boundary; encode output for where it goes; database access through bound parameters only.
* **Secrets:** from a secrets store or the environment, never in code or in the configuration repository; each component has its own credential with the least privilege it needs.
* **Data protection:** TLS 1.3 in transit; sensitive fields encrypted at the application level where the threat model needs it; no secrets or personal data in logs or errors.
* **Dependencies:** only those the organisation's policy allows, pinned, with advisories checked on every change.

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
* Unit tests for rules; integration tests against real backing services in fresh environments (containers), as in CI.
* Contract tests between services, so a change in one is caught before it reaches the other.
* End-to-end tests for the main user journeys; performance tests for the paths that carry load.
* Every negative test has a positive control in the same run.
* In the pipeline, on every change: SAST, SCA with an SBOM, and secret scanning. DAST runs against a running test environment.

## 8. Releases
* Fewer, larger releases, so human review covers a whole batch; the automated pipeline still runs on every change.
* Release notes say what to check when updating.
* Migrations run before the new version, and the old version still works with the migrated schema.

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
