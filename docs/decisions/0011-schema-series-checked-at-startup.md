# 0011. The database records its schema series, checked at startup

* Status: accepted
* Decision date-time: 2027-01-01 (time not recorded)
* Documented date-time: 2027-01-01T03:59Z
* Decided by: the project author; drafted with AI assistance

## Situation

0.2.0 starts afresh ([0007](0007-microseconds-and-a-fresh-start.md)) and keeps its labels
([0008](0008-labels-stay-across-specification-versions.md)), so a 0.1.0 database is not refused
by a label. The range check on chain epochs catches millisecond events, but only where chains
are verified. Some renamed columns (such as the replay guard's `expires_datetime`) make old SQL
fail, but with messages about missing columns,
not about the real cause.

## Options considered

### A. Rely on the range check and failing SQL
Pros: nothing to add. Cons: the cause is found late, in many different messages.

### B. Bump labels so old data is refused by its label
Cons: rejected in [0008](0008-labels-stay-across-specification-versions.md).

### C. One row in the schema naming its series (`security_keys.schema_versions`, `0.2`), read when a handle opens
Pros: one clear refusal at startup, naming what was found and what is needed; the version
identified as data, as [0008](0008-labels-stay-across-specification-versions.md) allows. Cons:
one query per open; the erasure operator role needs a read grant on the table.

## Decision

Option C. The series changes when a release needs a new database; additive changes within a
series come with upgrade scripts and keep the series.

## Consequences

* Engine, provisioning and erasure handles refuse a database created from another series, or
  one without the table.
* An older library does not read the table. On a 0.2 database it fails where a column was
  renamed, and elsewhere it would read microsecond times as milliseconds: hence one version
  against one database.

## Where it is implemented

Schema `01_security_keys_core.sql` (all dialects) and the grants; `pqc_agility_core::SCHEMA_SERIES`
and `check_schema_series`; `schema_series` in both store crates; the facade's pool opening.
