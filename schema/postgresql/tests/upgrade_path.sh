#!/usr/bin/env bash
# =============================================================================
# PQC Agility — PostgreSQL upgrade path: a database created by an earlier release, upgraded with
# schema/postgresql/upgrades/*.sql (each run twice), must match a database created from the
# current schema: tables, columns, constraints, indexes, views, functions, triggers, row counts
# of the seeded tables, the pqca_* roles, and every grant. The smoke tests and grant checks then
# run on the upgraded database too.
# A shallow checkout (CI) fetches each baseline commit it lacks from origin.
#
# Usage (from the repository root, against a DISPOSABLE PostgreSQL 19 instance; needs the git
# history of the baseline commits below):
#   PG_EXEC="docker exec -i pqca-postgres" PG_ARGS="-h127.0.0.1" ROOT_PW=... bash schema/postgresql/tests/upgrade_path.sh
# The script DROPS and recreates the database (default pqca) and the pqca_* roles.
# =============================================================================
set -u -o pipefail
EXEC=${PG_EXEC-}; ARGS=${PG_ARGS-}; PW=${ROOT_PW:?set ROOT_PW}; DB=${PG_DATABASE:-pqca}
# The spec commits of the released versions (the commit each Rust release pins as `spec`):
# 0.1.0-beta.4, 0.1.0-beta.5, 0.1.0-beta.11, 0.1.0-beta.13, 0.1.0-beta.14 (beta.6 to beta.9 have beta.5's schema;
# beta.10 was not released; beta.12 has beta.11's). Add each new release whose schema changes here.
BASELINES=${BASELINES:-"a50ca31082e91dba23002252a7b2628953ff0935 759fd4ee61daf26be933ef9393e5f39e3dbe9d34 2309b47c783328009fc5ec04563e792ce86c7d2c 0f70a2daac1b0db9260ca494a3045b6e0b8a6179 cd8c1fcf675527727326e8cdd4181f32e876f8b4"}
admin() { $EXEC env PGPASSWORD="$PW" psql $ARGS -U postgres -d postgres -q -v ON_ERROR_STOP=1 "$@" 2>&1; }
root()  { $EXEC env PGPASSWORD="$PW" psql $ARGS -U postgres -d "$DB" -q -v ON_ERROR_STOP=1 "$@" 2>&1; }
status=0
fail() { echo "FAILED: $1"; status=1; }
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT

reset() { # an empty database and no pqca_* roles (roles are per server, not per database)
  admin -c "DROP DATABASE IF EXISTS $DB WITH (FORCE)" > /dev/null || fail "drop database"
  for r in $(admin -tA -c "SELECT rolname FROM pg_roles WHERE rolname LIKE 'pqca\_%' ORDER BY 1"); do
    admin -c "DROP ROLE \"$r\"" > /dev/null || fail "drop role $r"
  done
  admin -c "CREATE DATABASE $DB" > /dev/null || fail "create database"
}
load() { # files...
  for f in "$@"; do
    out=$(root < "$f" | grep -vE "^NOTICE"); [ -n "$out" ] && fail "$f: $out"
  done
}

