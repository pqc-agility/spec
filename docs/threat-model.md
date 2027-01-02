# Threat model

Status: draft for the expert review (Road to 1.0, step 4), 2026-12-29. It covers PQC Agility as
built today (Rust core `0.1.0-beta.13`, the C ABI and the Python, PHP, Node.js and Java packages).

The product-level model is [Blueprint v8.2, Section 3](pqc_cryptographic_agility_architecture_blueprint_v8_2.md#3-threat-model):
assets, trust boundaries, adversaries and what is out of scope. This document makes it concrete
in three ways:
* the **assumptions** everything else depends on;
* each **mode** of protection;
* each **component** of the implementation.

For each it says what is protected, against whom, by which mechanism, what remains, and which test
checks it. PQC Agility implements no cryptographic algorithm. It uses established libraries
(AWS-LC through aws-lc-rs, OpenSSL 3.5, RustCrypto), so a flaw in an algorithm or its
implementation is a provider risk, reduced by choice of provider and by rotation (Section 4.9).

## 1. Assumptions

If one of these does not hold, the protections that depend on it do not hold either.

* **A1. Providers are correct.** The cryptographic libraries implement their algorithms correctly
  and in constant time where they claim to. Checked in part: NIST and project reference vectors
  run against every provider in CI.
* **A2. The secrets store and KMS are the root of trust.** Vault or OpenBao, AWS Secrets Manager
  and AWS KMS keep key material confidential and enforce their own access policies. The library
  cannot protect data from someone who controls them.
* **A3. The process is not compromised.** Code running inside the application, with its rights,
  can decrypt whatever the application may decrypt (Blueprint Section 3.4).
* **A4. Database roles are as granted.** Each part connects with its own account holding only its
  role from `schema/*/09_roles_and_grants.sql`. The runtime role reads key metadata and cannot
  change it.
* **A5. TLS is configured as documented.** In the production profile every outbound connection
  verifies the server and uses TLS 1.3, unless an operator sets `<PREFIX>_TLS_MIN_VERSION=1.2`.
* **A6. Clocks are roughly right.** Message timestamps are checked against each channel's replay
  window; hosts keep time with NTP.
* **A7. Identifiers are surrogates.** Record keys and data-subject identifiers are opaque values
  (such as UUIDv7), not personal data such as email addresses.
* **A8. Organizations confirm partner keys out of band.** A partner's public key is imported
  after its fingerprint is confirmed over a second channel.

## 2. What every protected value gets

Every protected field, file and message is encrypted with AES-256 and then signed, or
authenticated with a MAC. The signature or MAC is checked before anything is decrypted. It covers
the value's context:
* table, column and record key (and the row version where used);
* for files, the file identity and every chunk, through a footer (`FILE_FOOTER:v1`) carrying the
  signature over `FILE:v1`;
* for messages, sender, receiver, channel, endpoint, message identifier and time.

Algorithms and keys come only from the metadata store and the algorithm registry, never from the
value. So a value cannot ask for a weaker algorithm (downgrade), and it cannot be moved to another
row, column, tenant or message without failing verification. The binding names the table and
column, not the schema or database: a value copied to a table of the same name in another schema or
database, under the same keys, still verifies (a known limit of the `v1` formats). An older value
of the same cell is refused only when the application passes a `row_version` that the attacker
cannot roll back too.

Tested by tampering and swap tests in the core and the store adapters, the conformance vectors in
`conformance/`, and fuzzing of every parser (`fuzz/fuzz_targets`: fields, files, messages, key
import, policy packs, text decoding and the C ABI).

## 3. Per mode

### 3.1 Mode A: purpose key

* **Protects against:** database administrators and operators, holders of backups and replicas,
  stolen database passwords, and altered or swapped values.
* **Mechanism:** one symmetric key per key label and version, held by the services that both write
  and read; per-value context binding (Section 2).
* **Remains:**
  * every service holding the key can read every value under that label;
  * blind indexes reveal which rows share a value, and the distribution of values (Blueprint
    Section 8.4);
  * deleting rows is not prevented.

### 3.2 Mode B: public-key envelope

* **Protects against:** everything in Mode A, and a compromised writer. A writer holds only the
  readers' public keys and its own signing key, so what it holds cannot open stored values.
* **Mechanism:** a new data key for each value, encapsulated to the reader's ML-KEM-768,
  ML-KEM-1024 or X25519MLKEM768 public key.
* **Remains:**
  * the separation depends on the secrets store's access policy giving the writer no private key
    (A2), which the library does not control; readers check signatures with the public key and
    never load the signing key (from 0.1.0-beta.12), so the policy can also refuse readers the
    signing key;
  * a writer that also holds the blind-index key can confirm guesses of a value;
  * a writer with a MAC instead of a signature can create values its readers will accept.

### 3.3 Mode C: key per person

* **Protects against:** everything in Mode A, and the copies that survive deletion. After erasure,
  every copy of that person's values, including those in backups and replicas, stays unreadable.
* **Mechanism:**
  * a random key per data subject and purpose, wrapped by a key-encryption key (local, Vault or
    OpenBao Transit, or AWS KMS) and bound to the value (`DB_FIELD_SUBJECT:v2`);
  * erasure destroys the wrapped key and records a tombstone, so the label cannot be silently
    reused;
  * retention rules and legal holds defer erasure until nothing keeps the data; each legal hold
    is a record of its own, and the keys stay held while any hold is open;
  * an open hold record defers every label of its data subject, and a key created while a hold is
    open starts out held;
  * erasure events form a hash chain (`ERASURE_EVENT:v1`) that names the hold each hold event
    placed or released; verification fails on an event changed outside the library or inserted between two others,
    a chained event or the chain head missing, or a change to the events written before the
    chain began (the head records their number);
  * after a restore of the subject keys, the replay checks that chain first, then deletes again
    what was erased since, sets the holds again from their records, and records a `replayed`
    event for each data subject it changed.
* **Remains:**
  * values the application keeps outside Mode C fields (other columns, blind indexes, logs,
    caches) must be deleted by the application; `process_due` reports what it erased for that
    reason;
  * a copy of the wrapped key taken before erasure, together with the key-encryption key, can
    still open values: backups of the subject-key table, and older versions of a Transit or KMS
    key-encryption key that can still unwrap, last as long as they are kept;
  * an engine in another process keeps an unwrapped subject key until its next operation (the
    key change check, on by default), or, with the check off, for up to `cache.key_ttl_seconds`
    after the erasure (at most 10,000 keys per engine); an operation already running when the
    erasure commits finishes with the key it holds;
  * someone who can write to the database (the erasure operator's credential, or the schema
    owner) can remove the newest erasure events and set the chain head back to match, add a
    well-formed event at the end (the hash is not keyed), or rebuild the chain. From
    0.1.0-beta.15, signed checkpoints cover this chain as they cover the audit log (contracts
    Section 4.5): a removal, addition or rebuild up to the latest checkpoint fails verification
    against that checkpoint, signed with a key the database cannot use; events after the latest
    checkpoint can still be removed or added without trace, and the next checkpoint signs the
    chain as it finds it, so it would cover them too: verify the chain before writing each
    checkpoint, write checkpoints on a schedule, and keep copies outside the database (a deleted
    checkpoint row shows only against the external copy). A report saved from an earlier verification
    (`verifyEventChainWith(previous)`) still works, unsigned, up to its own position;
  * the erasure operator's credential may update only the columns the library changes (the
    chain head's last event, hash and time; a hold record's release columns), so the record of
    where the chain began and who placed a hold stay as written. A hold record inserted, closed,
    re-opened, or given another releasing actor or reference directly (the reference is compared
    exactly, case and accents included), with no matching event, fails verification; but the same credential can also append a well-formed, chained
    `hold_placed` or `hold_released` event and move the head (the hash is not keyed), and then
    verification passes, until signed checkpoints. The release time is not compared with its
    event. On a database just upgraded, the credential can also create the chain head before
    the library does, with chosen counts of the events written before the chain. A grant of UPDATE at database level, or directly to a login user, is not narrowed
    by the upgrades. The schema owner's credential can still change everything: the hold
    records themselves are not part of the chain, and the replay trusts them as stored;
  * the replay compares a key's creation time (the application server's clock) with the
    erasure event's (the erasure service's clock): keep the clocks synchronized;
  * an erasure service of an older library version, still running after the upgrade, writes
    events without hashes (verification then fails until the schema owner records them in the
    chain head) and does not move the erasure counter, so update every service that writes
    erasure data together.

