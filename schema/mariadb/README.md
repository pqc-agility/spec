# Reference Schema for MariaDB 12.3 LTS

**Generated — do not edit.** The files `01`–`09` here are produced from [`schema/mysql`](../mysql/README.md) by [`schema/mysql/tools/gen_mariadb.py`](../mysql/tools/gen_mariadb.py); CI regenerates them and fails on any difference. Change the MySQL files and regenerate:

```sh
python schema/mysql/tools/gen_mariadb.py schema/mysql schema/mariadb
```

Everything in the MySQL README—tables, roles, history, audit chain, erasure, application templates—applies unchanged. Tested on MariaDB 12.3.3 (LTS, supported until June 2029).

## Differences from MySQL 8.4

| Area | MySQL 8.4 | MariaDB 12.3 | Handled by |
| :--- | :--- | :--- | :--- |
| Format checks in `CHECK` constraints | `REGEXP_LIKE(col, pattern, 'c')` | `REGEXP_LIKE()` does not exist; `col REGEXP pattern` | The generator. Every checked column is `ascii_bin`, so `REGEXP` stays case-sensitive. |
| Default role of a user | `SET DEFAULT ROLE role TO user` | `SET DEFAULT ROLE role FOR user` | The generator (comments), the test scripts (`DIALECT=mariadb`), and the CI test-user setup |
| Server and connection collation | `utf8mb4_0900_ai_ci` | `utf8mb4_uca1400_ai_ci` | Every table declares its collation explicitly, so stored data is identical. Objects created without one (test databases, functions, application schemas) take the server default; comparing them with schema columns fails with "Illegal mix of collations". Declare `utf8mb4_0900_ai_ci` explicitly, or `SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci` in scripts, as the pack checks do. |
| Upsert with a row alias | `INSERT … AS n ON DUPLICATE KEY UPDATE c = n.c` | Not supported | The Rust adapter binds the new values as parameters in the update clause, which both accept |

The policy-pack imports (`pack.mysql.sql`) run unchanged.

## Tests

The full suite—schema, 66 smoke tests, 20 grant checks, and policy-pack imports on the fresh and upgrade paths—runs against MariaDB in CI:

```sh
DIALECT=mariadb MYSQL_EXEC="docker exec -i pqca-mariadb" MYSQL_ARGS="-h127.0.0.1" ROOT_PW=... bash schema/mysql/tests/run_all.sh
```

The upgrade path (databases of earlier releases, upgraded with `upgrades/*.sql`, must match fresh ones) runs the same way with `schema/mysql/tests/upgrade_path.sh`.

The Rust MySQL store crate (`pqc-agility-store-mysql` in `pqc-agility/pqc-agility-rust`) runs all of its tests against MariaDB 12.3 in CI as well, including the [adapter conformance scenarios](../../conformance/adapters/adapter-scenarios-v1.json).
