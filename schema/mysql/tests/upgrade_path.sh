#!/usr/bin/env bash
# =============================================================================
# PQC Agility — MySQL and MariaDB upgrade path: databases created by an earlier release, upgraded
# with schema/<dialect>/upgrades/*.sql (each run twice), must match databases created from the
# current schema: tables, columns, constraints, indexes, views, routines, triggers, row counts of
# the seeded tables, the pqca_* roles, and every grant. The smoke tests and grant checks then run
# on the upgraded databases too.
# A shallow checkout (CI) fetches each baseline commit it lacks from origin.
#
# Usage (from the repository root, against a DISPOSABLE server; needs the git history of the
# baseline commits below):
#   MYSQL_EXEC="docker exec -i pqca-mysql" ROOT_PW=... bash schema/mysql/tests/upgrade_path.sh
#   DIALECT=mariadb MYSQL_EXEC="docker exec -i pqca-mariadb" MYSQL_ARGS="-h127.0.0.1" ROOT_PW=... bash schema/mysql/tests/upgrade_path.sh
# The script DROPS and recreates the schema databases and the pqca_* roles.
# =============================================================================
set -u -o pipefail
EXEC=${MYSQL_EXEC-}; ARGS=${MYSQL_ARGS-}
DIALECT=${DIALECT:-mysql}
if [ "$DIALECT" = mariadb ]; then CLIENT=mariadb; SCHEMA=schema/mariadb; else CLIENT=mysql; SCHEMA=schema/mysql; fi
PW=${ROOT_PW:?set ROOT_PW}
# The spec commits of the released versions (the commit each Rust release pins as `spec`):
# 0.1.0-beta.4, 0.1.0-beta.5, 0.1.0-beta.11, 0.1.0-beta.13, 0.1.0-beta.14 (beta.6 to beta.9 have beta.5's schema;
# beta.10 was not released; beta.12 has beta.11's). Add each new release whose schema changes here.
BASELINES=${BASELINES:-"a50ca31082e91dba23002252a7b2628953ff0935 759fd4ee61daf26be933ef9393e5f39e3dbe9d34 2309b47c783328009fc5ec04563e792ce86c7d2c 0f70a2daac1b0db9260ca494a3045b6e0b8a6179 cd8c1fcf675527727326e8cdd4181f32e876f8b4"}
root() { $EXEC $CLIENT $ARGS -uroot -p"$PW" "$@" 2>&1 | grep -v "Using a password"; }
status=0
fail() { echo "FAILED: $1"; status=1; }
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
DBS="'security_keys','security_subject_keys','security_keys_dev','app_service_example'"
ROLES="pqca_runtime, pqca_provisioning, pqca_policy_admin, pqca_auditor, pqca_erasure_operator"

reset() {
  root -e "DROP DATABASE IF EXISTS security_keys; DROP DATABASE IF EXISTS security_subject_keys; DROP DATABASE IF EXISTS security_keys_dev; DROP DATABASE IF EXISTS app_service_example; DROP ROLE IF EXISTS $ROLES;" \
    | grep . && fail "reset"
}
load() { # files...
  for f in "$@"; do
    out=$(root --show-warnings < "$f"); [ -n "$out" ] && fail "$f: $out"
  done
}
upgrade() { # files...: as load, but notes such as "table already exists" (IF NOT EXISTS on a
  # repeat) are expected; warnings and errors still fail
  for f in "$@"; do
    [ -f "$f" ] || { fail "$f: no such file"; continue; }
    out=$(root --show-warnings < "$f" | grep -v "^Note "); [ -n "$out" ] && fail "$f: $out"
  done
}

