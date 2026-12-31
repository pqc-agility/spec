# Interface Contracts

**Companion to:** [Blueprint v8.2](../docs/pqc_cryptographic_agility_architecture_blueprint_v8_2.md) (Part II).

These contracts define the library's public surface independently of any programming language. Every implementation—the shared Rust core, each FFI binding, and each native implementation—exposes the same operations with the same semantics, and must pass the same conformance test vectors (Blueprint Appendix B).

| Document | Contents |
| :--- | :--- |
| [contracts.md](contracts.md) | All interfaces: runtime operations, provisioning, ports (adapters), policy, and the error model |
| [schemas/wire-envelope-v1.schema.json](schemas/wire-envelope-v1.schema.json) | JSON Schema for the `WIRE:v1` envelope (Blueprint Section 9.5) |
| [schemas/deployment-config-v1.schema.json](schemas/deployment-config-v1.schema.json) | Deployment configuration shared by the C ABI and every language package: profile, crypto backend and providers, I/O, database, secrets store, key wrapping, cache, provisioning; no secrets in the file ([examples](examples/deployment/)) (Blueprint Section 6.4) |
| [../schema/mysql/](../schema/mysql/) | Reference MySQL adapter schema backing the repository ports |

## Notation
Contracts use a small, language-neutral notation:

```text
interface IName {
  operation(param: Type, optional?: Type) -> ResultType   // throws CryptoError
}
record TypeName { field: Type, optional?: Type }
enum EnumName { value_one | value_two }
```

| Notation type | Meaning | Typical mappings |
| :--- | :--- | :--- |
| `Bytes` | Raw byte string | `byte[]` (Java), `byte[]` / `ReadOnlyMemory<byte>` (.NET), `Buffer` / `Uint8Array` (Node.js), `bytes` (Python), `[]byte` (Go), `Vec<u8>` / `&[u8]` (Rust), `string` (PHP), `String` (Ruby, binary) |
| `Uuid` | Lowercase 36-character UUID string (Blueprint Section 9.1) | String types |
| `UInt32`, `UInt64` | Unsigned integers | `long` where unsigned types are absent; values above 2^53 must not pass through IEEE-754 doubles |
| `Instant` | UTC timestamp to the microsecond (stored epochs are microseconds; a UUIDv7 holds milliseconds, as RFC 9562 defines) | Platform date-time types |
| `Stream` | Readable/writable byte stream processed in constant memory | `InputStream`/`OutputStream`, `Stream`, Node streams, file-like objects, `io.Reader`/`io.Writer`, `Read`/`Write` |
| `List<T>`, `Map<K,V>`, `T?` | Collections and optional values | Platform equivalents |

## Conventions
* **Naming:** each language applies its own conventions (`protectField` in Java and TypeScript, `ProtectField` in .NET and Go, `protect_field` in Python, Rust, and Ruby). Names in this directory are canonical.
* **Asynchrony:** operations that touch a secrets store, database, or network may be asynchronous where the platform favours it (`CompletableFuture`, `Task`, `Promise`, `async`). Pure cryptographic operations on in-memory values are synchronous.
* **Raw bytes inside, encoding at the edge:** every operation takes and returns raw bytes; `HEX`/`BASE64` encoding is applied only by storage adapters and envelope serializers (Blueprint Section 9.1).
* **Secrets:** key material never crosses the public API. Implementations keep it inside the provider or core, zeroize it after use where the platform allows, and never pass keys as immutable strings in garbage-collected runtimes.
* **Errors:** one uniform error is surfaced to callers; detail goes to logs under a correlation ID (Blueprint Section 9.6 and [contracts.md §6](contracts.md#6-error-model)).
