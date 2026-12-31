# Upgrade scripts

0.2.0 starts afresh: times are stored in microseconds, and a 0.2.0 library needs a database created
from the 0.2.0 schema. There is no upgrade from a 0.1.0 database (see the fresh-start notes in the
Rust library's changelog).

From 0.2.0-beta.1 on, each release whose schema changes adds its idempotent upgrade script here,
named `YYYY-MM-<change>.sql`, and its spec commit to `BASELINES` in `tests/upgrade_path.sh`.