### 3.4 Messages between organizations (`WIRE:v1`)

* **Protects against:**
  * network attackers, including "harvest now, decrypt later";
  * relays that read or alter payloads;
  * replay;
  * misdelivery to another receiver, channel or endpoint.
* **Mechanism:**
  * payloads signed by the sender's registered key and encrypted to the receiver's KEM key;
  * the receiver checks the signature against keys it imported, the binding to receiver, channel
    and endpoint, the timestamp against the channel's replay window, and records each message
    identifier in its replay table;
  * partner keys can be checked against a fingerprint on import (`fingerprint_mismatch`).
* **Remains:**
  * a partner acting within its own registered keys;
  * traffic metadata (timing, sizes, endpoints);
  * a partner key imported without confirming its fingerprint (A8);
  * within one organization, the parts that send and receive share a deployment's keys; the sending
    part loads only its signing key and the receiver's public key, and the receiving part only its
    decapsulation key and the sender's public key (from 0.1.0-beta.13), so the secrets store's
    policy can keep each part's private key from the other (A2);
  * replay after a failover to a database without the replay table's recent rows: the table must
    be replicated with the rest. A message identifier is kept until the message is no longer
    fresh, counted from the later of its arrival and its timestamp.

### 3.5 Files

* **Protects against:** storage and cloud-provider insiders who read, cut, reorder or replace
  parts of a file.
