# 0006. Times in UTC; one library time zone, by IANA name

* Status: accepted
* Decision date-time: 2026-12-31 (erasure time zone, Plan 16; time not recorded);
  2027-01-01 (one top-level setting for the library; time not recorded)
* Documented date-time: 2027-01-01T03:50Z
* Decided by: the project author; drafted with AI assistance

## Situation

Erasure decides on calendar dates: a retention period ends on a date, and the daily job erases
what is due "today". Today differs by place: in Asia/Kolkata the date changes five and a half
hours before UTC. Teams that store local times, or abbreviations such as IST or EST, later
suffer from daylight saving changes and ambiguous names (IST is used for three zones). Showing
times to a user in their zone is the application's work. The first version (beta.15) placed the
setting under `erasure.time_zone`.

## Options considered

### A. Store local times
Cons: ambiguous across daylight saving; comparisons across regions break.

### B. Store UTC; no zone in the library
Pros: simplest. Cons: "today" is the UTC date, a day early or late for many places, so erasure
runs on the wrong day near midnight.

### C. Store UTC; a zone setting per feature (`erasure.time_zone`)
Pros: exact dates where needed. Cons: one setting per feature; a deployment could name two zones.

### D. Store UTC; one top-level `time_zone` for every calendar date the library reckons
Pros: one place; neutral name; the zone only picks a calendar date and never changes a stored
time. Cons: a deployment serving tenants in many zones picks one (per-tenant zones are a later
step).

## Decision

Option D, from 0.2.0. Names are IANA zones (`Asia/Kolkata`), whose rules include daylight
saving; abbreviations (`IST`), fixed offsets (`+05:30`) and wrong letter case are refused at
startup. Without a zone, today is the UTC date with one day of tolerance. Zone rules come from
the host's time zone database.

## Consequences

* Older systems that send IST, EST or offsets convert at their own edge.
* `erasure.time_zone` is refused by name in 0.2.0.

## Where it is implemented

Specification conventions (times); contracts (erasure); configuration schema (`time_zone`);
`pqc_agility_core::retention::TimeZone`.
