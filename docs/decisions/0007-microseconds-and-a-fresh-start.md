# 0007. Microseconds everywhere from 0.2.0, with a fresh start

* Status: accepted
* Decision date-time: 2026-12-31 (Plan 17; time not recorded); naming and messages added
  2027-01-01 (time not recorded)
* Documented date-time: 2027-01-01T03:50Z
* Decided by: the project author; drafted with AI assistance

## Situation

Up to 0.1.0-beta.15, times were stored to the millisecond: `*_datetime` columns and their
`*_datetime_epoch` values in milliseconds, and MySQL padded fractions. Events written within one
millisecond could not be ordered by time, and the two forms of one instant could disagree.
Messages carried `timestamp_epoch_ms`. The project is in beta, where a format may still change
between releases.

## Options considered

### A. Keep milliseconds
Pros: no change. Cons: the ordering and agreement problems stay; a later change costs more.

### B. Microseconds with a migration of existing data
Pros: existing databases keep working. Cons: migration scripts for three databases and for
hash chains whose hashes cover the old values; complexity for a beta with no users.

### C. Microseconds everywhere from 0.2.0, with a fresh start (a new database; no migration)
Pros: one clean rule from the first 0.2.0 version; no conversion code. Cons: 0.1.0 data is not
read by 0.2.0; users must protect data again.

## Decision

Option C. Every instant is `<what>_datetime_epoch`, microseconds since 1970-01-01T00:00Z, next
to `<what>_datetime` (`timestamp(6)`, `DATETIME(6)`) where stored, both from one clock reading.
Names carry no unit suffix; durations name their unit in seconds (`window_seconds`). Messages
carry `sent_datetime_epoch`. UUIDv7 keeps milliseconds
([0004](0004-uuidv7-identifiers-stored-readable.md)).

## Consequences

* The 0.2.0 changelog has fresh-start notes: read with 0.1.0-beta.15, write with 0.2.0.
* The 0.1.0 upgrade scripts are not in the 0.2.0 schema. They stay in the 0.1.0-beta.15 release,
  so a database on beta.13 or beta.14 can still reach beta.15 before the move.
* Chain verification names an event written before 0.2.0 (an epoch below 10^14) instead of
  calling it altered.
* Labels did not change ([0008](0008-labels-stay-across-specification-versions.md)).

## Where it is implemented

Specification conventions; schema (all dialects); `pqc_agility_core::time::UtcMicros`; the
0.2.0 changelog.