* **Mechanism:** chunked encryption with a signed footer that lists the chunk count, the total
  length and every chunk's hash, so a range can be read and verified without the whole file.
* **Remains:**
  * object sizes and access patterns;
  * replacement of a whole object by another valid one under the same key, or an older version
    of it, unless the application passes the `file_id` it expects when opening
    (`open_file_expecting`, from 0.1.0-beta.12).

## 4. Per component

### 4.1 Cryptographic core (`pqc-agility-core`)

* **Must:**
  * verify before decrypt and bind context;
  * take algorithms only from the registry and metadata;
  * wipe secrets from memory after use (`zeroize`);
  * compare tags in constant time through the providers.
* **Threats:** forged or moved values, context confusion, downgrade, secret residue, misuse of a
  primitive (nonce reuse, weak key-derivation input).
* **Checks:** reference and conformance vectors, tampering tests, fuzzing; `unsafe` is forbidden
  outside the permitted modules, and CI checks this (`ci/check-unsafe.sh`).

### 4.2 C ABI (`pqc-agility-ffi`)

* **Must:**
  * never let a panic cross into C, including hidden ones such as `eprintln!` on a closed standard
    error (warnings write with errors ignored);
  * validate every pointer and UTF-8 input;
  * give every returned string one owner, and wipe it when freed;
  * refuse a handle after it is closed, or in a forked child;
  * refuse unknown operations and unknown request fields;
  * never put secrets in error JSON.
* **Checks:**
  * the boundary tests and the end-to-end tests against PostgreSQL run under Valgrind in CI;
  * fuzzing of the C ABI (`fuzz_targets/c_abi.rs`);
  * the shared `binding-requests-v1` tests in every language package.

### 4.3 Language packages (Python, PHP, Node.js, Java)

* **Must:** add no behaviour of their own (Conventions Section 6); the one exception is naming
  their runtime (`language_runtime`) in the engine's provider inventory; install only the native
  library whose hash the release lists; keep the reason codes; never log values.
* **Threats:** loading a substituted native library; a package that silently changes a default.
* **Checks:**
  * each package's CI runs the same reference vectors and request tests as the core;
  * PHP, Node.js and Java check native archives against the SHA-256 hashes in `native.json`.

### 4.3a Native backends (Node.js from 0.2.0-beta.2, preview)

A native backend runs the formats and rules in the language and each algorithm's primitives in
the language runtime's cryptography (Blueprint Section 6.4). It is off by default; one setting
(`crypto.backend`) returns every algorithm to the core, and values move between the two without
migration.

* **Must:** give the core's output for the same input and steps, and refuse what the core refuses
  with the same reason and message; import keys only in the core's stored forms (keys are
  generated by the core, never by a native backend); refuse at startup a setting it cannot serve;
  never report an algorithm as native that it does not run.
* **Threats:** a difference from the core that lets a value verify in one and not the other (a
  malformed public key, signature, tag or ciphertext accepted by one); key material left in the
  language's memory; a weaker or unvalidated module standing in for a validated one; a setting
  that silently falls back to another backend.
