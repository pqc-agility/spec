# Interface Contracts (v1)

**Companion to:** [Blueprint v8.2](../docs/pqc_cryptographic_agility_architecture_blueprint_v8_2.md). Notation and type mappings: [README](README.md).

The library is organized as **ports and adapters**. Application code calls the **runtime** and **provisioning** services (Sections 1–3). Those services depend only on **ports** (Section 4), which adapters implement for a concrete secrets store, database, or cryptographic provider. The reference MySQL adapter schema is in [`schema/mysql/`](../schema/mysql/). Opening a runtime, provisioning or erasure service reads the schema series from `schema_versions` in the keys schema and refuses a database created from another series, or one without the table, with `invalid_config` (from 0.2.0).

```text
 Application code (Rust directly; other languages through a language package)
   │  inbound port for other languages: the C ABI (Section 4.6), one adapter per language
   │  runtime operations                provisioning operations
   ▼                                    ▼
 ICryptoAgilityEngine  ICryptoAgilityProvisioning  IErasureService  IPolicyEvaluator
   │
   ▼  ports
 IKeyMetadataRepository · ISecretKeyStore · ICryptoProvider (provider chain) · IAlgorithmRegistry
 IPolicyRepository · IFieldPolicyRepository · IWireChannelPolicyRepository · IReplayGuardStore
 IStorageBindingAdapter · IDataSubjectKeyRepository · IAuditLog · IRotationJobRepository · IClock · IIdGenerator
```

### Execution Model (sans-I/O core)

The library separates computation from input/output so that one design serves synchronous and asynchronous Rust hosts and every language that calls the Rust core through FFI, whatever its concurrency model.

| Layer | Contents | I/O | Offered as |
| :--- | :--- | :--- | :--- |
| **Crypto core** (`ICryptoCore`) | Canonical encoding, encryption, signatures and MACs, key derivation, envelope and file framing, verify-before-decrypt | **None**: no database, network, file, or clock access; callers pass resolved keys, metadata, and the current time | Synchronous functions; thread-safe; the FFI surface |
| **Resolution** (`IKeyResolver`) | Field and channel policy lookup, key metadata, secrets-store access, caching (`key_cache_ttl_seconds`) | Through the ports in Section 4 | Synchronous, and asynchronous for Rust hosts |
| **Persistence** | Library-owned stores (key metadata, policy, audit, history, replay guard) through repository adapters; protected business data written by the host | Through adapters | Library-owned: synchronous and asynchronous adapters. Business data: the host's own driver, ORM, and transaction |

* `ICryptoAgilityEngine` (Section 1.2) is the composition of resolution and the crypto core, offered in a synchronous form for every language and an asynchronous form for Rust hosts.
* **The library never starts, owns, or nests an async runtime** inside a host's runtime. Asynchronous adapters are written against the host's runtime where the database driver allows; synchronous adapters are the default behind FFI.
* **Host-implemented ports:** a host may implement the repository ports in its own language (for example, with its own asynchronous driver) and pass the resolved keys and metadata into the crypto core. The byte formats and conformance vectors are identical either way.
* **Long-running calls:** most core operations complete in well under a millisecond; SLH-DSA signing and large files take longer. Hosts with an event loop run such calls on worker threads (`spawn_blocking` in Rust, `run_in_executor` in Python, `Task.Run` in .NET, worker threads in Node.js). Files are processed chunk by chunk, so each call is bounded.

**Blocking and asynchronous forms in practice**

