# Stability and Versioning

What stays the same from one PQC Agility release to the next, what may change, and how a change is announced. It covers the Rust crates, the C library, the language packages (Python, PHP, Node.js, Java), the database schema, and the specification's formats and vectors.

PQC Agility is a beta. It is good for evaluation and prototypes, not yet for production data. This page says what you can already rely on, and what can still change before 1.0.

## 1. What is stable now

| Part | Stability during the betas |
| :--- | :--- |
| **Byte formats** (protected values `v1`, wire envelope `v1`, the file format, `AUDIT_EVENT` and `ERASURE_EVENT:v1` hash inputs) | Stable within a series. A value written by any release opens with every later release of its series and with every implementation, Rust core or native. One exception before 1.0: 0.2.0 started afresh (times in microseconds: the wire envelope's `sent_datetime_epoch`, the event epochs) with the labels kept, so 0.1.0 data and messages are refused (decision records 0007 and 0008). Otherwise a format changes only as a new version tag inside the value, and readers keep reading the old version. |
| **Conformance vectors** ([`conformance/`](../conformance/README.md)) | Stable within a series. An existing vector changes only with a format change, under a new version tag; 0.2.0 regenerated the vectors whose times moved to microseconds, under the same ids. New vectors are added. |
| **Database schema** (MySQL, MariaDB, PostgreSQL) | Changes come with an upgrade script in `schema/<database>/upgrades/` and a changelog entry under *What to check*. Existing data is kept. One exception before 1.0: 0.2.0 starts afresh (times in microseconds) and needs a new database; there is no upgrade from 0.1.0. Run the upgrade before updating the services that need it; the changelog names them. |
| **C library** (the C ABI) | Versioned separately from the library: `pqca_abi_major` reports the major version (2 now). Within major version 2 the ABI only grows: new operations and new optional request fields. Anything else is major version 3 (contracts, Section 4.6). On Linux and macOS the library records its versioned name, `libpqc_agility.so.2` and `libpqc_agility.2.dylib` (from 0.1.0-beta.15), so a program linked against major version 2 never loads a library of another major version; the release archives carry that name as a link to the library. |
| **APIs** (Rust crates and the language packages) | May change between betas. Every change is in the changelog under *What to check*, and a change that breaks code is marked **Breaking**. |
| **Configuration** (environment variables and settings) | Names and defaults may change between betas, with a changelog entry. A setting is not silently given a new meaning. |
| **Error reasons** | Stable names. A new reason may be added. Renaming or reusing an existing one would be a **Breaking** changelog entry. |

## 2. Version numbers

* Every part follows [Semantic Versioning](https://semver.org/). The Rust crates and the four language packages are released together with the same version number.
* A beta is `0.1.0-beta.N`. Before 1.0, the minor number marks a stage. The 0.1.0 betas build the Rust core and the packages over it. The 0.2.0 betas add native backends (Java and Node.js first), and the support matrix marks each backend's maturity.
* A version range such as `^0.1@beta` (Composer) or `^0.1.0-beta.14` (npm) stays within one minor version. Moving to a new stage, such as 0.2.0, is your decision, made when you update the range.
* The specification gets its own version when it is opened for independent implementations.

## 3. Deprecation and removal

**Before 1.0:**
* A method, option or operation that will go is first marked deprecated, with the replacement named in its documentation and in the changelog's *Deprecated* section.
* It is removed in a later beta and listed under *Removed*.
* Something that has never been in a release can be removed in the same release that deprecated it. In 0.1.0-beta.14, for example, the engine's own legal hold and erasure methods were removed in favour of the erasure service.

**From 1.0 on:**
* A name, default, option or error reason is deprecated in a minor release, with a warning where the language has one, and removed no earlier than the next major release.
* Each breaking change comes with a migration note.
* A byte format, and the reading of data written in it, is never removed while such data can still exist.

## 4. Older versions

* Fixes, security fixes included, go into the next release; there are no fix releases for older betas.
* A security advisory names the affected versions and the version that fixes the problem, and advises upgrading. See each repository's `SECURITY.md` for private reporting.
* Data written by an older version stays readable (Section 1). Run the schema upgrades in order when you skip versions.

## 5. What 1.0 will add

1.0 is a promise, not a date. It requires:
* the formats, the schema and the C ABI frozen under the rules above;
* the language packages' APIs settled, so that changes follow Section 3;
* the specification opened, with conformance vectors for every format and operation;
* the reviews in the [engineering standards](engineering-standards.md) completed for the release, including an independent review.

Until then, check the changelog's *What to check* list at every update.
