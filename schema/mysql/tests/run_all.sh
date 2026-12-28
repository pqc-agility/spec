#!/usr/bin/env bash
# =============================================================================
# PQC Agility — full MySQL test suite (used by CI and for local runs)
# Builds the schema, runs the smoke tests and grant checks, then imports the policy packs
# (fresh and upgrade paths, each twice) under the pqca_policy_admin role and runs the pack checks.
#
# Usage (from the repository root, against a DISPOSABLE MySQL 8.4 instance):
#   MYSQL_EXEC="" MYSQL_ARGS="-h127.0.0.1 -P3306" ROOT_PW=... bash schema/mysql/tests/run_all.sh
#   MYSQL_EXEC="kubectl -n pqca-schema-test exec -i mysql --" ROOT_PW=... bash schema/mysql/tests/run_all.sh
#   MYSQL_EXEC="docker exec -i pqca-mysql" ROOT_PW=... bash schema/mysql/tests/run_all.sh
# The script DROPS and recreates the schema databases.
# =============================================================================
set -u -o pipefail
EXEC=${MYSQL_EXEC-}; ARGS=${MYSQL_ARGS-}
# DIALECT=mariadb runs the same suite against MariaDB 12.3 (schema/mariadb, generated from schema/mysql).
DIALECT=${DIALECT:-mysql}
if [ "$DIALECT" = mariadb ]; then CLIENT=mariadb; SCHEMA=schema/mariadb; ROLE_TO=FOR; else CLIENT=mysql; SCHEMA=schema/mysql; ROLE_TO=TO; fi; PW=${ROOT_PW:?set ROOT_PW}
CURRENT_PACK=${CURRENT_PACK:-2026.12.6}
UPGRADE_PATH=${UPGRADE_PATH:-"2026.12.0 2026.12.1 2026.12.2 2026.12.3 2026.12.4 2026.12.5 2026.12.6"}
root() { $EXEC $CLIENT $ARGS -uroot -p"$PW" "$@" 2>&1 | grep -v "Using a password"; }
pol()  { $EXEC $CLIENT $ARGS -upol -ppol-test "$@" 2>&1 | grep -v "Using a password"; }
status=0
fail() { echo "FAILED: $1"; status=1; }

build() {
  root -e "DROP DATABASE IF EXISTS security_keys; DROP DATABASE IF EXISTS security_subject_keys; DROP DATABASE IF EXISTS security_keys_dev; DROP DATABASE IF EXISTS app_service_example; DROP ROLE IF EXISTS pqca_runtime, pqca_provisioning, pqca_policy_admin, pqca_auditor, pqca_erasure_operator;"
  for f in $SCHEMA/0*.sql; do
    out=$(root --show-warnings < "$f"); [ -n "$out" ] && fail "$f: $out"
  done
  root -e "DROP USER IF EXISTS 'pol'@'%'; CREATE USER 'pol'@'%' IDENTIFIED BY 'pol-test'; GRANT 'pqca_policy_admin' TO 'pol'@'%'; SET DEFAULT ROLE 'pqca_policy_admin' $ROLE_TO 'pol'@'%';" > /dev/null
}
run_checks() { # name, file
  out=$(root -N < "$2"); echo "$out" | sed "s/^/  [$1] /"
  echo "$out" | grep -q "^passed" || fail "$1 produced no passing results"
  echo "$out" | grep -qv "^passed" && fail "$1 has failing checks"
}
import() { out=$(pol --show-warnings < "policy-packs/core/$1/pack.mysql.sql"); [ -n "$out" ] && fail "import $1: $out"; echo "  imported $1"; }

echo "== Schema, smoke tests, grant checks"
build
run_checks smoke schema/mysql/tests/smoke_tests.sql
DIALECT="$DIALECT" MYSQL_EXEC="$EXEC" MYSQL_ARGS="$ARGS" ROOT_PW="$PW" bash schema/mysql/tests/grant_checks.sh | tail -1 | sed 's/^/  /' || fail "grant checks"

echo "== Fresh import of $CURRENT_PACK (twice)"
build; import "$CURRENT_PACK"; import "$CURRENT_PACK"
run_checks pack-fresh policy-packs/tests/pack_checks.sql

echo "== Upgrade path: $UPGRADE_PATH (last imported twice)"
build; for v in $UPGRADE_PATH; do import "$v"; done; import "${UPGRADE_PATH##* }"
run_checks pack-upgrade policy-packs/tests/pack_checks.sql

[ $status -eq 0 ] && echo "ALL PASSED" || echo "SOME CHECKS FAILED"
exit $status