* **Rust hosts:** the engine logic is written once, asynchronously (`AsyncEngine`), against runtime-neutral asynchronous ports (boxed `Send` futures; the core crates depend on no runtime). The blocking `Engine` drives the same logic over blocking ports wrapped as always-ready futures, without a runtime; a future that is not ready fails closed. Both forms therefore take identical decision steps and produce identical bytes. The host chooses the form in code; adapters are chosen by configuration. A blocking adapter serves the asynchronous engine through the `Offload` bridge, which runs each call on the host's blocking pool (`BlockingExecutor`, e.g. `tokio::task::spawn_blocking`); native asynchronous adapters implement the asynchronous ports directly. Files: the blocking engine streams through `Read`/`Write`; asynchronous hosts obtain the keys (`fileKeysForWrite`, `fileKeysForRead`) and drive the core's file sealer and opener with their own I/O.
* **Other languages:** a language package (PQC Agility for \<language\>, Blueprint Section 6.4) with two settings: `crypto.backend` (`native`, `core`, or `auto` with a provider order and per-algorithm pins) and `io` (`native` drivers and SDKs, or the `rust` adapters). Its native backend is held to the same conformance vectors as the core. The C ABI (`include/pqc_agility.h`) offers three forms, all available: **engine** (`pqca_engine_*`; the Rust adapters do the I/O), **sans-I/O** (`pqca_core_*`; the host's own runtime does the I/O and passes resolved keys to the core: Node.js, Python asyncio, .NET, Java virtual threads, the PHP request model), and **provider** (single primitive operations on the same core handle, so a native implementation running `auto` delegates individual algorithms to the core). In the sans-I/O form, resolved key sets are imported once and named by an opaque `keys_id` (secret material crosses the boundary once; release or close wipes it); fields, blind indexes, log fields, Mode C subject fields, and wire envelopes keep the engine's byte formats, lifecycle rules, and verification order. Mode C opening is two calls (`verify_subject_field` returns a single-use `verified_id`; `decrypt_subject_field` takes it with the subject key), so the host unwraps the subject key only after verification. The provider form serves post-quantum, post-quantum hybrid, and composite KEMs and signatures at security category 3 or above, AES-256-CTR, the registry's MACs, and SHA-2 hashes; classical algorithms only inside post-quantum hybrids and composites; the `X25519MLKEM768` shared secret is the ML-KEM secret followed by the X25519 secret (the order `KEM_DEK:v1` uses). Files are sealed, opened (progressively or by range), and verified as a stream with per-file state under an opaque id; chunks are at most 8 MiB through the C ABI. The engine form has the same file steps (from 0.1.0-beta.14): its start steps name the key label in place of `keys_id`, the engine resolves the keys (`fileKeysForWrite`, `fileKeysForRead`, with the key change check) and makes the UUIDv7 `file_id`, so a package offers `protectFile`, `openFile`, and `openFileRange` over the engine handle while the application moves the bytes. The engine form also offers Mode C subject fields and wire envelopes, with the counterparty, channel-policy, and key-wrapping adapters chosen by configuration. Calls run on worker threads where the host's runtime requires. No Rust async runtime runs inside another language's process.
* **Configuration and startup:** each build publishes a capability manifest (compiled-in providers, adapters, engine forms); startup validates the configured adapters and algorithms against it and fails fast.
* **Non-functional guarantees, verified per form and per binding:** bounded timeouts, retries with backoff, and fail-closed errors in every network adapter; caches with the configured lifetime and explicit invalidation; state recorded only after success (replay store, subject keys, re-wrap compare-and-set), so cancelled or retried calls are safe; blocking work kept off event loops; observability through structured events and metrics that never carry secrets or personal data; the same conformance and behavioural suite, benchmarks with latency budgets, and fault-injection tests (unreachable, slow, or refusing servers) for the blocking form, the asynchronous form, and every binding.

```text
interface ICryptoCore {                            // sans-I/O, synchronous, deterministic apart from fresh randomness
  protectField(keys: ResolvedFieldKeys, ctx: FieldContext, plaintext: Bytes,
               normalizedForIndex?: String) -> ProtectedValue     // blind index when the field is searchable
  openField(keys: ResolvedFieldKeys, ctx: FieldContext, value: ProtectedValue) -> Bytes   // verifies first
  blindIndexes(keys: List<BlindIndexKey>, table: String, column: String, normalized: String) -> List<Bytes>
  // BLIND_INDEX_COMPOUND:v1; parts are (column, normalized value) in the policy's declared order.
  compoundBlindIndexes(keys: List<BlindIndexKey>, table: String, parts: List<(String, String)>) -> List<Bytes>
  // Mode C (Section 9.2): encrypted with the subject key, signed as DB_FIELD_SUBJECT:v2 (with the
  // subject key commitment) with the purpose key version. openSubjectField verifies before it calls
  // subjectKey (unwrap happens after), then checks the key against the commitment before decrypting
  // (subject_key_mismatch). DB_FIELD_SUBJECT:v1 values (no commitment) still open unless
  // subject_values.accept_v1 is false (subject_value_uncommitted). In the C ABI sans-I/O form,
  // verify_subject_field returns { verified_id, committed } and itself refuses a v1 value when the
  // handle's configuration sets accept_v1 to false, so no host can decrypt it.
  protectSubjectField(keys: ResolvedFieldKeys, subjectKey: KeyHandle, subject: SubjectKeyRef, ctx: FieldContext,
                      plaintext: Bytes, normalizedForIndex?: String) -> ProtectedValue
  openSubjectField(keys: ResolvedFieldKeys, subject: SubjectKeyRef, ctx: FieldContext, value: ProtectedValue,
                   subjectKey: () -> KeyHandle) -> Bytes
  protectLogField(keys: ResolvedFieldKeys, ctx: LogContext, plaintext: Bytes) -> ProtectedValue
  openLogField(keys: ResolvedFieldKeys, ctx: LogContext, value: ProtectedValue) -> Bytes  // verifies first
  parseWire(json: String) -> WireEnvelope                         // receiver step 1: schema-strict
  sealWire(keys: ResolvedWireKeys, header: WireHeader, payload: Bytes) -> WireEnvelope
  openWire(keys: ResolvedWireKeys, envelope: WireEnvelope, ctx: WireOpenContext) -> WireOpened
                                                   // steps 2-6 of Section 9.5; the caller records
                                                   // messageId / sequence in IReplayGuardStore only on success
  // Files (Section 9.4): the caller moves the bytes.
  sealFile(keys: ResolvedFieldKeys, fileId: Uuid, chunkSize: UInt32) -> FileSealer
  openFile(keys: ResolvedFieldKeys, prefix: Bytes, footer: Bytes) -> FileOpener      // verifies file_ds first
  verifyFileStream(keys: ResolvedFieldKeys, prefix: Bytes) -> FileStreamVerifier     // whole-file, one pass
}

interface FileSealer {                             // constant memory (64 bytes per chunk hash)
  prefix() -> Bytes                                // "PQCF" || uint32_be(header_length) || header
  sealChunk(plaintext: Bytes, isFinal: Boolean) -> Bytes   // all but the final chunk exactly chunkSize
  finish() -> SealedFile                           // footer || uint64_be(footer_length), file_ds, counts
}
interface FileOpener {                             // created only after file_ds verifies (before any decapsulation)
  chunkCount() -> UInt64; plaintextLength() -> UInt64
  chunksForRange(offset: UInt64, length: UInt64) -> (first: UInt64, last: UInt64)
  chunkLocation(index: UInt64) -> (objectOffset: UInt64, length: UInt64)   // for ranged reads
  openChunk(index: UInt64, ciphertext: Bytes) -> Bytes                      // checks h_i, then decrypts
}
interface FileStreamVerifier { update(ciphertext: Bytes, isFinal: Boolean); finish(footer: Bytes) }   // releases no plaintext
// The header's binding and algorithm names are cross-checked against the resolved keys. Chunk i uses
// the base IV plus its 16-byte block offset, so chunkSize is a multiple of 16 (at most 64 MiB).
// Normalization for blind indexes (Section 8.4) is a field-policy rule applied by the caller or
// resolver; the core receives the normalized value. Writes require active keys; reads accept
// active and verify_decrypt_only. The encryption and authentication keys must carry the same
// binding (lock-step), and a stored value opens only with keys of its own binding.

interface IKeyResolver {                           // cached; synchronous and asynchronous forms
  resolve(binding: KeyBinding) -> ResolvedFieldKeys  // metadata + secrets store; keys imported into the providers the chain
                                                   // selects; each private key checked against its registered public key;
                                                   // cached for key_cache_ttl_seconds
  invalidate(binding: KeyBinding)                  // on rotation, status change, revocation, or erasure;
                                                   // also drops the binding's cached wire keys
  clear()
}
// Unwrapped subject keys (Mode C) are cached for the same lifetime, at most 10,000 per engine (the
// oldest dropped first); an expired key is removed, not kept. An erasure run by this engine drops
// the subject's keys at once; one run elsewhere reaches a running engine at its next operation when
// the key change check is on (below), otherwise when its cached key expires.
// Wire envelopes cache, for the same lifetime: this deployment's signing and recipient keys (each
// secrets-store load happens once per lifetime), counterparty records, wire channel policies, and
// partners' current key versions and registered keys. Only existing records are cached; the replay
// store never is. Suspending a partner, registering or revoking its keys, or changing a policy takes
// effect within the lifetime, or at once through the engine's invalidateCounterparty(counterpartyId)
// or clearWireCache().
// Key change check (from 0.1.0-beta.13; key_change_check, on by default with database stores):
// before every public operation, before a key is used, the engine reads
// IKeyMetadataRepository.changeMarks(): the audit chain's head, which every key, partner, and policy
// change made through the provisioning service moves in the same transaction under the head's row
// lock (so in commit order), and the erasure counter, which every deletion of subject keys moves in
// its transaction. When the head moved, changesAfter(lastSeenHead) follows the chain to the new head
// and the engine drops what each entry makes stale: the keys of its label (of its organization),
// a counterparty's records and keys, the wire policies; when the chain no longer leads to the head
// (a restore) or holds more than 500 entries, every cached key. When the erasure counter moved, the
// cached subject keys. So a change committed before an operation starts is seen by it, on every
// engine; no thread, interval, or clock is involved. The marks are recorded only after the keys are
// dropped. When the marks cannot be read, cached keys keep serving and the failure is counted
// (operation key_change_check); the operation goes ahead. A key loaded while an invalidation ran
// is used for that call but not cached. Rows changed outside the provisioning service (by hand in
// SQL) are neither audited nor seen. invalidateKeys(keyLabel?, orgId?) drops cached keys at once
// (every key without keyLabel; every version of the label, of one organization when orgId is
// given, including partner and subject keys of the label), for an application that learns of a
// change some other way. The key cache lifetime (key_cache_ttl_seconds, per label
// key_cache_ttl_seconds_by_label) then bounds how long unwrapped keys stay in memory.
// The engine chooses the binding: to write, the label's current active version
// (IKeyMetadataRepository.currentVersion); to read, the binding the stored value carries, which must
// belong to the field policy's key_label. A deployment that may only write (Mode B) has no
// reference to the decapsulation key in its metadata; opening a value with such keys fails with
// decryption_key_missing (the same for a wire envelope opened with keys that hold only the
// recipient's public key). Keys are loaded for what a call does: protecting loads the signing or
// MAC secret and never the decapsulation key; opening loads the decapsulation key and a MAC
// secret, and checks a signature with the public key alone, so the secrets store can refuse
// readers the signing key and they still open.

record EncryptionKey {                           // message_encryption_keys + secrets store
  binding: KeyBinding                              // org_id, key_label, key_version
  status: KeyStatus                                // active | verify_decrypt_only | compromised_revoked | disabled | destroyed
  cipher: String                                   // AES-256-CTR (XCHACHA20 where enabled)
  mode: EncryptionMode
}
union EncryptionMode {
  Symmetric(key: KeyHandle)                        // Mode A (per-purpose key) or Mode C (subject key, unwrapped by the resolver)
  Kem(algorithm: String, publicKey: Bytes, privateKey?: KeyHandle)   // Mode B; the writer holds only the public key
}
record AuthenticationKey {                         // message_digital_signature_keys
  binding: KeyBinding; status: KeyStatus
  algorithm: String                                // HMAC-*, KMAC256, ML-DSA-*, SLH-DSA-*, or an RFC 10073 composite
  secret?: KeyHandle                               // MAC key or signing key (write; MAC verification)
  publicKey?: Bytes                                // signature verification
}
record BlindIndexKey { binding: KeyBinding; status: KeyStatus; algorithm: String; key: KeyHandle }   // message_blind_index_keys
record ResolvedFieldKeys { encryption: EncryptionKey; authentication: AuthenticationKey; blindIndex: List<BlindIndexKey> }
record LogContext { logStream: String; fieldName: String; logEventId: Uuid }
record ResolvedWireKeys {
  signer: AuthenticationKey                        // (sender_org_id, signer_key_label, signer_key_version); the receiver holds
                                                   // the counterparty's public key, or the shared MAC key
  recipient: EncryptionKey                         // (receiver_org_id, recipient_key_label, recipient_key_version)
}
record WireOpenContext {                           // what the receiver knows; passed in, so the core does no I/O
  receiverOrgId: Uuid; channel: WireChannel
  nowDatetimeEpoch: UInt64                         // microseconds since 1970-01-01T00:00Z
  windowSeconds: UInt32                            // replay_window_seconds
  lastSequence?: UInt64                            // ws, wt: last accepted for the session (and stream)
  messageIdSeen: Boolean                           // b2b, webhook: already in the replay store
  endpoint?: String                                // b2b, webhook: the endpoint the request arrived on; must equal the signed endpoint
}
record WireOpened { senderOrgId: Uuid; messageId?: Uuid; sequence?: UInt64; payload: Bytes }
```

---

## 1. Runtime Operations

The runtime service uses the read-only database credential (Blueprint Section 8.2). Every `protect*` operation encrypts, then signs or MACs; every `open*`/`verify*` operation verifies before decrypting.

### 1.1 Common Records

```text
record KeyBinding {
  orgId?: Uuid                 // null = application-scope key
  keyLabel: String
  keyVersion: UInt32
}

record FieldContext {
  serviceName: String
  tableName: String
  columnName: String
  recordPk: RecordPk           // binds the value to its row (Section 9.3)
  rowVersion?: UInt32
  dataSubjectId?: Uuid         // required when the field policy has key_scope = data_subject (Mode C); signed (DB_FIELD_SUBJECT:v2)
}

record RecordPk {              // canonical forms, Section 9.1
  parts: List<String>          // UUID lowercase; integer as decimal string; composite = one part per key column, declared order
}

record ProtectedValue {
  binding: KeyBinding
  storedCiphertext: Bytes      // [kem_ciphertext ||] IV || ciphertext — raw; adapters encode
  signature: Bytes             // *_ds
  blindIndex?: Bytes           // *_bi, searchable fields only
  rowVersion?: UInt32
}
```

### 1.2 `ICryptoAgilityEngine`

```text
interface ICryptoAgilityEngine {
  // Database fields (Section 9.3). Key, algorithms, and key scope come from the field policy
  // and the metadata store; callers never pass algorithms.
  protectField(ctx: FieldContext, plaintext: Bytes, orgId?: Uuid) -> ProtectedValue
  openField(ctx: FieldContext, value: ProtectedValue) -> Bytes

  // Blind indexes for equality search (Sections 8.4, 9.3). Returns one value per key version
  // in state active or verify_decrypt_only, for queries such as  _bi IN (...).
  blindIndexesForQuery(serviceName: String, tableName: String, columnName: String,
                       plaintext: Bytes, orgId?: Uuid) -> List<Bytes>

  // Compound blind indexes (blind_index_mode = 'compound'). Values name every column of the
  // policy's compound_bi_columns_json exactly once, in any order; each is normalized with the
  // field's rule. The standalone operations above refuse compound fields, and vice versa.
  protectFieldCompound(ctx: FieldContext, plaintext: Bytes, otherColumns: Map<String, String>,
                       orgId?: Uuid) -> ProtectedValue
  compoundBlindIndexesForQuery(serviceName: String, tableName: String, columnName: String,
                               values: Map<String, String>, orgId?: Uuid) -> List<Bytes>

  // Files (Section 9.4). Constant memory (at most two chunks when protecting); file_id is a
  // UUIDv7; chunkSize defaults to 1 MiB (multiple of 16, at most 64 MiB). Opening reads the prefix
  // and footer first (bounded sizes), requires the header's key label to equal keyLabel, verifies
  // file_ds before any chunk, and requires the object to be exactly prefix || chunks || footer || length.
  // expectedFileId: the application keeps each document's fileId with its reference to the object; an
  // object with another fileId (another valid file under the same key, or an older version) fails with
  // context_mismatch after file_ds is verified and before any plaintext is written.
  protectFile(input: Stream, output: Stream, keyLabel: String, orgId?: Uuid, chunkSize?: UInt32) -> FileProtectionResult
  openFile(object: RangeReader, output: Stream, keyLabel: String, mode: FileVerificationMode,
           expectedFileId?: Uuid) -> FileOpenResult
  openFileRange(object: RangeReader, plaintextOffset: UInt64, length: UInt64, output: Stream,
                keyLabel: String, expectedFileId?: Uuid) -> FileOpenResult    // reads only the chunks the range covers

  // Log fields (Section 9.7)
  protectLogField(logStream: String, fieldName: String, logEventId: Uuid, plaintext: Bytes,
                  keyLabel: String, orgId?: Uuid) -> ProtectedValue
  openLogField(logStream: String, fieldName: String, logEventId: Uuid, value: ProtectedValue) -> Bytes

  // Wire envelopes (Section 9.5)
  sealWire(request: WireSealRequest) -> WireEnvelope
  openWire(envelope: WireEnvelope, transport: WireTransportContext) -> WireOpenResult

  // Caches and monitoring (from 0.1.0-beta.13)
  invalidateKeys(keyLabel?: String, orgId?: Uuid)   // orgId only with keyLabel; see the IKeyResolver notes
  securityCounts() -> SecurityCounts
}

// Failures since the engine opened: every failure a caller receives, counted by internal reason
// code (Section 6) and by operation; successes are not counted. The counts only grow. Reasons and
// operations with no failure are absent. No identifiers, keys, or data are counted.
record SecurityCounts { sinceDatetimeEpoch: UInt64,   // microseconds
                         failures: UInt64, byReason: Map<String, UInt64>, byOperation: Map<String, UInt64> }

enum FileVerificationMode {
  whole_file      // every chunk verified before any plaintext is written
  progressive     // each chunk written once it verifies; on failure the caller discards the output
}

record FileProtectionResult { fileId: Uuid, binding: KeyBinding, fileSignature: Bytes, chunkCount: UInt64, plaintextLength: UInt64, objectLength: UInt64 }
record FileOpenResult { fileId: Uuid, binding: KeyBinding, plaintextLength: UInt64, bytesWritten: UInt64 }

interface RangeReader {                       // object-storage ranged reads
  size() -> UInt64
  read(offset: UInt64, length: UInt64) -> Bytes
}

record WireSealRequest {
  channel: WireChannel
  receiverOrgId: Uuid
  counterpartyId?: Uuid        // selects the counterparty encryption key (Mode B)
  endpoint?: String            // "METHOD /path?query" for b2b and webhook
  messageId?: Uuid             // idempotency key / webhook id
  sessionId?: String
  streamId?: UInt64
  sequence?: UInt64
  payload: Bytes
}
enum WireChannel { b2b | ws | wt | webhook }

record WireEnvelope { json: String }          // WIRE:v1 JSON, schemas/wire-envelope-v1.schema.json

record WireTransportContext {
  channel: WireChannel
  endpoint?: String            // as received, for b2b and webhook
  receivedAt: Instant
}
record WireOpenResult { senderOrgId: Uuid, messageId?: Uuid, sequence?: UInt64, payload: Bytes }
```

**Required behaviour**
* `openField`, `openLogField`, `openFile*`, and `openWire` verify before any decryption and never return partial plaintext on failure. The one exception is `openFile` in `progressive` mode, which writes each chunk only after that chunk verifies; a later failure leaves verified chunks in the output, which the caller discards.
* Stream read and write failures surface as `CryptoError` (internal reason: I/O failure).
* `openWire` follows the receiver verification order of Section 9.5 and records `messageId` / `sequence` only after successful verification.
* All failures surface as the uniform `CryptoError` (Section 6).

---

## 2. Provisioning Operations

Provisioning uses a **separate database credential** with write access (Blueprint Section 8.2; roles in `schema/mysql/09_roles_and_grants.sql`). Callers enforce their own role checks before invoking these operations; every operation appends to the audit log.

```text
interface ICryptoAgilityProvisioning {
  // Adds key_version = N+1 to ALL key metadata tables for the label (encryption, signature, and
  // blind index when the label protects searchable fields) in one transaction (lock-step), and moves N to
  // verify_decrypt_only. Algorithms must be registry entries enabled by the applicable profile.
  addKeyVersion(request: KeyVersionRequest, actor: ActorContext) -> KeyBinding

  changeKeyStatus(binding: KeyBinding, newStatus: KeyStatus, reason: String, actor: ActorContext)
  // Allowed transitions: active -> verify_decrypt_only -> disabled;
  // any (except destroyed) -> compromised_revoked; disabled -> destroyed (only if allow_key_destruction).

  importCounterpartyKeys(request: CounterpartyKeyImport, actor: ActorContext) -> List<KeyBinding>
  registerCounterparty(request: CounterpartyRequest, actor: ActorContext) -> Uuid

  upsertFieldPolicy(policy: FieldPolicy, actor: ActorContext)
  upsertWireChannelPolicy(policy: WireChannelPolicy, actor: ActorContext)

  // Rotation (Section 11): manual trigger, controlled cutover
  planRotation(request: RotationRequest, actor: ActorContext) -> Uuid           // rotation_job_id
  approveRotation(rotationJobId: Uuid, actor: ActorContext)
  runRotation(rotationJobId: Uuid, actor: ActorContext)                          // replica -> target, then validation
  cutOver(rotationJobId: Uuid, actor: ActorContext)                             // after validation passes
}

enum KeyStatus { active | verify_decrypt_only | compromised_revoked | disabled | destroyed }

record ActorContext { actorId: Uuid, requestRef?: String, correlationId: Uuid }

record KeyVersionRequest {
  orgId?: Uuid
  keyLabel: String
  encryptionAlgorithm?: String           // registry algorithm_name; omitted = the profile default for its purpose
  kemAlgorithm?: String                  // Mode B; omitted with useKem = true selects the profile default KEM
  useKem?: Boolean
  dsAlgorithm?: String
  blindIndexAlgorithm?: String
  outputEncoding: Encoding               // BASE64 | HEX, likewise dsOutputEncoding, biOutputEncoding
  secretStoreProvider: String            // ISecretKeyStore adapter id
}
enum Encoding { BASE64 | HEX }
```

**Required behaviour (provisioning)**
* Each operation is one transaction: lock the audit chain head first (`SELECT ... FOR UPDATE`, which serializes provisioning writers), lock and change the target rows (incrementing `record_version`), write a full snapshot of every changed row to its `*_history` table referencing the operation's audit event, append the audit events, and advance the head.
* The audit `row_hash` covers the canonical form of `details_json` (RFC 8785, JSON Canonicalization Scheme, integers only; Section 4.4), not the database's text: databases reformat stored JSON (MySQL, PostgreSQL `jsonb`), so `verifyChain` parses each stored value, canonicalizes it again, recomputes every hash, checks each link and the head, and detects events outside the chain. The same rule holds for every storage adapter, and logs stay verifiable across databases and versions.
* New key versions use only registry entries that are `supported`, selectable on their own, of the purpose's type, and not verify-only (`legacy_verify_only`); the profile check belongs to `IPolicyEvaluator`. Key material is stored before the transaction (secret stores cannot join it); a `destroyed` version's material is deleted after the status change commits.
* `profile = production` refuses the `dev_database_table` secret store.
* Rotation: `approveRotation` requires an actor other than the one who planned the job (two-person rule); validation results are recorded while the job is running or validating; `cutOver` requires `ready_for_cutover` (at least one check, all passed) and moves the old version to `disabled` in the same transaction.

### 2.1 `IErasureService` (Blueprint Section 9.8)

```text
interface IErasureService {
  // One record per hold (data_subject_legal_holds, from 0.1.0-beta.14); the subject's keys stay
  // held while any hold is open, with the latest open hold's reason. Each placement and release
  // writes an event naming the hold.
  setLegalHold(orgId?: Uuid, dataSubjectId: Uuid, reason: String, actor: ActorContext) -> LegalHold
  // legalHoldId absent: every open hold of the subject, and keys held with no record (placed
  // before 0.1.0-beta.14, including by the engine's former hold method). An id that is not an open hold of
  // the subject: not found. Language packages give "every hold" its own method,
  // releaseAllLegalHolds, and refuse a missing or empty legalHoldId in releaseLegalHold
  // (invalid_request), so that a missing value (a misspelt key, a failed lookup) never widens
  // the call (from 0.1.0-beta.14).
  releaseLegalHold(orgId?: Uuid, dataSubjectId: Uuid, legalHoldId?: Uuid, actor: ActorContext) -> HoldRelease
  // Retention constraints come from the application (the library interprets no regulation).
  // keyLabel absent = every label of the subject. Upsert by (orgId, dataSubjectId, keyLabel, basisRef).
  setRetention(orgId?: Uuid, dataSubjectId: Uuid, keyLabel?: String, basisRef: String, rule: RetentionRule, actor: ActorContext) -> Uuid
  recordTrigger(orgId?: Uuid, dataSubjectId: Uuid, triggerName: String, occurredOn: Date, actor: ActorContext) -> UInt64
  // keyLabel absent = the rule set without a label (not every rule). Language packages give it its
  // own method, releaseSubjectRetention, and refuse a missing or empty keyLabel in
  // releaseRetention (invalid_request), so that a missing value never releases the subject-wide
  // rule, which could make every label erasable (from 0.1.0-beta.14).
  releaseRetention(orgId?: Uuid, dataSubjectId: Uuid, keyLabel?: String, basisRef: String, actor: ActorContext)
  // Records the request, erases every label in scope whose constraints have passed (deletes the
  // wrapped key, writes a tombstone and an event), and defers the rest; any open hold record of
  // the subject defers every label. The subject's blind indexes are cleared via
  // IStorageBindingAdapter. The same orgId, dataSubjectId, keyLabel and requestRef as an earlier
  // pending or completed request returns that request (processed again while pending; a completed
  // one only while the subject has no keys in that scope). A request
  // for every label of a subject with no keys and no tombstones erases nothing: closed as
  // cancelled, completed = false (from 0.1.0-beta.14). Language packages give "every label" its
  // own method, requestErasureAllLabels, and refuse a missing or empty keyLabel in requestErasure
  // (invalid_request), as for releaseLegalHold (from 0.1.0-beta.14). The C library and the Rust
  // API keep an absent legal_hold_id or key_label meaning "all"; every language package over the
  // C library (and a package's generic call()) must keep this guard in its named methods. Where
  // the language drops extra arguments (PHP, JavaScript), the "all" methods refuse them
  // (invalid_request), so that a label or hold id meant to narrow the call is never ignored. A
  // typed language may refuse a null instead with its own type error (PHP: TypeError).
  requestErasure(orgId?: Uuid, dataSubjectId: Uuid, keyLabel?: String, requestRef: String, actor: ActorContext) -> ErasureDecision
  processDueErasures(today: Date, limit: UInt32, actor: ActorContext) -> List<ErasedLabel>   // scheduled job; the application
                                                   // then clears those blind indexes and its own mapping data
  processDueErasuresToday(limit: UInt32, actor: ActorContext) -> List<ErasedLabel>   // the daily job: today()'s date
  today() -> Date                                  // today's date in the configured time zone (`time_zone`)
  // Times are stored in UTC. Erasure dates (retention ends, `today`) are calendar dates in the
  // deployment's time zone: top-level configuration `time_zone` (from 0.2.0; was `erasure.time_zone`), an IANA name such as
  // Asia/Kolkata or America/New_York (its rules include daylight saving); none by default. Refused
  // at startup (invalid_config): an unknown name, a bare abbreviation or rule name (IST, EST), a
  // fixed offset (+05:30, Etc/GMT-5), a name in other letter case than the time zone database's.
  // `today` (requestErasure and processDueErasures) is today's date, from the clock: a later day is
  // refused (invalid_request), as erasure decides on the day it is given, so a later day would erase
  // data before its retention ends (from 0.1.0-beta.15). With time_zone the check is exact;
  // without it, today is the UTC date and one day of tolerance lets an application pass a local date
  // ahead of UTC. Tests that move time forward simulate a later date explicitly (C library:
  // simulate_future_date: true; Rust: the *_simulate_future_date methods; Python:
  // simulate_future_date=True; PHP, Node.js and Java: simulateFutureDate), never by default, and
  // only where configuration `erasure.allow_simulated_dates` is true (default false; refused with
  // invalid_request otherwise, from 0.2.0). Never set it where erasure runs on real data.
  // C library: the `today`
  // operation returns {today, time_zone}; process_due without `today` processes today's date. The
  // zone rules come from the host's time zone database (TZDIR, else the system zoneinfo, in a
  // container the image's; a bundled copy where there is none), read at startup, never the host's
  // own zone setting: keep it current and the same on every host that runs erasure, and restart
  // after an update. Applications take erasure dates from today(), not from their language's own
  // copy of the rules. An
  // implementation in another language uses its own IANA time zone support (Java java.time, Python
  // zoneinfo, PHP DateTimeZone, JavaScript Intl).
  cancelErasureRequest(requestId: Uuid, reason: String, actor: ActorContext)
  reinstate(orgId?: Uuid, dataSubjectId: Uuid, keyLabel: String, actor: ActorContext)   // lifts a tombstone
  // Erasure is one-way: a person who comes back gets a new dataSubjectId. reinstate is for undoing a
  // mistaken erasure, after the application has cleared the person's values from before it: those
  // never open again (key_not_found before reinstatement; signature_invalid after it, as a Mode C
  // value does not carry its subject key identifier and is checked against the new key's).
  // After a restore of the subject keys from a backup taken at `since` (Unix microseconds, not
  // later than now; otherwise invalid_request): verifies the event chain first and replays
  // nothing if it fails; deletes again every key erased since (keys created after the erasure
  // event are kept) and every key that still has a tombstone; sets legal holds again from the
  // open hold records, and releases keys whose holds were all released since; records a
  // `replayed` event under `actor` for each data subject whose keys changed (from
  // 0.1.0-beta.14). Safe to repeat.
  replayErasureEvents(since: Instant, actor: ActorContext) -> ReplayReport
  // since: Unix microseconds, at least 10^14 and not later than now; anything else is refused
  // Verifies the ERASURE_EVENT:v1 chain (Section 4.4); fails if an event was changed outside the
  // library or inserted between two others, if a chained event or the head is missing, if the
  // head names another last event, or if the events without hashes differ from the head's record
  // (from 0.1.0-beta.14). With `previous`, a report kept from an earlier verification, it also
  // fails unless previous.lastRowHash is still the hash of event number previous.events (events
  // removed and the head set back; events after that position can be removed without trace).
  // Fails too if a legal hold record has no hold_placed event for its tenant and data subject, a
  // closed one no hold_released event with its releasing actor and reference, or an open one a
  // hold_released event (the release reference compared exactly, case and accents included).
  // C library: previous_events and previous_last_row_hash, both or neither; either given as null
  // is refused. Language packages: verifyEventChain() takes no report and
  // verifyEventChainWith(previous) needs one, so that a missing report, or one with missing or
  // mistyped values, is refused (invalid_request), never read as "no earlier report". Until an
  // application has a real report, it calls verifyEventChain(): a made-up report checks nothing.
  // With signed checkpoints (Section 4.5; from 0.1.0-beta.15): checks the chain against the copies
  // kept outside the database and, on request, the stored rows; reports checkpointsChecked, each
  // checkpoint counted once. A request for checkpoints that ends with none (an empty list, or only
  // the stored rows and none stored) is refused (invalid_request), so a missing set of copies
  // never passes as checked; checking the chain alone is verifyEventChain.
  // An event whose epoch is below 10^14 (written before 0.2.0, in milliseconds) fails verification
  // even when its hash matches, and is named as written before 0.2.0.
  verifyEventChain(previous?: EventChainReport) -> EventChainReport
}
record EventChainReport {                          // keep lastRowHash and events outside the database
  events: UInt64; unchainedBeforeUpgrade: UInt64   // chained events; older events without hashes
  lastRowHash: Hex64; lastErasureEventId?: Uuid    // 64 zeros and absent while the chain is empty
}
record LegalHold { legalHoldId: Uuid; keys: UInt64 }                // keys now held
record HoldRelease { holdsReleased: UInt64; keysReleased: UInt64 }  // keysReleased 0 while another hold stays open
record ReplayReport { keysDeleted: UInt64; holdChanges: UInt64 }
union RetentionRule { until(date: Date) | afterTrigger(triggerName: String, days: UInt32) }
record ErasureDecision { requestId: Uuid; erased: List<String>; deferred: List<Deferral> }
record ErasedLabel { requestId: Uuid; orgId?: Uuid; dataSubjectId: Uuid; keyLabel: String }
record Deferral { keyLabel: String; until?: Date; bases: List<String>; legalHold: Boolean }   // until absent: trigger or hold outstanding
// A label is erasable on day D when no legal hold applies and every active constraint covering it
// has ended: retain_until < D, or trigger_occurred_on + days < D. A constraint whose trigger has
// not occurred blocks indefinitely.
```

---

## 3. Policy Operations (Blueprint Section 7)

```text
interface IPolicyEvaluator {
  // Compares every active key version with its profile's effective policy and milestones,
  // and records findings as transition actions. Never changes keys.
  evaluate(asOf: Instant) -> List<TransitionAction>
  effectivePolicy(subject: PolicySubject, asOf: Instant) -> EffectivePolicy
}

record PolicySubject { orgId?: Uuid, counterpartyId?: Uuid }
record EffectivePolicy {
  profileIds: List<Uuid>
  enabledAlgorithms: List<String>
  defaults: Map<Purpose, String>                // purpose -> algorithm_name (profile defaults)
  requireValidatedModule: Boolean
  earliestMilestones: List<MilestoneDue>        // strictest-wins combination, Section 7.4
}

**Required behaviour (policy)**
* **Assignments:** for a subject, the assignments sharing the latest `effective_from` on or before the date form the active set (several profiles can apply together; a later set replaces an earlier one); a tenant's own assignments take precedence over the `default` assignments.
* **New key versions:** every algorithm of the key set (cipher, KEM, signature or MAC, blind index, subject KEK) must be enabled by every assigned profile and have the effective status `approved` or `acceptable` under it; `approved_hybrid_only`, `legacy_use`, `deprecated`, and `disallowed` are refused. Provisioning refuses a tenant with no assigned profile.
* **Findings** (`evaluate`), per active key version and algorithm: `algorithm_not_permitted` (`legacy_use`, `deprecated`, `disallowed`), `hybrid_required` (`approved_hybrid_only` used on its own), `other` (no longer enabled by the profile), and `milestone_due` for a scheduled rule that will stop new use (external date, internal date = minus the planning lead time); per profile: upcoming milestones, requirements, and enabled algorithms its publications do not permit; and `out_of_band_change` for current rows that differ from their latest history snapshot. Severity follows the deciding publication (Section 7.5 of the blueprint). A finding that matches an open action (`proposed`, `approved`, `in_progress`) is not recorded again. Actions move `proposed -> approved | dismissed`, `approved -> in_progress | done | dismissed`, `in_progress -> done | dismissed`, with history and audit events.

interface IPolicyAdministration {
  // Validates the pack (schemas/policy-data-pack-v1.schema.json and reference checks), inserts
  // only rows that do not exist (deterministic UUIDv8 identifiers), writes history snapshots for
  // preloaded profiles and settings, and appends a data_pack_imported audit event.
  importDataPack(pack: Bytes, expectedSha256: String, actor: ActorContext) -> Uuid
  setAlgorithmEnabled(profileId: Uuid, algorithmId: String, enabled: Boolean, reason: String, actor: ActorContext)
  // The default must be enabled in the profile and match the purpose's algorithm type.
  setDefault(profileId: Uuid, purpose: Purpose, algorithmName: String, reason: String, actor: ActorContext)
  assignProfile(profileId: Uuid, subject: PolicySubject, effectiveFrom: Instant, actor: ActorContext)
  updateTransitionAction(actionId: Uuid, state: ActionState, reason: String, actor: ActorContext)
}
enum ActionState { proposed | approved | in_progress | done | dismissed }
enum Purpose { cipher | kem | signature | mac | blind_index | kdf | key_wrap | file_hash }

interface ICbomExporter {
  // CycloneDX 1.6+ CBOM of the current state, from the metadata store, the registry, and provider
  // inventory. No key material or secret-store references. Keep each export to have a history.
  // includeTenants and includeNodes default to false: keys are then counted over tenants.
  // Algorithms carry oid (from their standard; none where none is assigned) and
  // classicalSecurityLevel (NIST SP 800-57 Part 1; none for post-quantum hybrids and composites).
  // Keys carry id (label/version/purpose), size in bits for symmetric keys only, creationDate and
  // activationDate (a key version is active from its creation). The TLS each node's connections
  // accept (connections_json) becomes one protocol entry per offer: version, cipher suites, key
  // exchange groups, and quantum-vulnerable = true when no post-quantum group is offered (TLS 1.2).
  // Each service depends on the protocol entries of its nodes. Nothing is refused for TLS 1.2:
  // the dates by which regimes end it are policy-pack milestones.
  exportCycloneDx(includeTenants: Boolean, includeNodes: Boolean) -> String
}
```

---

## 4. Ports (Adapters)

Every storage adapter—SQL or NoSQL, in any language—must pass the adapter scenarios in [`conformance/adapters`](../conformance/adapters/adapter-scenarios-v1.json): port scenarios through these interfaces, and store scenarios for the schema and provisioning service.

### 4.1 Keys and Secrets

```text
interface IKeyMetadataRepository {                 // MySQL: message_encryption_keys, message_digital_signature_keys, message_blind_index_keys
  findEncryptionKey(binding: KeyBinding) -> EncryptionKeyMetadata?
  findSignatureKey(binding: KeyBinding) -> SignatureKeyMetadata?
  findBlindIndexKey(binding: KeyBinding) -> BlindIndexKeyMetadata?
  history(binding: KeyBinding) -> List<KeyMetadataSnapshot>              // from *_history tables, oldest first
  findCounterpartyKeys(counterpartyId: Uuid, keyLabel: String, keyVersion: UInt32) -> CounterpartyKeys?
  findCounterpartyByPartnerOrg(orgId?: Uuid, partnerOrgId: Uuid) -> Counterparty?   // sender_org_id / receiver_org_id in WIRE:v1
  currentVersion(keyLabel: String, orgId?: Uuid) -> UInt32                 // status active
  usableVersions(keyLabel: String, orgId?: Uuid) -> List<UInt32>           // active + verify_decrypt_only
  changeMarks() -> ChangeMarks                     // {chainHead: audit_chain_head.last_row_hash,
                                                   //  erasures: data_subject_erasure_head.erasure_count;
                                                   //  no row yet: 64 zeros and 0}
  changesAfter(afterHash: String, limit: UInt32) -> List<KeyChange>   // audit-chain entries after afterHash,
                                                   // oldest first: {rowHash, orgId?, keyLabel?, targetTable?,
                                                   // targetId?}; empty when afterHash is not in the chain
  // provisioning-only (separate credential):
  insertKeyVersionSet(enc: EncryptionKeyMetadata, sig: SignatureKeyMetadata, bi?: BlindIndexKeyMetadata)   // one transaction
  updateStatus(binding: KeyBinding, status: KeyStatus)
}

interface ISecretKeyStore {                        // adapters: aws_secrets_manager, hashicorp_vault, ..., dev_database_table
  providerId() -> String
  // Returns an opaque handle; key bytes stay inside the provider/core where possible.
  loadKey(ref: String, expectedFingerprint?: String) -> KeyHandle
  storeKey(material: KeyMaterialSpec) -> String    // provisioning only; returns ref
}
interface KeyHandle {                             // opaque; material stays inside the owning provider
  algorithmId() -> String                          // bound to one algorithm: an encryption key cannot MAC or sign
  provider() -> String                             // only the owning provider can use the handle
  fingerprint() -> String?                         // SHA-256 of the public key, for asymmetric keys
  destroy()
}
// SECRET is the algorithmId of KEM shared secrets and HKDF input keying material.
// Post-quantum hybrid and composite private keys are one handle owned by the core, holding one handle per component.

record WrappedSubjectKey {
  subjectKeyId: Uuid                               // UUIDv7; signed into every value (DB_FIELD_SUBJECT:v2)
  orgId?: Uuid; dataSubjectId: Uuid; keyLabel: String
  wrappingKeyVersion: UInt32                       // purpose key version whose KEK wraps it
  wrapAlgorithm: String                            // AES-256-KW (local) or the KMS adapter's method
  wrappedKey: Bytes; legalHold: Boolean; legalHoldReason?: String; erasureDeferred: Boolean
}

interface IDataSubjectKeyRepository {              // MySQL: security_subject_keys.data_subject_keys
  find(orgId?: Uuid, dataSubjectId: Uuid, keyLabel: String) -> WrappedSubjectKey?
  findForSubject(orgId?: Uuid, dataSubjectId: Uuid) -> List<WrappedSubjectKey>
  insert(key: WrappedSubjectKey) -> Boolean        // false if one exists (concurrent first write)
  // Compare-and-set on wrappingKeyVersion, so concurrent re-wrap jobs cannot overwrite each other.
  rewrap(orgId?: Uuid, dataSubjectId: Uuid, keyLabel: String, expectedWrappingVersion: UInt32,
         newWrappingVersion: UInt32, wrappedKey: Bytes) -> Boolean
  findStale(orgId?: Uuid, keyLabel: String, currentVersion: UInt32, limit: UInt32) -> List<WrappedSubjectKey>
  setLegalHold(orgId?: Uuid, dataSubjectId: Uuid, reason?: String) -> UInt64   // reason absent = release
  markErasureDeferred(orgId?: Uuid, dataSubjectId: Uuid) -> UInt64
  delete(orgId?: Uuid, dataSubjectId: Uuid, keyLabel?: String) -> UInt64
}

// Wraps subject keys under the KEK of a purpose key version (Section 9.2, Mode C).
// Adapters: local (KEK via ISecretKeyStore, AES-256-KW in the provider chain; default) and
// KMS-held KEKs (HashiCorp Vault / OpenBao Transit, AWS KMS, ...), where the KEK never leaves the KMS.
interface IKeyWrapper {
  algorithm() -> String                            // recorded as wrapAlgorithm
  wrap(kek: KekBinding, subjectKey: KeyHandle) -> Bytes
  unwrap(kek: KekBinding, wrappedKey: Bytes, keyAlgorithm: String) -> KeyHandle
}
record KekBinding { binding: KeyBinding; kekRef: String }   // message_encryption_keys.subject_kek_ref
record SubjectKeyRef { dataSubjectId: Uuid; subjectKeyId: Uuid }
```

### 4.2 Cryptographic Providers (Provider Chain)

```text
interface ICryptoProvider {                        // one per backend: native runtime, Rust core, validated module
  descriptor() -> ProviderDescriptor
  supports(algorithmId: String) -> Boolean
  isValidated(algorithmId: String) -> Boolean      // inside the provider's validated module
  supportsSignatureContext(algorithmId: String) -> Boolean   // non-empty ML-DSA context (needed by composites)
  randomBytes(length: UInt32) -> Bytes
  generateKey(alg: String) -> (key: KeyHandle, publicKey: Bytes)            // publicKey empty for symmetric keys
  importKey(alg: String, material: Bytes) -> KeyHandle                      // used by ISecretKeyStore.loadKey
  exportKey(key: KeyHandle) -> Bytes               // provisioning and cross-provider composition only; validated modules may refuse
  encrypt(alg: String, key: KeyHandle, iv: Bytes, plaintext: Bytes) -> Bytes
  decrypt(alg: String, key: KeyHandle, iv: Bytes, ciphertext: Bytes) -> Bytes   // only after the signature or MAC verified
  mac(alg: String, key: KeyHandle, message: Bytes) -> Bytes
  macVerify(alg: String, key: KeyHandle, message: Bytes, tag: Bytes) -> Boolean  // constant time
  hash(alg: String) -> IncrementalHash             // update(Bytes), finish() -> Bytes; streamed file chunks
  digest(alg: String, message: Bytes) -> Bytes
  hkdf(alg: String, ikm: List<KeyHandle>, salt: Bytes, info: Bytes, outputAlg: String, length: UInt32) -> KeyHandle
                                                   // ikm parts concatenated in order (post-quantum hybrid Z' = Z_MLKEM || Z_X25519)
  wrapKey(alg: String, kek: KeyHandle, key: KeyHandle) -> Bytes             // AES-256-KW
  unwrapKey(alg: String, kek: KeyHandle, wrapped: Bytes, keyAlg: String) -> KeyHandle
  encapsulate(alg: String, publicKey: Bytes) -> (sharedSecret: KeyHandle, kemCiphertext: Bytes)
  decapsulate(alg: String, privateKey: KeyHandle, kemCiphertext: Bytes) -> KeyHandle
  sign(alg: String, key: KeyHandle, message: Bytes, context: Bytes) -> Bytes          // context empty except inside composites
  verify(alg: String, publicKey: Bytes, message: Bytes, signature: Bytes, context: Bytes) -> Boolean
}
// Public keys are not secret and are passed as bytes. Post-quantum hybrid KEMs and RFC 10073 composite
// signatures are composed in the core from component algorithms, so components may come from
// different providers (Blueprint Sections 6.2, 9.2).

record ProviderDescriptor {
  backend: Backend                 // native | core
  providerName: String             // e.g., "OpenSSL FIPS Provider", "aws-lc-rs", "JDK"
  providerVersion: String
  validatedModule: Boolean
  cmvpCertificate?: String
}
enum Backend { native | core }

interface IProviderChain {
  // Built at startup from configuration (crypto_backend = native | core | auto) and the
  // capability check. Fails startup if an enabled algorithm has no eligible provider. When
  // require_validated_module is set, an algorithm is eligible only on a provider that reports it
  // as validated; for a post-quantum hybrid or composite, this applies to the post-quantum component, while the
  // classical component may run outside the validated module (Sections 6.1, 6.2, 6.4).
  providerFor(algorithmId: String) -> ICryptoProvider   // post-quantum hybrids and composites resolve to (pq, classical)
  inventory() -> List<ProviderDescriptor>        // persisted to crypto_provider_inventory
  observe(report: CapabilityReport) -> List<ProviderObservation>   // per provider: [{algorithm, role, validated}]
                                                 // role: direct | pq_component | classical_component
}
// The engine records its observations when it starts, after the startup capability check over every registry
// algorithm (crypto_provider_inventory), with node_id (<database prefix>_NODE_ID, else HOSTNAME, else COMPUTERNAME,
// else the Linux host name; refused in production when none is set), language_runtime (set by each language package),
// and connections_json (each outbound connection and the TLS versions, cipher suites and key exchange groups it
// offers). One row is kept per distinct observation (content_sha256, the SHA-256 of the observation without its
// time): an unchanged observation only has its time refreshed, at most hourly, so an engine opened per request
// (PHP-FPM, serverless) adds no rows. A process also skips the write for an hour after recording the same
// observation of the same database. An engine that keeps running records it again on its first call after each
// day, so it stays within the evaluator's window; a failure there only writes the inventory_not_recorded line. node_id and language_runtime refuse control and Unicode format characters.
// Rows are self-reported: each runtime account can insert them. The CBOM export and policy evaluation leave out a
// row whose algorithms_json or connections_json does not parse and use the newest row that parses for each node,
// service and provider, so such a row can neither stop them nor hide an older observation.
// Each export or evaluation that left rows out writes one JSON line to standard error:
// {"pqca_warning": "inventory_row_skipped", "part": "cbom" | "evaluation", "count", "message"}.
// The count is also returned: the evaluation report's inventory_rows_skipped, and in the CBOM a metadata property
// pqc-agility:inventory_rows_skipped (present only when rows were left out).
// The engine, the provisioning part and the erasure part each record their inventory when they open (at most once an
// hour per process), with their connections; the node name is <database env_prefix>_NODE_ID, else HOSTNAME or
// COMPUTERNAME. The inventory is evidence, not a protection: if it cannot be written (or service_name or the node
// name is missing), the part still opens and writes one JSON line to standard error, once per part and process:
// {"pqca_warning": "inventory_not_recorded", "part", "reason", "message"}. A provisioning or erasure part opened
// without time_zone writes {"pqca_warning": "time_zone_not_set", "part", "message"}. In the production
// profile, each connection that accepts TLS 1.2 (<prefix>_TLS_MIN_VERSION=1.2) also writes one JSON line to standard
// error at startup: {"pqca_warning": "tls12_allowed", "part", "connection", "env_prefix", "message"}; the
// checkpoint signer's connection (connection "checkpoint_signer") is noted when the part opens, so it appears in
// that part's line and inventory; the signer itself connects only when a checkpoint is written. A standard error that cannot be written is ignored. The policy
// evaluator reads the latest observation per node, service, and provider within a window (default 7 days) and, for
// profiles with require_validated_module, adds validated_module_required findings (severity violation):
//  * per service and provider: algorithms served directly, or as the post-quantum component, outside a validated module
//    (classical components of post-quantum hybrids and composites may run outside, NIST IR 8547 Section 3.2); no org_id;
//  * per key version: an algorithm no observed validated module serves (only when there are observations).
// Deployment findings shared by several tenants with the same profile are recorded once.

interface IAlgorithmRegistry {                     // MySQL: crypto_algorithm_registry
  get(algorithmId: String) -> AlgorithmEntry?
  all() -> List<AlgorithmEntry>
}
```

### 4.3 Storage, Policy, Replay, Audit

```text
interface IStorageBindingAdapter {                 // inline columns or crypto_envelopes sidecar (Section 10); one per service
  write(ctx: FieldContext, value: StoredValue, dataSubjectId?: Uuid)  // same transaction as the business row when co-located
  read(ctx: FieldContext) -> StoredValue?           // missing or incomplete values fail closed
  delete(ctx: FieldContext) -> UInt64
  findByBlindIndex(tableName: String, columnName: String, blindIndexes: List<String>) -> List<RecordPk>   // at most 64
  clearBlindIndexesForSubject(orgId?: Uuid, dataSubjectId: Uuid, keyLabels?: List<String>) -> UInt64      // erased labels only
}
// StoredValue { binding; ciphertext: String; signature: String; blindIndex?: String; rowVersion? }: the stored text form,
// encoded per the key version's output_encoding / ds_output_encoding / bi_output_encoding (raw bytes inside, encoding at the
// edge). The engine converts: toStored(ProtectedValue), fromStored(StoredValue) (invalid text fails closed), and
// blindIndexQueryValues(table, column, value, orgId?) -> List<String> (every usable key version, encoded per version).
// dataSubjectId names the person the row belongs to (any mode), so that person's blind indexes can be cleared on erasure.
// Inline tables with a row version counter return the row's current counter as rowVersion; values are signed under it.

interface IRotationSource {                        // read side of rotation workers, normally a read replica (Section 11)
  scanForRotation(tableName: String, columnName: String, orgId?: Uuid, keyLabel: String, belowVersion: UInt32,
                  after?: RecordPk, limit: UInt32) -> List<RotationRow>   // keyset paging in record-key order; limit <= 10000
}
record RotationRow { recordPk: RecordPk; value: StoredValue; dataSubjectId?: Uuid }
// Engine: rotateBatch(source: IRotationSource, target: IStorageBindingAdapter, batch: RotationBatch) -> RotationProgress
//   batch { tableName; columnName; orgId?; targetVersion (must be the label's active version); after?; limit }
//   each value: verify and decrypt (old version) -> re-protect under targetVersion -> open the new value and compare
//   plaintexts -> write to target; failures are reported per record (e.g., erased subject, altered value) and left unchanged.
//   progress { rotated; failed: List<(RecordPk, reason)>; nextAfter?; done }. Compound blind-index fields are not rotated
//   here (their index needs the other columns' plaintexts). A blind index cleared on erasure stays cleared.
// Engine: validateBatch(source: IRotationSource, target: IStorageBindingAdapter, batch) -> ValidationReport   (Section 11 step 4)
//   per source value: the target value is under targetVersion, verifies, and opens to the same plaintext (SHA-256 digests
//   compared in memory; plaintext is never logged or stored); for standalone blind indexes both sides' stored indexes are
//   among the indexes a lookup for that plaintext uses, and a cleared index stays cleared. Source values that cannot be
//   opened (erased subject, altered value) are reported separately and not compared.
// Engine: countValues(side: IRotationSource, tableName, columnName, orgId?) -> UInt64      // row_count check, all versions
// Engine: countSubjectValues(source: IRotationSource, tableName, columnName, orgId?, after?, limit) -> SubjectValueCount
//   Mode C fields only (else policy_not_supported); all versions, one page. Each value's signature is verified against
//   its data subject's key record, as openSubjectField does, but the subject key is not unwrapped and nothing is
//   decrypted. count { committed (DB_FIELD_SUBJECT:v2); uncommitted (v1); unverifiable: List<(RecordPk, reason)>
//   (altered value, erased subject); nextAfter?; done }. Before setting subject_values.accept_v1 to false, uncommitted
//   must be 0 for every Mode C column. Sans-I/O hosts count with verifySubjectField's committed flag.
// ValidationReport.checks(sourceCount, targetCount) -> List<ValidationCheck>   // row_count, signature_verification,
//   plaintext_hash_comparison, blind_index_result_set (standalone indexes); recorded with recordValidation per check.

interface IFieldPolicyRepository { find(serviceName: String, tableName: String, columnName: String) -> FieldPolicy? }
interface IWireChannelPolicyRepository { find(orgId?: Uuid, counterpartyId?: Uuid, channel: WireChannel) -> WireChannelPolicy? }
// Policy labels: outbound, signer_key_label is the own signing (or shared MAC) key and recipient_key_label the key that
// protects the payload (the partner's KEM key, or a shared symmetric key); inbound, recipient_key_label is the own key
// that the envelope must name, and the partner's signing key is any registered, usable version of the envelope's label.

interface IPolicyRepository {                      // MySQL: policy_* tables and v_current_* views
  currentRules(publicationIds: List<Uuid>, asOf: Instant) -> List<AlgorithmRule>
  currentMilestones(publicationIds: List<Uuid>, asOf: Instant) -> List<Milestone>
  profilesFor(subject: PolicySubject, asOf: Instant) -> List<PolicyProfile>
  appendRule(rule: AlgorithmRule)                  // never updates; supersedes via supersedesRuleId
  appendMilestone(milestone: Milestone)
  insertTransitionAction(action: TransitionAction)
}

interface IReplayGuardStore {                      // MySQL: wire_replay_guard / wire_sequence_state, or a cache
  seen(senderOrgId: Uuid, channel: WireChannel, messageId: Uuid) -> Boolean
  // false if already recorded: a concurrent receiver accepted the message first, and openWire
  // then fails as a replay. Rows remain until purged after expiresAt. openWire passes
  // expiresAt = max(now, message timestamp) + window + 60 s, so an id is kept for as long as its
  // message passes the freshness check, also when the sender's clock runs ahead, with a margin
  // for the clock of the host that purges.
  record(senderOrgId: Uuid, channel: WireChannel, messageId: Uuid, expiresAt: Instant) -> Boolean
  lastSequence(senderOrgId: Uuid, channel: WireChannel, sessionId: String, streamId: UInt64) -> UInt64?
  advanceSequence(senderOrgId: Uuid, channel: WireChannel, sessionId: String, streamId: UInt64, sequence: UInt64) -> Boolean  // false if not greater
                                                   // atomic per (sender, channel, session, stream); MySQL: one conditional
                                                   // UPDATE ... WHERE last_sequence < ?, or INSERT for a new stream (a locking
                                                   // read of a missing row followed by INSERT deadlocks under concurrency)
}

interface IAuditLog {                              // MySQL: key_lifecycle_audit_log + audit_chain_head
  // The library creates the audit_chain_head row at the first event, with an identifier it
  // generates (UUIDv7); a schema has no seeded head rows, and no row means an empty chain.
  // append() locks audit_chain_head (SELECT ... FOR UPDATE), links prev_row_hash to the head,
  // inserts the event, and advances the head, in one transaction. UNIQUE (prev_row_hash)
  // rejects any fork.
  append(event: AuditEvent) -> AuditReceipt        // computes prev_row_hash / row_hash
  verifyChain(fromSeq?: UInt64) -> ChainVerification
}

interface IRotationJobRepository {
  insert(job: RotationJob); updateState(rotationJobId: Uuid, state: RotationState)
  recordValidation(result: ValidationResult)
}

interface IClock { now() -> Instant }              // injectable for tests and replay windows

interface IIdGenerator {                          // UUIDv7 only (Blueprint Section 8.1); never UUIDv8 or UUIDv4
  newId() -> Uuid                                 // lowercase canonical 36-character form; monotonic within a process
                                                  // (RFC 9562 Section 6.2, Method 1: 26-bit counter in rand_a and the
                                                  // top of rand_b, 48 CSPRNG bits; layout per identifiers-v1.json)
  version() -> UInt32                             // 7
}

interface IHistoryRepository {                    // MySQL: *_history tables (08_history.sql)
  // Called by provisioning in the same transaction as the change, after SELECT ... FOR UPDATE
  // on the current row and after incrementing its record_version.
  appendSnapshot(table: String, changeType: ChangeType, snapshot: Map<String, Any>, actor: ActorContext, auditEventId?: Uuid)
  latestSnapshot(table: String, entityId: List<String>) -> Map<String, Any>?
}
enum ChangeType { insert | update | delete }
```

### 4.4 Audit Hash Chain
`row_hash = SHA-256(prev_row_hash || AUDIT_EVENT:v1 input)`, where `prev_row_hash` is the previous row's 32-byte hash (32 zero bytes for the first row; the chain order is defined by these links, not by a sequence number) and the input is the canonical encoding (Blueprint Section 9.1) of: `AUDIT_EVENT:v1`, `audit_event_id`, `event_type`, `org_id`, `key_label`, `key_version` (`uint32`, zero-length if absent), `target_table`, `target_id`, `old_value`, `new_value`, `request_ref`, `details_json` (UTF-8 exactly as stored), `actor_sm_memb_id`, `event_datetime_epoch` (`uint64`, microseconds since 1970-01-01T00:00Z). Hashes are stored as lowercase hex. The chain detects modification of past events. On its own it does not stop someone who can write to the database from rebuilding the whole chain after a change; signed checkpoints (Section 4.5) do.

`details_json` enters the input in its canonical form: RFC 8785 (JSON Canonicalization Scheme) with numbers restricted to integers, so every database that preserves JSON values reproduces it (vector `audit-details-jcs-001`). Details never contain key material or personal data.

Erasure events (`data_subject_erasure_events`, from 0.1.0-beta.14) form a second chain with the same construction: `row_hash = SHA-256(prev_row_hash || ERASURE_EVENT:v1 input)`, where the input is the canonical encoding of `ERASURE_EVENT:v1`, `erasure_event_id`, `org_id`, `data_subject_id`, `key_label` (zero-length if absent, as `org_id`), `legal_hold_id` (`uuid`, zero-length if absent: set for `hold_placed` and `hold_released`), `outcome`, `request_ref`, `actor_sm_memb_id`, `event_datetime_epoch` (`uint64`, microseconds since 1970-01-01T00:00Z) (vector `erasure-chain-002`). The outcomes are `executed`, `deferred_legal_hold`, `hold_released`, `requested`, `deferred_retention`, `retention_set`, `retention_released`, `trigger_recorded`, `cancelled`, `reinstated`, `hold_placed`, and `replayed` (the replay after a restore; its `request_ref` is `replay after restore, since_datetime_epoch <since>`). The erasure part appends under a lock on `data_subject_erasure_chain_head` and records the last event there. When the library creates that head row, it records in the same statement the number of events without hashes (`unchained_event_count`) and the newest one's `event_datetime_epoch` (`unchained_until_datetime_epoch`, 0 if none). `verifyEventChain` follows the links from 32 zero bytes, recomputes every hash, and requires the last one to match the head (its hash and its event identifier) and every chained event to be reached. Events written before the upgrade that added the chain have no hashes: they are counted (`unchainedBeforeUpgrade`) and not checked; verification fails if their number differs from the head's record or one is dated after `unchained_until_datetime_epoch`, and if hashed events exist with no head row. A fresh database has none. The report returns `lastRowHash` and `lastErasureEventId`. As with the audit log, someone who can write to the database can rebuild the chain, or remove the newest events and set the head back; keep the returned hash and count outside the database: at the next verification the saved hash must still be in the chain, as the hash of the event at the saved count. The hash is not keyed, so the same access can also append a well-formed event; only a signed checkpoint shows that. A service of an older library version writing after the chain began adds an event without a hash, and verification fails until the schema owner, having checked the event, records it in the head (`unchained_event_count`, `unchained_until_datetime_epoch`): update every service that writes erasure data together.

**Heads and lock order (from 0.1.0-beta.14).** The head tables (`audit_chain_head`, `data_subject_erasure_chain_head`, and the erasure counter `data_subject_erasure_head`) have a surrogate UUID key and a unique name, and the schema seeds no row: the library creates each row at first use with its own UUIDv7 (Blueprint Section 8.2). A reader treats a missing row as the start: 32 zero bytes and no events, or a count of zero (`changeMarks` reports 64 zeros and 0). Every transaction that writes an erasure event, the replay included (one transaction for its deletions, holds and `replayed` events), locks `data_subject_erasure_chain_head` first, before the request, tombstone, retention, hold or subject-key rows it changes; verification reads one read-only snapshot; and the stores' own replay methods do not verify the chain (the `Erasure` service does, then replays). `verifyAuditChain` also reads a missing `audit_chain_head` as the start: a deleted audit log together with its head then verifies as empty, which only signed checkpoints kept outside the database (`verifyAuditChainWith`, Section 4.5) reveal. The latest hold and the order of events are decided by stored times (`placed_datetime_epoch`, `event_datetime_epoch`), the identifier only breaking ties.

### 4.5 Signed Audit Checkpoints
The same signed record serves two chains: the key lifecycle audit log (Section 4.4, `chain_name` `key_lifecycle_audit_log`, table `audit_checkpoints`) and the erasure event chain (`ERASURE_EVENT:v1`, `chain_name` `data_subject_erasure_events`, table `data_subject_erasure_checkpoints`). A checkpoint records the chain at one point and is signed with a key the database cannot use, so a rebuilt chain cannot be given a matching checkpoint. This section is the whole checkpoint format: the signed input, the JSON form, the checks a reader makes, and what a verification reports.

**Signed input.** The canonical encoding (Blueprint Section 9.1) of nine positional fields: `AUDIT_CHECKPOINT:v1`, `checkpoint_id` (UUIDv7, Section 8.1 identifier rules), `chain_name`, `event_count` (`uint64`: events up to and including the last one), `last_row_hash` (32 bytes; 32 zero bytes for an empty chain), `last_event_id` (`uuid`: the last audit event or erasure event; zero-length for an empty chain), `created_datetime_epoch` (`uint64`, microseconds since 1970-01-01T00:00Z), `signature_algorithm`, `signer_key_id` (vectors `audit-checkpoint-003`, `audit-checkpoint-004`, `erasure-checkpoint-002`). Field names are not signed: until 0.2.0-beta.1 the sixth field was named `last_audit_event_id`, and the signed bytes are the same. For the erasure event chain `event_count` counts the chained events only (events written before the chain began are outside it). The signature is `ML-DSA-65` (FIPS 204, pure, empty context) over that input; the input is far below the 4 KB raw-message limit of AWS KMS.

**Field rules** (a writer produces, and a reader refuses anything else, naming the field and never repeating a refused value): `checkpoint_id` and `last_event_id` lowercase UUIDs; `chain_name` one of the two names above (and, in a verification, the chain being walked, so one chain's checkpoint never stands for the other's); `signature_algorithm` `ML-DSA-65`; `signer_key_id` 1 to 512 visible ASCII characters (0x21 to 0x7E: no spaces or control characters, so it is safe to repeat in messages and logs); `created_datetime_epoch` at least 10^14 (microseconds, Section 8.1 time rules). The schema enforces the chain name and the signer key id rule on both checkpoint tables.

**JSON form** (the external copy, and the C ABI): an object with exactly these keys, and no others:

```json
{
  "format": "AUDIT_CHECKPOINT:v1",
  "checkpoint_id": "0190f1a2-9100-7c01-8d02-000000000001",
  "chain_name": "key_lifecycle_audit_log",
  "event_count": 42,
  "last_row_hash": "<64 lowercase hex characters>",
  "last_event_id": "0190f1a2-9000-7a02-8b03-0123456789ab",
  "created_datetime_epoch": 1766016060000000,
  "signature_algorithm": "ML-DSA-65",
  "signer_key_id": "sha256:<hex>",
  "signature_b64": "<standard base64, at most 8,192 characters>"
}
```

`event_count` and `created_datetime_epoch` are JSON integers (a string is refused); `last_event_id` is `null` for an empty chain. A reader refuses an unknown key, so a misspelt field never passes as absent.

**Trusted keys and their statuses.** The verifier takes public keys from configuration (`audit_checkpoints.trusted_keys`, and `erasure_checkpoints.trusted_keys` when that section is given), never from the database. An entry is either the raw public key in base64 (an active key for both chains) or an object `{ "public_key_b64", "status", "chains" }`. The statuses are the library's five key statuses:

| Status | Writing | Verifying its checkpoints |
| :--- | :--- | :--- |
| `active` | The signer's key must be active | Checked |
| `verify_decrypt_only` | Refused | Checked: a key rotated out keeps this status, so older checkpoints stay verifiable |
| `disabled` | Refused | Skipped and listed in `checkpoints_skipped`; not a failure (can be re-enabled) |
| `compromised_revoked` | Refused | Fails, naming the key |
| `destroyed` | Refused | Fails as unverifiable (no public key is kept) |

`chains` (optional) lists the chains the key may sign; without it, both. Before writing, the library checks the configured signer against the trusted keys, when any are configured: its key must be listed, active, trusted for the chain, and have the same public key; otherwise the write is refused as `invalid_config`, so a checkpoint that verification would refuse is never written.

```text
interface ICheckpointSigner {               // the key never reaches the database or the library's host where avoidable
  algorithm() -> String                     // ML-DSA-65
  keyId() -> String                         // AWS KMS key ARN, Transit "{mount}/{key}:v{N}" (e.g. transit/audit:v1), or key file "sha256:<hex>"
  publicKey() -> Bytes                      // raw FIPS 204 public key, for the verifier and the external copy
  sign(input: Bytes) -> Bytes
}
// Adapters: key file (an ML-DSA-65 private key read from a file or secrets store), AWS KMS
// (key spec ML_DSA_65, Sign with MessageType RAW and ML_DSA_SHAKE_256; kms:Sign and
// kms:GetPublicKey on that key only), and OpenBao Transit 2.7 or later (key type mldsa-65;
// update on {mount}/sign/<key> and read on {mount}/keys/<key> only).

record AuditCheckpoint {
  checkpointId: Uuid                        // surrogate key; several checkpoints may record the same head
  chainName: String; eventCount: UInt64; lastRowHash: Bytes; lastEventId?: Uuid
  createdDatetimeEpoch: UInt64; signatureAlgorithm: String; signerKeyId: String; signature: Bytes
}
record TrustedKey { publicKey?: Bytes; status: KeyStatus; chains?: List<String> }
record CoverageRule { minCheckpoints: UInt64 = 0; minCoveredEvents: UInt64 = 0 }
record CheckpointCoverage { checkpointsChecked: UInt64; coveredEvents: UInt64; checkpointsSkipped: List<Uuid> }

// Provisioning service, policy administration role (INSERT on audit_checkpoints only):
writeCheckpoint(signer: ICheckpointSigner) -> AuditCheckpoint   // reads the head under the chain lock, signs, stores
checkpoints() -> List<AuditCheckpoint>                             // as stored in the database
// Walks the chain from its first event (Section 4.4) and checks each given checkpoint: its
// signature under the trusted public key of its signerKeyId (an unknown key fails), and that the
// chain after eventCount events ends at lastRowHash and lastEventId. A checkpoint beyond the
// end of the chain fails (events were removed).
verifyAuditChain(checkpoints: List<AuditCheckpoint>, trustedKeys: Map<String, TrustedKey>)
    -> { events: UInt64, checkpoints: CheckpointCoverage }

// Erasure service, erasure operator role (INSERT and SELECT on data_subject_erasure_checkpoints):
writeErasureCheckpoint(signer: ICheckpointSigner) -> AuditCheckpoint   // chain_name data_subject_erasure_events
erasureCheckpoints() -> List<AuditCheckpoint>
// The erasure chain walk (Section 4.4) with the same checks at each checkpoint's eventCount;
// previous is a report saved from an earlier verification (optional).
verifyEventChain(previous?: EventChainReport, checkpoints: List<AuditCheckpoint>,
                 trustedKeys: Map<String, TrustedKey>) -> EventChainReport   // with its CheckpointCoverage
// Verifies the chain against the checkpoints and the rule first, then replays (Section 4.4).
replayErasureEvents(since: UInt64, actor: ActorContext, checkpoints: List<AuditCheckpoint>,
                    trustedKeys: Map<String, TrustedKey>, rule: CoverageRule) -> ReplayReport
```

**Verification.** A checkpoint given twice (the external copy and its stored row) is checked once; two different checkpoints under one id fail. A chain in which two events follow the same event (a second branch) fails before the walk. **Coverage:** a lost set of checkpoints must not pass as checked, so a request may require `min_checkpoints` (distinct checkpoints checked) and `min_covered_events` (the newest checked checkpoint records at least this many events; the report's `checkpoint_covered_events` is that count); a shortfall fails as `store_data_invalid`, naming what was checked and what was required. Checkpoints signed by a `disabled` key are skipped: they are listed, never counted as checked, so they do not count toward `min_checkpoints`, and a check in which every checkpoint given was skipped fails as `store_data_invalid` (nothing was checked). A request that names checkpoints (`checkpoints` or `include_stored`) and ends with none fails as `invalid_request` (an empty list without `include_stored` included); a request that names none checks the hash chain alone. **Error reasons:** a checkpoint that does not verify (a bad signature, an unknown key, a `compromised_revoked` or `destroyed` key, a key not trusted for the chain, a checkpoint of the other chain, a chain that does not match, one past the end) fails as `store_data_invalid`, naming the checkpoint and the reason; a copy that is not in the JSON form above fails as `invalid_request`; a signer that may not write (see above) fails as `invalid_config`.

**Report fields** (C ABI and packages): `checkpoints_checked` (distinct), `checkpoint_covered_events`, `checkpoints_skipped` (the ids signed by a disabled key), and, when given copies were checked without the stored rows, `stored_not_in_copies` (stored checkpoint ids missing from the copies: a copy store that lost some, or rows nobody copied; a stored row without a copy is not proof of anything, since the database can be written).

**Configuration and operations.** `audit_checkpoints.signer` and `audit_checkpoints.trusted_keys` in the deployment configuration (`interfaces/schemas/deployment-config-v1.schema.json`); an optional `erasure_checkpoints` section with the same fields gives the erasure chain its own signer and keys (without it, `audit_checkpoints` serves both chains, and the erasure operator's credentials then need permission to sign with that key). A key listed in `erasure_checkpoints.trusted_keys` (by id or public key) must not be trusted for the audit chain in `audit_checkpoints.trusted_keys` (as `active` or `verify_decrypt_only`, without a `chains` limit to the erasure chain): such a configuration is refused as `invalid_config`, so the erasure operator's host cannot sign audit checkpoints. C ABI provisioning operations: `write_checkpoint`, `checkpoints`, `generate_checkpoint_key`, and `verify_audit_chain` with `checkpoints` (the external copies), `include_stored` (also check the rows in `audit_checkpoints`), `min_checkpoints` and `min_covered_events`. `trusted_keys` is keyed by the `signer_key_id` the signer writes (the `keyId()` above: the full AWS KMS key ARN, the Transit `{mount}/{key}:v{N}` with its version, or the key file's `sha256:<hex>`), not by the key name or alias in the signer settings; `generate_checkpoint_key` returns it for a key file. C ABI erasure operations: `write_erasure_checkpoint`, `erasure_checkpoints`, `verify_event_chain` with the same four fields (rows in `data_subject_erasure_checkpoints`), and `replay_erasure_events`, which accepts them too: with trusted keys configured it checks the stored checkpoints by default (`include_stored` defaults to true there) before anything is replayed, and is refused (`invalid_request`) when that leaves none to check; `include_stored` false replays on the hash chain alone. Without trusted keys for the erasure chain, the replay checks the hash chain alone, and a rule with `min_checkpoints` of 1 or more then fails as `store_data_invalid`.

**Retiring and revoking a signing key.** Retire a key by setting it to `verify_decrypt_only` (its checkpoints keep verifying) and adding its successor as `active`; never remove a key whose checkpoints are still stored or copied, since a checkpoint under an unlisted key fails. After a leak, set the key to `compromised_revoked`: every check that includes checkpoints it signed fails, naming the key, and that includes the erasure replay's stored checkpoints by default. Until the schema owner quarantines those rows (threat model Section 4.7), check with copies signed by other keys and `include_stored` false. `disabled` skips a key's checkpoints without failing, for a key under investigation.

**Signer backends** (checked against each product's documentation, 2026-12; an adapter that meets an unsupported backend fails with an error naming the requirement):

| Backend | ML-DSA-65 checkpoint signing | Notes |
| :--- | :--- | :--- |
| Key file (any secrets store) | Supported | The private key is in the process's memory; prefer a KMS in production. |
| AWS KMS | Supported | Key spec `ML_DSA_65`, key usage `SIGN_VERIFY`; `Sign` with `MessageType` `RAW` (up to 4 KB) and `ML_DSA_SHAKE_256`. Tested against a local stand-in for the KMS API, not against AWS itself. |
| OpenBao Transit | Supported from OpenBao 2.7.0 | Key type `mldsa-65`. Earlier versions answer "unknown key type". |
| HashiCorp Vault Transit | **Vault Enterprise only** | Key type `ml-dsa` with a parameter set (HashiCorp's Transit API documentation); not in the community edition. Not tested (no Enterprise licence). |
| Local AWS KMS emulator (`local-kms` 3.11.7) | Not supported | `CreateKey` refuses `ML_DSA_65` (checked); used only for the key-wrapping tests. |

* **Trust comes from outside the database:** the verifier takes the public keys from configuration, never from the database, and should check the external copies of the checkpoints, not only the stored rows (which someone with database write access could delete). Require coverage (`min_checkpoints`, `min_covered_events`) so a copy store that returns nothing fails instead of passing. Take both values from a record kept apart from the copies (the count of checkpoints written, from the job's log or tickets; the `events` of the last saved report), never from the number of copies just read.
* **Cadence:** write a checkpoint after each batch of key changes and on a schedule (for example daily), and copy it (the JSON form) to a place the database administrators cannot change: a write-once object store bucket, a ticket, or a log service.
* Writing a checkpoint does not append an audit event or an erasure event, so checkpoints never change the chain they describe. Writing the first erasure checkpoint before any erasure event creates the erasure chain head, as the first event would.
* **What remains open:** events appended at the end after the latest checkpoint are checked only by the hash chain until the next checkpoint; someone with database write access can still add or remove them unnoticed until then.

### 4.6 Inbound Port: the C ABI

Sections 4.1–4.5 are the ports the library calls out through. The C ABI (`include/pqc_agility.h` in the Rust repository) is the port other languages call in through: the services of Sections 1–3, offered as handles and named operations. Each language package is an **inbound adapter** for it: it turns the language's types, errors, lifetimes and concurrency into calls on this port, and adds no behaviour of its own beyond what this section allows.

**Shape of the port**

* **Handles:** `engine`, `provisioning`, `erasure` and `core`, each with `pqca_<kind>_open(config_json)`, `pqca_<kind>_call(handle, operation, request_json)` and `pqca_<kind>_close(handle)`; plus `pqca_version`, `pqca_abi_major` and `pqca_string_free` (which wipes the string it frees). Handles are numbers the library checks on every use.
* **Calls:** an operation name and a request (a JSON object) in; an answer (a JSON object) or an error out. The operation `operations` lists the handle's operations and the ABI version.
* **Errors:** a JSON object with `reason` (the stable code of Section 6), `message` (for people, not for matching: it may change before 1.0, and the conformance vectors record its current text; never containing request values, keys or plaintext) and `correlation_id` where there is one.
* **Text:** every string crosses as UTF-8 ending in NUL. Requests are read as I-JSON (RFC 7493): no repeated names, no lone surrogates, no NaN or infinities, numbers within the range of a double, at most 127 objects or arrays nested in one another. [`json-text-v1`](../conformance/vectors/json-text-v1.json) records how the core reads 79 texts.
* **Public key fingerprints:** a public key's fingerprint is the SHA-256 of its bytes in lowercase hex (64 characters), the value stored in `public_key_fingerprint`. Public keys given to partners carry it; a key imported with a fingerprint is refused with `fingerprint_mismatch` when they differ.
* **Store failures say where they came from:** when a database fails inside a cryptographic operation, the error `message` names the application table (from a fixed list: `wire_replay_guard`, `wire_sequence_state`) and the SQLSTATE with its standard name, or that `<prefix>_APP_SCHEMA` is not set. It is built only from those fixed names and the code, never from a value, a key, plaintext, SQL text or the database's own message, and only for store reasons (`invalid_input`, `store_*`); a cryptographic failure gives only its reason.
* **Versions read back from a database:** `key_version` and `row_version` are accepted as a JSON number or as a string of ASCII digits only (`"7"`), because database drivers return `bigint` columns as strings. Signs, spaces, decimals, exponents, empty strings and values above 2<sup>32</sup> − 1 are refused with `invalid_request`. Answers always give them as numbers.

**The adapter's own refusals.** The core judges every request it receives. An adapter refuses only what its language would lose or change on the way, and only these, in this order, with exactly these reasons and messages:

| # | Condition | Reason | Message |
| :--- | :--- | :--- | :--- |
| 1 | The handle is closed | `closed` | `the handle is closed` |
| 2 | The operation is not in the library's list for the handle | `unsupported` | `the native library <version> has no pqca_<kind> operation <name>`, where `<name>` is shown only if it matches `[a-z_]{1,40}` and is `(name not shown)` otherwise |
| 3 | A request value has no JSON form the core accepts: NaN, an infinity, a number beyond the range of a double, a key that is not text, text that is not valid Unicode, or a value of a type with no JSON form | `invalid_request` | `a value in the request has no JSON form` |
| 4 | More than 127 objects or arrays nested in one another | `invalid_request` | `the request is nested more than 127 levels` |
| 5 | Text passed as a C string contains a NUL character (a last safety net: a C string ends there) | `invalid_request` | `text contains a NUL character` |

Every other request goes to the core unchanged, so its answer is the same in every language. A language's own convenience types (for example bytes written as Base64) belong to the facade, which builds plain requests; they are documented by the package.

**Who owns what**

| Layer | Owns | Must not |
| :--- | :--- | :--- |
| Core (behind the port) | Every rule of Sections 1–3 and 6; judging every request | Depend on the calling language |
| Loader (in the adapter) | Finding the library, checking its SHA-256, declaring the functions, checking `pqca_abi_major` | Change requests or answers |
| Boundary (in the adapter; one module or base class) | Opening and closing handles, the operation list, writing requests, the refusals above, reading answers, mapping errors to the language's error type | Add rules of its own, or differ from this table |
| Facades (in the adapter) | The language's API: method names, types, options | Write JSON, touch the FFI, or refuse request values the core judges (host-side work such as reading a file stays allowed) |

**Stability.** Within ABI major version 2, the port only grows: new operations and new optional request fields. Anything else is major version 3. An adapter that passes [`binding-requests-v1`](../conformance/bindings/binding-requests-v1.json) and the binding tests of [language packages, Section 8](../docs/language-packages.md#8-test-scope-by-layer) behaves as every other one does; its README names the suites it passes. A new rule reaches every adapter as a new case in a new version of the suite.

---

## 5. Configuration

| Setting | Values | Default | Reference |
| :--- | :--- | :--- | :--- |
| `crypto_backend` | `native`, `core`, `auto` | `auto` | Section 6.4 |
| `provider_order` | ordered provider names | platform default | Section 6.4 |
| `profile` | `production`, `development` | `production` | Section 8.2 (refuses `dev_database_table` in production) |
| `allow_key_destruction` | `true`, `false` | `false` | Section 8.2 |
| `key_cache_ttl_seconds` | integer | 300 | Section 8.2 |
| `key_cache_ttl_seconds_by_label` | map of key label to 0 to 86400 | empty | Section 1 (`IKeyResolver` notes); configuration `cache.key_ttl_seconds_by_label` |
| `key_change_check` | `every_operation` or `off` | `every_operation` with database stores | Section 1 (`IKeyResolver` notes); configuration `cache.key_change_check` |
| `replay_window_seconds` | integer | 300 (per wire policy) | Section 9.5 |

---

## 6. Error Model

```text
record CryptoError {
  publicCode: "CRYPTO_OPERATION_FAILED"     // the only code callers see
  correlationId: Uuid                       // also written to logs
}

enum InternalReason {                       // logged, never returned to callers; stable codes
  signature_invalid | mac_invalid | decryption_failed | key_status_not_usable | binding_mismatch
  | algorithm_mismatch | value_malformed | provider_unavailable | invalid_input | provider_failure
  | envelope_malformed | context_mismatch | stale_timestamp | sequence_not_increasing | replay_detected
  | key_not_found | store_unavailable | store_conflict | store_busy | store_refused | store_data_invalid
  | fingerprint_mismatch | policy_not_found | policy_not_supported | io_failed | subject_erased
  | subject_key_mismatch | subject_value_uncommitted | decryption_key_missing
}

interface IEventSink {                      // structured security events (Blueprint Section 9.6)
  record(event: SecurityEvent)              // must not block for long; a failed write never fails the operation
}
record SecurityEvent {
  eventDatetimeEpoch: UInt64; service: String; operation: String   // microseconds; e.g. "open_field"
  outcome: success | failure; reason?: InternalReason; correlationId?: Uuid
}
// Every failure is recorded, and the same correlationId is returned with the CryptoError. Successes are recorded for
// rewrap_subject_keys, rotate_batch and validate_batch. (The erasure service records its own operations as
// hash-chained erasure events, Section 4.4.) Events never carry plaintext, key material, ciphertext, signatures, blind indexes, or record keys.
```

* Inputs beyond the size limits of Blueprint Section 9.9 fail before any decoding, parsing, or cryptographic work.
* Every failure returns the same `CryptoError` to the caller; the specific `InternalReason`, key binding, channel, and record reference are logged under `correlationId` (Blueprint Section 9.6).
* Logs never contain plaintext, key material, data keys, or full ciphertext and signature values.
* Startup failures (capability check, validated-module requirement, `dev_database_table` in production) stop the process rather than degrading silently.

### 6.1 Store Error Kinds

Every adapter (SQL or NoSQL database, secrets store, KMS) reports a failure with one of these kinds. A kind says what the caller should do, not which product failed; an error the adapter does not recognise is `Unavailable`. Messages name what failed, never a value.

| Kind | Caller's action | Reason | Examples |
| :--- | :--- | :--- | :--- |
| `InvalidInput` | Fix the request or setting; never retry | `invalid_input` | A value the store rejects (too long, wrong type), an unknown table or column, a missing setting |
| `Conflict` | Retry the operation now | `store_conflict` | Unique violation, serialization failure, deadlock, optimistic-lock or conditional-write miss |
| `Busy` | Retry with backoff | `store_busy` | Throttling, rate limits, lock wait timeout, connection pool exhausted |
| `Unavailable` | Retry later; alert | `store_unavailable` | Connection lost or refused, server shutting down, timeouts |
| `Refused` | Fix the grants or credentials; alert; do not retry | `store_refused` | Permission denied, login refused, a role without the needed grant |
| `Data` | Integrity alert | `store_data_invalid` | A stored row or document the library cannot read, missing key material |

**SQL databases.** Map the standard SQLSTATE (ISO/IEC 9075) first, then vendor error numbers where the SQLSTATE does not say (MySQL and MariaDB report `HY000` for many errors and `23000` for both duplicates and missing values):

* Class `22` (data exception), `23` other than unique violations, and `42` other than `42501` → `InvalidInput`.
* `23505`, `40001`, `40P01` and the rest of class `40` → `Conflict`, except `40003` (statement completion unknown) → `Unavailable`: the statement may have committed, so retrying it at once could apply it twice.
* `42501` and class `28` → `Refused`.
* `55P03`, `57014` and class `53` → `Busy`.
* Classes `08`, `57`, `58` → `Unavailable`.
* MySQL and MariaDB numbers: 1062, 1213, 1020 → `Conflict`; 1205, 1040, 1203, 1226, 3024 → `Busy`; 1044, 1045, 1129, 1142, 1143, 1227, 1370, 1698, 3118 → `Refused`; 1048, 1054, 1146, 1264, 1265, 1292, 1366, 1406, 1411, 1452, 3140, 3819, 4025 → `InvalidInput`; 1053, 1317, 1927, 2002, 2003, 2006, 2013 → `Unavailable`.
* Other products follow the same rule, for example SQL Server (2627 and 2601 unique, 1205 deadlock, 229 permission, 8152 truncation), Oracle (ORA-00001, ORA-00060, ORA-01031, ORA-12899, ORA-03113), and SQLite (`SQLITE_CONSTRAINT_UNIQUE` → `Conflict`, `SQLITE_BUSY` and `SQLITE_LOCKED` → `Busy`, `SQLITE_READONLY` and `SQLITE_PERM` → `Refused`, `SQLITE_IOERR` → `Unavailable`).

**HTTP APIs** (secrets stores, KMS, cloud databases): 400, 413, 414, 422 → `InvalidInput`; 401, 403 → `Refused`; 404 → `Refused` (a key, mount or path named in the configuration does not exist; an adapter that reads key material reports a missing secret as not found, or `Data` when the metadata says it exists); 409, 412 → `Conflict`; 429 → `Busy`; anything else → `Unavailable`. Named service errors take precedence, for example AWS `AccessDenied*` → `Refused`, `Throttling*` and `*LimitExceeded*` → `Busy`, `ResourceExistsException` → `Conflict`, `ValidationException` and `InvalidParameter*` → `InvalidInput`.

**NoSQL stores** map by error code or label: MongoDB duplicate key (11000) and the `TransientTransactionError` label → `Conflict`, `Unauthorized` (13) → `Refused`, document validation (121) and `BadValue` (2) → `InvalidInput`, network errors and `NotWritablePrimary` → `Unavailable`; DynamoDB `ConditionalCheckFailedException` and `TransactionConflictException` → `Conflict`, `ProvisionedThroughputExceededException` and `ThrottlingException` → `Busy`, `ValidationException` → `InvalidInput`, `AccessDeniedException` → `Refused`.

Clients that retry throttling themselves and then report a timeout give `Unavailable`; that is acceptable. The adapter conformance scenarios EK-01 and EK-02 check the kinds through the ports.