* **Limits, stated to users:**
  * in Node.js, private keys imported for a key set live in OpenSSL `KeyObject`s until the
    garbage collector frees them, and copies made by the JavaScript engine cannot be reached;
    releasing a key set zeroes the key bytes held in JavaScript, except while a file still uses
    them;
  * `node:crypto` runs on Node.js's OpenSSL, which is not a validated module: with
    `require_validated_module` the native backend is refused;
  * the native backend is a preview: formats are final, the native code is newer than the core.
* **Checks:**
  * the reference vectors of every core operation (`core-operations-v1`), byte for byte, and the
    backend settings vectors (`backend-map-v1`);
  * cross-checks both ways against the core for every key set kind: what one produces, the
    other opens or verifies; and the same refusals for malformed and tampered input;
  * a startup probe that runs each algorithm rather than trusting version numbers; MAC and
    commitment comparisons in constant time.

### 4.4 Store adapters (PostgreSQL, MySQL, MariaDB)

* **Must:**
  * use only parameterized SQL, with identifiers checked against a fixed pattern;
  * use each part's least-privilege role;
  * use verified TLS in production;
  * bound every wait (pool, connect, statement);
  * report failures as typed reasons with no driver text.
* **Threats:**
  * SQL injection through table, column or schema names;
  * a runtime credential that can change key metadata;
  * hanging calls during an outage;
  * error messages that leak data.
* **Checks:**
  * tests of each role's grants on all three databases;
  * fault tests with the database cut, slowed or restarted;
  * the reference schema's grants (`09_roles_and_grants.sql`).

### 4.5 Secrets store and KMS clients (Vault, OpenBao, AWS)

* **Must:** verified TLS (TLS 1.3 in production); tokens and passwords only from the environment or
  files (`_TOKEN_FILE`, `_PASSWORD_FILE`), never from the configuration file; bounded retries and
  timeouts; a key cache with a lifetime (`cache.key_ttl_seconds`, default 300).
* **Threats:** plain HTTP; a token in a file that is committed; a long outage of the store.
* **Checks:** plain HTTP is refused in production; a connection allowed TLS 1.2 writes a JSON
  warning line (`tls12_allowed`) when its part starts and is listed in the CBOM as TLS 1.2; CI runs
  the adapters against OpenBao
  (Transit, KV, Kubernetes authentication); stress tests cover a server that stops answering
  (`crates/pqc-agility-ffi/tests/stress.rs`).
* **Remains:** the cache keeps keys in process memory for its lifetime (A3).

### 4.6 Key metadata, provisioning and policy

* **Must:**
  * separate the runtime (read-only) from provisioning, policy administration and erasure, each
    with its own credential; the provisioning part may run without a secrets store for policy
    administration only, and then refuses to add, import or destroy key material
    (`invalid_config`); the erasure part needs none;
  * require a second person to approve a rotation;
  * check every new key version against the tenant's policy profile;
  * keep the history of every change.
* **Threats:** an attacker with the provisioning credential registers its own keys, or weakens a
  profile.
* **Remains:** this is detected (audit log, policy evaluation, CBOM), not prevented (Blueprint
  Section 3.3).

### 4.7 Audit log and checkpoints

* **Must:** chain every key lifecycle event and every erasure event by hash; detect a rebuilt
  chain through checkpoints signed with ML-DSA-65 keys that the checker trusts (interface
  contracts Section 4.5). Trusted keys come from configuration, never from the database.
* **Must:** a lost set of checkpoints does not pass as checked: a verification can require a
  number of checkpoints and the events they must cover, and reports the stored checkpoints
  missing from the copies kept outside the database.
* **Must:** only an active, trusted key for that chain writes checkpoints. A key rotated out keeps
  the status `verify_decrypt_only`, so older checkpoints stay verifiable; a `disabled` key's
  checkpoints are skipped and listed; a `compromised_revoked` or `destroyed` key's checkpoints
  fail, naming the key.
* **Separate signers (optional):** one signer for both chains means one key, and one set of
  signing permissions, for the policy administrator and the erasure operator. An
  `erasure_checkpoints` section gives the erasure chain its own signer and trusted keys, and
  each trusted key can be limited to one chain.
