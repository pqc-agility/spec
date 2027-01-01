# Architecture Decision Records

Each record explains one significant decision: the situation at the time, the options that were
considered with their pros and cons, what was decided, and what follows from it. The short list
in [project-status.md](../project-status.md#decisions-log) stays the index; a record here gives
the reasons in full.

A record is not edited to change a decision. A new record supersedes it, and both name each other.
Small corrections (a link, a typo) are fine.

## Template

```markdown
# NNNN. Title, stated as the decision

* Status: proposed | accepted | superseded by NNNN | withdrawn
* Decision date-time: YYYY-MM-DDTHH:MMZ (UTC), or the date with "time not recorded"
* Documented date-time: YYYY-MM-DDTHH:MMZ (UTC)
* Decided by: the project author; drafted with AI assistance where noted
* Supersedes: NNNN (if any)

## Situation

What was true when the decision was made: the problem, the constraints, what was already built.

## Options considered

### A. First option
What it is. Pros. Cons.

### B. Second option
...

## Decision

The option chosen, in one or two sentences, and the main reason.

## Consequences

What becomes easier, what becomes harder, what it costs, and what to watch or revisit.

## Where it is implemented

Specification sections, code, tests.
```

## Records

| No. | Decision | Status | Decided |
| :--- | :--- | :--- | :--- |
| [0001](0001-one-rust-core-behind-one-c-abi.md) | One Rust core behind one C ABI for every language | Accepted | 2026-12-18 |
| [0002](0002-encrypt-then-sign-verify-before-decrypt.md) | Two steps: encrypt, then sign or MAC; verify before decrypt | Accepted | 2026-12-18 |
| [0003](0003-key-labels-by-purpose.md) | Key labels by purpose, never per column | Accepted | 2026-12-27 |
| [0004](0004-uuidv7-identifiers-stored-readable.md) | UUIDv7 for library identifiers, stored readable | Accepted | 2026-12-30 |
| [0005](0005-native-backends-replace-only-primitives.md) | Native backends replace only cryptographic primitives | Accepted | 2026-12-30 |
| [0006](0006-utc-storage-one-library-time-zone.md) | Times in UTC; one library time zone, by IANA name | Accepted | 2027-01-01 |
| [0007](0007-microseconds-and-a-fresh-start.md) | Microseconds everywhere from 0.2.0, with a fresh start | Accepted | 2027-01-01 |
| [0008](0008-labels-stay-across-specification-versions.md) | Labels stay as they are across specification versions | Accepted | 2027-01-01 |
| [0009](0009-releases-only-from-ci.md) | Releases only from CI, with trusted publishing | Accepted | 2026-12-21 |
| [0010](0010-dependencies-two-weeks-old-and-pinned.md) | Dependencies at least two weeks old, and pinned | Accepted | 2026-12-20 |
| [0011](0011-schema-series-checked-at-startup.md) | The database records its schema series, checked at startup | Accepted | 2027-01-01 |

The other entries of the Decisions Log get records in the same form over time, the ones that
reviewers and implementers rely on first.
