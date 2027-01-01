# 0008. Labels stay as they are across specification versions

* Status: accepted (a follow-up on identifying old databases is proposed; see Consequences)
* Decision date-time: 2027-01-01 (time not recorded)
* Documented date-time: 2027-01-01T03:50Z
* Decided by: the project author; drafted with AI assistance
* Supersedes: the Plan 17 idea of `:v2` labels (never released)

## Situation

Every signed or hashed structure starts with a label, such as `WIRE:v1`, `AUDIT_EVENT:v1`,
`ERASURE_EVENT:v1` or `AUDIT_CHECKPOINT:v1`. The label separates domains: a signature over one
structure cannot pass as a signature over another. The part after the colon is the layout of
that one structure. 0.2.0 moves every epoch to microseconds
([0007](0007-microseconds-and-a-fresh-start.md)); Plan 17 first proposed `:v2` labels so that an
older library would refuse the new data.

## Options considered

### A. Bump labels to `:v2` whenever the specification changes a meaning
Pros: an older library refuses new data by its label. Cons: every label, vector and document
changes with each specification version; readers confuse a label's version with the
specification's version.

### B. Rename labels to make the version explicit (for example `WIRE_VERSION:v1`)
Pros: reads as a version. Cons: changes every signature and vector with no security gain; still
mixes the layout version with the specification version.

### C. Keep labels; the specification version says what the fields mean; where data must say which version wrote it, it carries that as a value
Pros: labels stay stable for implementers; no churn in vectors. Cons: an older library does not
refuse new data by its label (it would read microseconds as milliseconds); old data must be
recognised another way.

## Decision

Option C. A label changes only when its structure's layout changes, not with each
specification version.

## Consequences

* 0.2.0 chain verification refuses an event whose epoch is below 10^14 µs (1973-03-03) and names
  it as written before 0.2.0. Real millisecond values (1973 to the year 5138) and real
  microsecond values never overlap, so the check is exact for real data; it runs only in chain
  verification and the replay input.
* One version against one database; all services updated together.
* Proposed follow-up (awaiting decision): a schema version row, checked when the library opens,
  so a database created by an older schema is refused at startup with one clear message.
* The specification gets a "Format labels" table: label, what it signs, layout version, and the
  specification version it arrived in.

## Where it is implemented

Specification conventions (labels); Blueprint Sections 9.1 and 9.5; conformance vectors;
`pqc_agility_core::time::MIN_EPOCH_US`.
