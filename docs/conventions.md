# Conventions

Status: accepted (2026-12-28). Every new name, option and message follows these rules, and a
change to an existing one is proposed with a design note (Section 9) and listed in the
changelogs.

PQC Agility adds cryptographic agility on top of established cryptographic libraries; it does not
implement algorithms. Its value is that application code stays the same while algorithms, keys and
formats change. That only holds if the names, defaults and messages applications depend on are
stable and predictable, which is what these rules are for.

## 1. Operations

* Operation names are `snake_case` verbs with their object: `protect_field`, `add_key_version`,
  `import_counterparty_keys`. Read-only listings use the noun when the verb adds nothing
  (`operations`, `checkpoints`, `public_keys`).
* Each language package uses its own idiom for the same name: `protect_field` (Python, Rust),
  `protectField` (PHP, Node.js, Java). Request and response fields keep their `snake_case` names in
  every language, because they are the wire contract and appear in support requests and logs.
* An operation belongs to one handle kind (engine, provisioning, erasure, core), by who is allowed
  to perform it, not by convenience.

## 2. Request and response fields

* `snake_case`. A duration has its unit in the name and is in seconds (`replay_window_seconds`,
  `key_ttl_seconds`); a point in time has none (`expires_datetime`, `sent_datetime_epoch`; see
  Section 4 for times and durations).
* Bytes travel as Base64 in fields ending `_b64`; identifiers (organizations, counterparties,
  messages) are UUID text.
* Versions (`key_version`, `row_version`) are unsigned 32-bit integers; a string of ASCII digits is
  accepted because database drivers return `bigint` as text. Nothing else is coerced.
* A field the operation does not read is refused (`invalid_request`), so a misspelt option never
  passes silently. Optional fields have one documented default.
* Checks that a caller can supply are optional fields beside the value they check
  (`fingerprint` beside `public_key_b64`); leaving them out never weakens a default.

## 3. Stored names

* Database columns follow the reference schema (`spec/schema`) and the standard column names of
  the storage guide: `org_id`, `key_label`, `key_version`, `<column>_ds`, `<column>_bi`,
  `<column>_key_label`, `<column>_key_version`, `data_subject_id`, `row_version`.
* Key labels name a purpose and a kind of store (`db.`, `files.`, `logs.`), never a column.
* Byte formats carry their version in the value (`v1`); a new format is a new version, never a
  silent change to an old one.

## 4. Configuration

