# 0009. Releases only from CI, with trusted publishing

* Status: accepted
* Decision date-time: 2026-12-21 (first release workflow; time not recorded)
* Documented date-time: 2027-01-01T03:50Z
* Decided by: the project author; drafted with AI assistance

## Situation

The library is published to crates.io, PyPI (planned), Packagist, npm and Maven Central, with
native libraries for several platforms and signed policy packs. Users must be able to verify
that a published artifact was built from the tagged source, and no long-lived publishing token
should exist that could be stolen.

## Options considered

### A. Publish from the author's machine
Pros: simple. Cons: builds not reproducible by others; long-lived tokens on a laptop; no
provenance.

### B. Publish from CI with stored tokens
Pros: repeatable builds. Cons: tokens stored as secrets can leak through a compromised workflow.

### C. Publish from CI with trusted publishing (OIDC), provenance, SBOMs and signed native libraries, each deployment approved by the author
Pros: no long-lived tokens where the registry supports OIDC; anyone can verify provenance;
human approval before each publish. Cons: workflow complexity; registries differ (Maven Central
needs a signing key held by the author).

## Decision

Option C, with every release tag and publish approved by the author.

## Consequences

* Each release runs checks first: tag equals version, commit on main, CI, supply-chain and fuzz
  runs green.
* Maven Central's size limit means about one Java release a month.

## Where it is implemented

`release.yml` in each package repository; `policy-packs.yml` in spec.
