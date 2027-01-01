# 0004. UUIDv7 for library identifiers, stored readable

* Status: accepted
* Decision date-time: 2026-12-30 (time not recorded); readable storage from 2026-12-20
* Documented date-time: 2027-01-01T03:50Z
* Decided by: the project author; drafted with AI assistance

## Situation

The library creates identifiers for keys, events, requests, jobs and holds. Applications supply
their own identifiers (organizations, data subjects, rows). Identifiers must be created outside
the database (the application owns them), sort well in indexes, and be readable in consoles and
logs. A pluggable UUIDv8 layout had been planned but never built.

## Options considered

### A. Database-generated keys (auto-increment, `gen_random_uuid()`)
Pros: no generator in the library. Cons: the application does not own its identifiers; differs
per database; auto-increment leaks counts.

### B. UUIDv4
Pros: simple, random. Cons: random index inserts; no time order.

### C. UUIDv8 with a pluggable layout
Pros: flexible. Cons: time order only by design; every binding must implement every layout.

### D. UUIDv7 (RFC 9562) with a 26-bit counter, for identifiers the library creates; any canonical UUID for application identifiers
Pros: time-ordered index inserts; one layout; standard. Cons: reveals creation time to the
millisecond; a generator to keep correct across clock changes (covered by tests).

## Decision

Option D, stored as `CHAR(36)` or the database's native `uuid` type, never `BINARY(16)`, and no
sentinel identifiers. No correctness depends on identifier order.

## Consequences

* UUIDv7 keeps milliseconds, as RFC 9562 defines, even after 0.2.0 moved times to microseconds
  ([0007](0007-microseconds-and-a-fresh-start.md)).
* Distribution in sharded databases comes from hashing by the database.

## Where it is implemented

Blueprint Section 8.1 (change 100); `pqc_agility_core::ids`; conformance `identifiers-v1.json`.
