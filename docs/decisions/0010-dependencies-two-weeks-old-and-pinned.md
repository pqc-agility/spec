# 0010. Dependencies at least two weeks old, and pinned

* Status: accepted
* Decision date-time: 2026-12-20 (time not recorded)
* Documented date-time: 2027-01-01T03:50Z
* Decided by: the project author; drafted with AI assistance

## Situation

A cryptographic library is an attractive target for supply-chain attacks: a compromised release
of a dependency or a container image reaches every user. Malicious or broken releases are often
found and withdrawn within days.

## Options considered

### A. Latest versions, floating ranges
Pros: newest fixes at once. Cons: a bad release reaches builds before anyone notices.

### B. Pinned versions, updated when needed
Pros: reproducible builds. Cons: without an age rule, a pin can still pick up a release hours old.

### C. Pinned versions, each at least two weeks old when adopted; no new dependency without the author's approval
Pros: time for bad releases to be found; reproducible builds. Cons: a security fix waits, unless
the author approves an exception.

## Decision

Option C, for crates, packages, GitHub Actions and container images.

## Consequences

* Lock files are committed and used (`--locked`, `npm ci`).
* An urgent security fix is an explicit, recorded exception.
* To add to the engineering standards.

## Where it is implemented

Practice since 2026-12-20; lock files in every repository; the supply-chain workflow.
