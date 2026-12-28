#!/usr/bin/env bash
# =============================================================================
# PQC Agility — full PostgreSQL test suite (used by CI and for local runs)
# Builds the schema (schema/postgresql, generated from schema/mysql), runs the smoke tests and
# grant checks, then imports the policy packs (fresh and upgrade paths, the last import repeated)
# under the pqca_policy_admin role and runs the pack checks.
#
# Usage (from the repository root, against a DISPOSABLE PostgreSQL 19 instance):
#   PG_EXEC="docker exec -i pqca-postgres" PG_ARGS="-h127.0.0.1" ROOT_PW=... bash schema/postgresql/tests/run_all.sh
# The script DROPS and recreates the database (default pqca).
# =============================================================================
set -u -o pipefail
EXEC=${PG_EXEC-}; ARGS=${PG_ARGS-}; PW=${ROOT_PW:?set ROOT_PW}; DB=${PG_DATABASE:-pqca}
CURRENT_PACK=${CURRENT_PACK:-2026.12.6}
UPGRADE_PATH=${UPGRADE_PATH:-"2026.12.0 2026.12.1 2026.12.2 2026.12.3 2026.12.4 2026.12.5 2026.12.6"}
admin() { $EXEC env PGPASSWORD="$PW" psql $ARGS -U postgres -d postgres -q -v ON_ERROR_STOP=1 "$@" 2>&1; }
root()  { $EXEC env PGPASSWORD="$PW" psql $ARGS -U postgres -d "$DB" -q -v ON_ERROR_STOP=1 "$@" 2>&1; }
pol()   { $EXEC env PGPASSWORD=pol-test psql $ARGS -U pol -d "$DB" -q -v ON_ERROR_STOP=1 "$@" 2>&1; }
status=0
fail() { echo "FAILED: $1"; status=1; }

build() {
  admin -c "DROP DATABASE IF EXISTS $DB WITH (FORCE)" -c "CREATE DATABASE $DB" > /dev/null || fail "create database"
  for f in schema/postgresql/0*.sql; do
    out=$(root < "$f" | grep -vE "^NOTICE"); [ -n "$out" ] && fail "$f: $out"
  done
  root -c "DROP USER IF EXISTS pol; CREATE USER pol PASSWORD 'pol-test' IN ROLE pqca_policy_admin;" > /dev/null
}
run_checks() { # name, file
  out=$(root -tA < "$2" | grep -vE "^NOTICE|^$"); echo "$out" | sed "s/^/  [$1] /"
  echo "$out" | grep -q "^passed|" || fail "$1 produced no passing results"
  echo "$out" | grep -qv "^passed|" && fail "$1 has failing checks"
}
import() { out=$(pol < "policy-packs/core/$1/pack.postgresql.sql" | grep -vE "^NOTICE"); [ -n "$out" ] && fail "import $1: $out"; echo "  imported $1"; }

echo "== Schema, smoke tests, grant checks"
build
run_checks smoke schema/postgresql/tests/smoke_tests.sql
PG_EXEC="$EXEC" PG_ARGS="$ARGS" ROOT_PW="$PW" PG_DATABASE="$DB" bash schema/postgresql/tests/grant_checks.sh | tail -1 | sed 's/^/  /' || fail "grant checks"

echo "== Fresh import of $CURRENT_PACK (twice)"
build; import "$CURRENT_PACK"; import "$CURRENT_PACK"
run_checks pack-fresh policy-packs/tests/pack_checks.postgresql.sql

echo "== Upgrade path: $UPGRADE_PATH (last imported twice)"
build; for v in $UPGRADE_PATH; do import "$v"; done; import "${UPGRADE_PATH##* }"
run_checks pack-upgrade policy-packs/tests/pack_checks.postgresql.sql

[ $status -eq 0 ] && echo "ALL PASSED" || echo "SOME CHECKS FAILED"
exit $status