SCHEMAS="'security_keys','security_subject_keys','security_keys_dev','app_service_example'"
snapshot() { # file: the catalog as sorted lines
  root -tA -F '|' <<SQL | sort > "$1"
SELECT 'column', table_schema, table_name, column_name, data_type, udt_name,
       coalesce(character_maximum_length::text, ''), coalesce(numeric_precision::text, ''),
       coalesce(numeric_scale::text, ''), coalesce(datetime_precision::text, ''), is_nullable,
       coalesce(column_default, ''), coalesce(collation_name, ''), is_identity, is_generated
  FROM information_schema.columns WHERE table_schema IN ($SCHEMAS);
SELECT 'relation', n.nspname, c.relname, c.relkind
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
 WHERE n.nspname IN ($SCHEMAS) AND c.relkind IN ('r', 'p', 'v', 'm', 'S', 'f');
SELECT 'constraint', n.nspname, c.relname, k.conname, k.contype, pg_get_constraintdef(k.oid)
  FROM pg_constraint k JOIN pg_class c ON c.oid = k.conrelid JOIN pg_namespace n ON n.oid = c.relnamespace
 WHERE n.nspname IN ($SCHEMAS);
SELECT 'index', schemaname, tablename, indexname, indexdef FROM pg_indexes WHERE schemaname IN ($SCHEMAS);
SELECT 'view', schemaname, viewname, md5(definition) FROM pg_views WHERE schemaname IN ($SCHEMAS);
SELECT 'function', n.nspname, p.proname, pg_get_function_identity_arguments(p.oid),
       pg_get_function_result(p.oid), md5(p.prosrc), p.prosecdef, coalesce(array_to_string(p.proconfig, ','), '')
  FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE n.nspname IN ($SCHEMAS);
SELECT 'trigger', n.nspname, c.relname, t.tgname, pg_get_triggerdef(t.oid)
  FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid JOIN pg_namespace n ON n.oid = c.relnamespace
 WHERE n.nspname IN ($SCHEMAS) AND NOT t.tgisinternal;
SELECT 'grant-schema', n.nspname, r.rolname, a.privilege_type, a.is_grantable
  FROM pg_namespace n, aclexplode(n.nspacl) a JOIN pg_roles r ON r.oid = a.grantee
 WHERE n.nspname IN ($SCHEMAS);
SELECT 'grant-relation', n.nspname, c.relname, r.rolname, a.privilege_type, a.is_grantable
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace, aclexplode(c.relacl) a
  JOIN pg_roles r ON r.oid = a.grantee WHERE n.nspname IN ($SCHEMAS);
SELECT 'grant-column', n.nspname, c.relname, att.attname, r.rolname, a.privilege_type
  FROM pg_attribute att JOIN pg_class c ON c.oid = att.attrelid JOIN pg_namespace n ON n.oid = c.relnamespace,
       aclexplode(att.attacl) a JOIN pg_roles r ON r.oid = a.grantee WHERE n.nspname IN ($SCHEMAS);
SELECT 'grant-function', n.nspname, p.proname, pg_get_function_identity_arguments(p.oid), r.rolname, a.privilege_type
  FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace, aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
  JOIN pg_roles r ON r.oid = a.grantee WHERE n.nspname IN ($SCHEMAS);
SELECT 'default-privilege', coalesce(n.nspname, ''), d.defaclobjtype, r.rolname, a.privilege_type
  FROM pg_default_acl d LEFT JOIN pg_namespace n ON n.oid = d.defaclnamespace, aclexplode(d.defaclacl) a
  JOIN pg_roles r ON r.oid = a.grantee;
SELECT 'role', rolname, rolcanlogin, rolinherit, rolcreaterole, rolcreatedb, rolbypassrls
  FROM pg_roles WHERE rolname LIKE 'pqca\_%';
SELECT 'member', g.rolname, m.rolname, am.admin_option
  FROM pg_auth_members am JOIN pg_roles g ON g.oid = am.roleid JOIN pg_roles m ON m.oid = am.member
 WHERE g.rolname LIKE 'pqca\_%' OR m.rolname LIKE 'pqca\_%';
SQL
  # Row counts: seeded rows (algorithm registry) must arrive by upgrade too. The head tables are
  # left out: the library creates their row at first use, so an older database has one and a new
  # one has none.
  root -tA -c "SELECT format('SELECT %L, %L, %L, count(*) FROM %I.%I;', 'rows', table_schema, table_name, table_schema, table_name)
                 FROM information_schema.tables WHERE table_schema IN ($SCHEMAS) AND table_type = 'BASE TABLE'
                 AND table_name NOT IN ('audit_chain_head', 'data_subject_erasure_head', 'data_subject_erasure_chain_head')" \
    | root -tA -F '|' | sort >> "$1"
  sort -o "$1" "$1"
  grep -q '^column|' "$1" || fail "snapshot $1 is empty"
}

echo "== Fresh database from the current schema"
reset; load schema/postgresql/0*.sql; snapshot "$work/fresh.txt"
echo "  $(grep -c '' "$work/fresh.txt") catalog lines"

for base in $BASELINES; do
  echo "== Created by ${base:0:7}, then upgrades/*.sql twice"
  git cat-file -e "$base^{commit}" 2>/dev/null || git fetch --quiet --no-tags --depth=1 origin "$base" \
    || { fail "cannot fetch $base"; continue; }
  mkdir -p "$work/$base"
  for f in $(git ls-tree --name-only "$base" schema/postgresql/ | grep -E '/0[0-9]_[^/]*\.sql$'); do
    git show "$base:$f" > "$work/$base/$(basename "$f")" || fail "git show $base:$f"
  done
  [ -n "$(ls "$work/$base")" ] || { fail "no schema files at $base"; continue; }
  reset; load "$work/$base"/0*.sql
  for round in 1 2; do load schema/postgresql/upgrades/*.sql; done
  snapshot "$work/upgraded.txt"
  if diff -u "$work/fresh.txt" "$work/upgraded.txt" > "$work/diff.txt"; then
    echo "  matches the fresh database"
  else
    fail "upgraded from $base differs from a fresh database (- fresh, + upgraded):"
    grep -E '^[-+][^-+]' "$work/diff.txt" | head -40
  fi
  out=$(root -tA < schema/postgresql/tests/smoke_tests.sql | grep -vE "^NOTICE|^$")
  echo "$out" | grep -q "^passed|" && ! echo "$out" | grep -qv "^passed|" \
    && echo "  smoke tests: $(echo "$out" | cut -d'|' -f2) passed" || { fail "smoke tests after upgrading from $base"; echo "$out" | head; }
  PG_EXEC="$EXEC" PG_ARGS="$ARGS" ROOT_PW="$PW" PG_DATABASE="$DB" bash schema/postgresql/tests/grant_checks.sh \
    | tail -1 | sed "s/^/  /"
  [ "${PIPESTATUS[0]}" = 0 ] || fail "grant checks after upgrading from $base"
done

[ $status = 0 ] && echo "ALL PASSED" || echo "FAILURES"
exit $status