snapshot() { # file: the catalog as sorted lines
  if [ "$DIALECT" = mariadb ]; then
    members="SELECT 'member', Role, User, Host, Admin_option FROM mysql.roles_mapping WHERE Role LIKE 'pqca\\_%' OR User LIKE 'pqca\\_%';"
    roles="SELECT 'role', User, Host, is_role FROM mysql.user WHERE User LIKE 'pqca\\_%';"
    expression="''"
  else
    members="SELECT 'member', FROM_USER, FROM_HOST, TO_USER, TO_HOST, WITH_ADMIN_OPTION FROM mysql.role_edges WHERE FROM_USER LIKE 'pqca\\_%' OR TO_USER LIKE 'pqca\\_%';"
    roles="SELECT 'role', User, Host, account_locked FROM mysql.user WHERE User LIKE 'pqca\\_%';"
    expression="COALESCE(EXPRESSION, '')"
  fi
  root -N -B <<SQL | sort > "$1"
SELECT 'table', TABLE_SCHEMA, TABLE_NAME, TABLE_TYPE, COALESCE(ENGINE, ''), COALESCE(TABLE_COLLATION, '')
  FROM information_schema.TABLES WHERE TABLE_SCHEMA IN ($DBS);
SELECT 'column', TABLE_SCHEMA, TABLE_NAME, COLUMN_NAME, COLUMN_TYPE, IS_NULLABLE, COALESCE(COLUMN_DEFAULT, '<none>'),
       COALESCE(COLLATION_NAME, ''), EXTRA, COALESCE(GENERATION_EXPRESSION, '')
  FROM information_schema.COLUMNS WHERE TABLE_SCHEMA IN ($DBS);
SELECT 'constraint', TABLE_SCHEMA, TABLE_NAME, CONSTRAINT_NAME, CONSTRAINT_TYPE
  FROM information_schema.TABLE_CONSTRAINTS WHERE TABLE_SCHEMA IN ($DBS);
SELECT 'check', CONSTRAINT_SCHEMA, CONSTRAINT_NAME, MD5(CHECK_CLAUSE)
  FROM information_schema.CHECK_CONSTRAINTS WHERE CONSTRAINT_SCHEMA IN ($DBS);
SELECT 'key-column', TABLE_SCHEMA, TABLE_NAME, CONSTRAINT_NAME, COLUMN_NAME, ORDINAL_POSITION,
       COALESCE(REFERENCED_TABLE_SCHEMA, ''), COALESCE(REFERENCED_TABLE_NAME, ''), COALESCE(REFERENCED_COLUMN_NAME, '')
  FROM information_schema.KEY_COLUMN_USAGE WHERE TABLE_SCHEMA IN ($DBS);
SELECT 'foreign-key', CONSTRAINT_SCHEMA, CONSTRAINT_NAME, UPDATE_RULE, DELETE_RULE
  FROM information_schema.REFERENTIAL_CONSTRAINTS WHERE CONSTRAINT_SCHEMA IN ($DBS);
SELECT 'index', TABLE_SCHEMA, TABLE_NAME, INDEX_NAME, SEQ_IN_INDEX, COALESCE(COLUMN_NAME, ''), NON_UNIQUE,
       COALESCE(SUB_PART, ''), INDEX_TYPE, $expression
  FROM information_schema.STATISTICS WHERE TABLE_SCHEMA IN ($DBS);
SELECT 'view', TABLE_SCHEMA, TABLE_NAME, MD5(VIEW_DEFINITION), SECURITY_TYPE
  FROM information_schema.VIEWS WHERE TABLE_SCHEMA IN ($DBS);
SELECT 'routine', ROUTINE_SCHEMA, ROUTINE_NAME, ROUTINE_TYPE, MD5(ROUTINE_DEFINITION), SECURITY_TYPE, SQL_DATA_ACCESS
  FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA IN ($DBS);
SELECT 'trigger', TRIGGER_SCHEMA, TRIGGER_NAME, EVENT_OBJECT_TABLE, EVENT_MANIPULATION, ACTION_TIMING, MD5(ACTION_STATEMENT)
  FROM information_schema.TRIGGERS WHERE TRIGGER_SCHEMA IN ($DBS);
SELECT 'grant-db', d.* FROM mysql.db d WHERE User LIKE 'pqca\\_%';
SELECT 'grant-table', Db, Table_name, User, Host, Table_priv, Column_priv FROM mysql.tables_priv WHERE User LIKE 'pqca\\_%';
SELECT 'grant-column', Db, Table_name, Column_name, User, Host, Column_priv FROM mysql.columns_priv WHERE User LIKE 'pqca\\_%';
SELECT 'grant-routine', Db, Routine_name, Routine_type, User, Host, Proc_priv FROM mysql.procs_priv WHERE User LIKE 'pqca\\_%';
$roles
$members
SQL
  # Row counts: seeded rows (algorithm registry) must arrive by upgrade too. The head tables are
  # left out: the library creates their row at first use, so an older database has one and a new
  # one has none.
  root -N -B -e "SELECT CONCAT('SELECT ''rows'', ''', TABLE_SCHEMA, ''', ''', TABLE_NAME, ''', COUNT(*) FROM \`', TABLE_SCHEMA, '\`.\`', TABLE_NAME, '\`;')
                   FROM information_schema.TABLES WHERE TABLE_SCHEMA IN ($DBS) AND TABLE_TYPE = 'BASE TABLE'
                   AND TABLE_NAME NOT IN ('audit_chain_head', 'data_subject_erasure_head', 'data_subject_erasure_chain_head')" \
    | root -N -B >> "$1"
  sort -o "$1" "$1"
  grep -q '^column' "$1" || fail "snapshot $1 is empty"
}
checks() { # base: smoke tests and grant checks on the upgraded databases
  out=$(root -N < schema/mysql/tests/smoke_tests.sql) # one file for both dialects, as in run_all.sh
  echo "$out" | grep -q "^passed" && ! echo "$out" | grep -qv "^passed" \
    && echo "  smoke tests: $(echo "$out" | cut -f2) passed" || { fail "smoke tests after upgrading from $1"; echo "$out" | head; }
  DIALECT="$DIALECT" MYSQL_EXEC="$EXEC" MYSQL_ARGS="$ARGS" ROOT_PW="$PW" bash schema/mysql/tests/grant_checks.sh | tail -1 | sed "s/^/  /"
  [ "${PIPESTATUS[0]}" = 0 ] || fail "grant checks after upgrading from $1"
}