* One file per service part (`pqca.json` or the language's equivalent), top-level sections by
  concern: `profile`, `service_name`, `crypto`, `database`, `secrets`, `key_wrapping`,
  `subject_values`, `audit_checkpoints`, `erasure`, `cache`, and the library's one `time_zone`.
* Times are stored in UTC, to the microsecond (from 0.2.0): `*_datetime` (`timestamp(6)` or
  `DATETIME(6)`) and `*_datetime_epoch` (microseconds since 1970-01-01T00:00Z) come from one clock
  reading, so they record the same instant. Every instant is named `<what>_datetime_epoch`
  (`event_datetime_epoch`, `sent_datetime_epoch`, `since_datetime_epoch`), next to
  `<what>_datetime` where it is stored; every epoch, in a column, a signed record, a message or
  an input, is microseconds, so names carry no unit suffix. A duration names its unit, in
  seconds (`window_seconds`, `key_cache_ttl_seconds`). UUIDv7 identifiers keep milliseconds, as
  RFC 9562 defines. Showing times in a user's or tenant's time zone, and converting what a user
  enters to UTC before a query, is the application's work. The library has one time zone setting,
  top-level `time_zone`, for every calendar date it reckons (erasure dates, and the policy dates a new key version is
  checked against); the CBOM export's inventory window stays on its UTC timestamp. It takes
  an IANA time zone name (`Asia/Kolkata`), whose rules include daylight saving, never an
  abbreviation (`IST`) or a fixed offset (`+05:30`). The zone only picks a calendar date; it never
  changes a stored time.
* Labels (domain tags such as `WIRE:v1` and `AUDIT_EVENT:v1`) stay as they are when the
  specification moves to a new version (0.2.0 moved every epoch to microseconds and kept the
  labels); the specification version says what the fields mean. Where data must say which
  specification version wrote it, it carries that as a value.
* SQL in the library, its examples and its tests writes UTC: PostgreSQL `now() AT TIME ZONE 'UTC'`
  (or a bound UTC value) into a `timestamp` column, MySQL and MariaDB `UTC_TIMESTAMP(6)`; never a
  bare `now()`, `NOW()` or `CURRENT_TIMESTAMP` into a column without a zone, as those follow the
  database session's time zone. A `*_datetime` and its `*_datetime_epoch` record the same instant.
* Older systems convert at their own edge: one that still sends `IST`, `EST` or `+05:30` maps it to
  UTC, or to an IANA name, before calling the library. Only the application knows which place its
  abbreviation means, so the library refuses it rather than guess. Native backends follow the same
  rule (UTC inside, IANA names for zones), each with its language's own time zone support.
* Time zone names, checked the same way by every implementation (in this order):
  1. `UTC` and `Etc/UTC` are accepted; both are reported as `UTC`.
  2. A name without `/` is refused: abbreviations (`IST`, `EST`, `GMT`, `Zulu`), rule names
     (`EST5EDT`, `CET`), offsets (`+05:30`, `UTC+5:30`) and the empty string.
  3. Any other `Etc/` name is refused (`Etc/GMT`, `Etc/GMT-5`): a fixed offset ignores daylight
     saving.
  4. The name must be in the time zone database in use, spelt exactly as there: `asia/kolkata` is
     refused with the correct spelling in the message; an unknown name (`Asia/Bangalore`) or a
     path (`../../etc/passwd`) is refused.
  5. Accepted names keep their spelling, including links kept for older systems (`Asia/Calcutta`,
     `US/Eastern`, `Europe/Kiev`) when the database has them. Whether it does depends on the
     host: on Linux the Rust core reads the system database, and some distributions ship links in
     a separate package (Ubuntu's `tzdata-legacy`). Prefer the current name (`Asia/Kolkata`,
     `America/New_York`, `Europe/Kyiv`), which every database has.
  Refusals are `invalid_config`. The Rust core's test `erasure_time_zone_names` holds examples of
  rules 1 to 4, and a native backend runs the same examples.
* Secrets and addresses come from environment variables, never from the file. Each part
  (application, provisioning, policy administration, erasure) has its own prefix, named by
  `env_prefix`, so each runs with its own least-privilege account.
* Environment variables are `<PREFIX>_<NAME>` in upper case. The same name means the same thing
  for every connection: `_ADDR` or `_HOST`/`_PORT`, `_CA_FILE`, `_TLS_MIN_VERSION`, `_TIMEOUT_MS`,
  `_RETRIES`. A secret has a `_FILE` form (`_PASSWORD_FILE`, `_TOKEN_FILE`), preferred over the
  plain variable.
* Safe by default, and the production profile refuses unsafe settings: TLS required, TLS 1.3 for
  every outbound connection unless `_TLS_MIN_VERSION=1.2` is set, no plain HTTP, no development
  key store. An option that weakens a default says what it allows (`_ALLOW_PLAIN_HTTP`).
* Every option has a design note (Section 9) before it ships.

## 5. Errors

* Every failure has a reason code from one closed list (`crypto_core.rs`, `Reason`), the same in
  every language; applications branch on the reason, never on the message.
* `invalid_request`: the request does not match the operation (a missing, unknown or misspelt
  field, a value of the wrong type or form); the caller corrects the call.
  `invalid_input`: the request is well formed, but a value cannot be used, or the environment lacks
  what the part needs (a required variable such as `<PREFIX>_HOST` or `<PREFIX>_APP_SCHEMA`, or a
  table in the application schema).
  `invalid_config`: the configuration file cannot be used (an unknown or missing section or option,
  a setting the profile refuses), or the part is not configured for the operation.
  `store_*`: the database or secrets store failed.
  Every guide's table of reasons uses these definitions, and the configuration guide lists what to
  do for each.
* Cryptographic failures (`mac_invalid`, `signature_invalid`, `decryption_failed`, ...) give only
  their reason: no detail that could tell one failure from another.
* Store failures may name a fixed table and the SQLSTATE. No message ever contains a value, a key,
  plaintext, SQL text or a driver's own message.
* Messages are short and say what to do when the fix is known ("set PQCA_LIBRARY", "preload this
  package with opcache.preload=...").
* A feature a backend or version lacks fails with a message naming the edition or version needed.

## 6. Packages for each programming language

* Same operations, fields, reasons and defaults as the Rust core; no package adds behaviour the
  core does not have. A native backend, where offered, passes the same reference vectors.
* Each package follows its ecosystem: exceptions with the reason as a property, async where the
  runtime expects it, the platform's way of loading native code.
* All text is UTF-8. Values in any human language and script (names, addresses, free text) are
  protected, compared and searched the same way; no package changes or normalises them on the way.

## 7. Versions and change

* Semantic versioning. Before 1.0, a beta may change behaviour; each changelog entry says what to
  check when updating. Byte formats `v1` are stable; the schema changes only with an upgrade script.
* After 1.0: a name, default or reason is removed only after a deprecation in a minor release.
* The full statement: [Stability and versioning](stability-and-versioning.md).

## 8. Documentation

* Clear, encouraging and factual; examples run in CI.
* Terms follow the Blueprint v8.2, Section 7.1: each algorithm named by its job; "post-quantum hybrid"
  in text.

## 9. Design notes

Each new option, name or default gets a short note in the changelog entry or the design document
of its crate: what it is for, the alternatives considered, the default and why, and how it
interacts with the production profile.

## 10. Audit of today's names against these rules (2026-12-28)

Consistent: operation names, request fields and units, `_FILE` secrets, production TLS 1.3 for
every connection, no plain HTTP in production, reasons the same in every language.

Resolved or in progress:
1. The website's OpenBao/Vault table read as if TLS 1.2 were the default. Fixed: production
   applies TLS 1.3 to these connections too.
2. The policy-administration part needed a `secrets` section although it never reads key material
   (try-out finding 31). Done for beta.10: `secrets` is optional for the provisioning and erasure
   parts; without it, provisioning refuses to write or destroy key material with `invalid_config`.
   The engine still requires it.
3. Java `Erasure.processDue` returned `Object` (try-out finding 22). Done for beta.10: a list of
   maps with `request_id`, `org_id`, `data_subject_id` and `key_label`, as in the other languages.
4. TLS 1.2 stays available in production through `_TLS_MIN_VERSION=1.2`, with no end date. TLS 1.2
   has no post-quantum key exchange, but no authority sets one end date for it (see
   [regulatory sources](regulatory-sources.md); Australia's ASD requires TLS 1.3 only, and BSI ends
   TLS 1.2 after 2031). Decided: TLS 1.3 is the default and TLS 1.2 an explicit opt-out; each
   regime's date is a policy-pack milestone (pack 2026.12.6); no date is built into the library.
   Done in 0.2.0-beta.1: the opt-out is visible at startup and in the CBOM. Every part writes a
   `tls12_allowed` warning line at startup; the engine, provisioning and erasure parts record
   their provider inventory with each connection's TLS versions (the checkpoint signer's
   connection, `checkpoint_signer`, among them), and the CBOM marks a connection that accepts
   TLS 1.2 as quantum-vulnerable (Blueprint Section 6.2).
5. `invalid_request` and `invalid_input` were easy to confuse. Done: both kept, defined in
   Section 5 together with `invalid_config`, and used in every guide's table of reasons.