* **A bad stored checkpoint** (signed by a key later marked `compromised_revoked`, or a row
  someone inserted) makes every verification that includes the stored rows fail until it is
  dealt with. No library role can delete a checkpoint; the schema owner quarantines it: export
  the row's JSON form, keep it with the incident record, delete the row, and move its external
  copy aside the same way. Verification then passes again, and the incident record keeps the
  evidence.
* **Checks:** tests alter, delete and rebuild events with a test-only account that has write
  access, add a second branch to a chain, and require verification to fail; grant checks show
  that the runtime, provisioning and auditor roles cannot insert checkpoints.
* **Nothing checked never passes:** a request that asks for checkpoints and ends with none to
  check is refused, and so is one where every checkpoint given was signed by a `disabled` key
  (a stored row can name such a key without a valid signature, since its checkpoints are not
  verified). The erasure replay, which checks the stored checkpoints by default when trusted
  keys are configured, is refused when none are there; `include_stored` false replays on the
  hash chain alone, as an explicit choice.
* **Separate signers stay separate:** with an `erasure_checkpoints` section, list its signer key
  for `data_subject_erasure_events` only (its `chains`), and do not trust it for the audit chain
  in `audit_checkpoints`; otherwise the erasure operator's host could sign audit checkpoints. The
  library refuses such a configuration (`invalid_config`) when a key listed in
  `erasure_checkpoints.trusted_keys`, by id or by public key, is trusted for the audit chain.
* **Inventory rows:** the provider inventory is evidence for review, not a protection; compare it with the deployment's own records.

### 4.8 Policy data packs

* **Must:** carry only published facts, each with its source and how it was checked; never edit a
  fact in place; reach installations with a verifiable origin.
* **Mechanism:** every pack file has a Sigstore build-provenance attestation from this repository's
  workflow; an import adds rows and never changes those already there.
* **Threats:** a forged or altered pack that enables a weak algorithm or moves a date.
* **Checks:**
  * strict validation in CI: every enabled algorithm must be permitted by a publication its
    profile follows;
  * the post-import checks on MySQL, MariaDB and PostgreSQL.

### 4.9 Agility itself

* **Must:**
  * algorithms change through policy and rotation, never through code;
  * values of old and new key versions coexist and stay readable until migrated;
  * the policy evaluator and the CBOM show what still uses an algorithm that a followed
    publication deprecates.
* **Threats:** a rotation that leaves values unreadable; a migration nobody can see.
* **Checks:**
  * the rotation tests, including the fault test that cuts the database at every step;
  * the live CBOM checked against the CycloneDX 1.6 schema;
  * policy resolution vectors.
* **Remains:**
  * fixed choices in the `v1` formats (HKDF-SHA-256) and the public key fingerprint (SHA-256);
    Section 6 lists them as questions for the review;
  * engines record their provider inventory and connections when they open (one row per distinct
    observation, refreshed at most hourly); if that write fails, the engine still opens and warns
    (`inventory_not_recorded`), so the CBOM's module section can lag behind a node that cannot
    write it.

### 4.10 Releases and supply chain

* **Must:** reproducible builds from pinned dependencies; signed and attested releases; no stored
  publishing tokens where trusted publishing exists.
* **Mechanism and checks:**
  * crates.io and npm by trusted publishing with provenance;
  * Maven Central files signed with a published key;
  * native archives listed with SHA-256 in each release;
  * dependency advisories, licences and sources checked in CI (`supply-chain`, OSV-Scanner);
  * CodeQL and OpenSSF Scorecard.

## 5. Out of scope

As in Blueprint Section 3.4:
* a compromised application process or secrets store;
* insiders acting within their authority (made auditable, not impossible);
* denial of service, traffic analysis, and side channels outside the providers;
* compromised user devices;
* legal compulsion.

## 6. Questions for the expert review

1. Are the context bindings of Section 2 complete for each format, including the row version and
   the file footer? Should a `v2` field format bind the schema or database name (Section 2)?
2. Is HKDF-SHA-256 inside the `v1` formats acceptable where a regime ends SHA-256 after 2030 (ASD),
   and should the fingerprint carry an algorithm label?
3. Is the Mode B separation sound when the writer also signs, and what should the documentation
   require of the secrets store's access policy?
4. Is Mode C erasure complete given key caches, Transit or KMS key versions, and backups of the
   subject-key table?
5. Are the replay window and the replay table's retention enough against delayed replays across
   failovers?