echo "== Fresh databases from the current schema ($DIALECT)"
reset; load "$SCHEMA"/0*.sql; snapshot "$work/fresh.txt"
echo "  $(grep -c '' "$work/fresh.txt") catalog lines"

for base in $BASELINES; do
  echo "== Created by ${base:0:7}, then upgrades/*.sql twice"
  git cat-file -e "$base^{commit}" 2>/dev/null || git fetch --quiet --no-tags --depth=1 origin "$base" \
    || { fail "cannot fetch $base"; continue; }
  mkdir -p "$work/$base"
  for f in $(git ls-tree --name-only "$base" "$SCHEMA/" | grep -E '/0[0-9]_[^/]*\.sql$'); do
    git show "$base:$f" > "$work/$base/$(basename "$f")" || fail "git show $base:$f"
  done
  [ -n "$(ls "$work/$base")" ] || { fail "no schema files at $base"; continue; }
  reset; load "$work/$base"/0*.sql
  for round in 1 2; do upgrade "$SCHEMA"/upgrades/*.sql; done
  snapshot "$work/upgraded.txt"
  if diff -u "$work/fresh.txt" "$work/upgraded.txt" > "$work/diff.txt"; then
    echo "  matches the fresh databases"
  else
    fail "upgraded from $base differs from fresh databases (- fresh, + upgraded):"
    grep -E '^[-+][^-+]' "$work/diff.txt" | head -40
  fi
  checks "$base"
done

[ $status = 0 ] && echo "ALL PASSED" || echo "FAILURES"
exit $status
