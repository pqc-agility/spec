#!/usr/bin/env bash
# =============================================================================
# PQC Agility: persistent local development environment on Kubernetes (Rancher Desktop / k3s).
# PostgreSQL 19 and OpenBao over TLS, OpenBao holding key material (KV v2) and issuing short-lived
# PostgreSQL users. For development and tests only: one unseal key, kept on this computer.
#
#   pqca-dev.sh up              create, or after a restart: wait and unseal (safe to repeat)
#   pqca-dev.sh run <command>   run a command with the PQCA_TEST_* variables set
#   pqca-dev.sh status
#   pqca-dev.sh stop | start    scale to zero / back (data kept)
#
# Secrets (CA, unseal key, root token, passwords) are written to PQCA_DEV_HOME (default
# ~/.pqca-dev), never to this repository. Needs kubectl, openssl, python, curl.
# =============================================================================
set -euo pipefail
export MSYS_NO_PATHCONV=1
NS=pqca-dev
CONTEXT=${PQCA_DEV_CONTEXT:-rancher-desktop}
HERE=$(cd "$(dirname "$0")" && pwd)
SPEC=$(cd "$HERE/../.." && pwd)
PACK=${PQCA_PACK:-2026.12.5}
D=${PQCA_DEV_HOME:-$HOME/.pqca-dev}
mkdir -p "$D" && chmod 700 "$D"
if command -v cygpath >/dev/null; then D=$(cygpath -m "$D"); HERE=$(cygpath -m "$HERE"); fi
umask 077
PY=$(command -v python3 >/dev/null && python3 -c '' 2>/dev/null && echo python3 || echo python)
k() { kubectl --context "$CONTEXT" -n "$NS" "$@"; }
field() { "$PY" -c 'import json,sys; v=json.load(open(sys.argv[1]))
for p in sys.argv[2].split("."): v=v[int(p)] if p.isdigit() else v[p]
print(v, end="")' "$D/openbao-init.json" "$1"; }
# Requests to OpenBao run inside its pod; tokens and bodies go through standard input, not arguments.
bao() { # token, then bao arguments; standard input is passed on after the token line
  local token=$1; shift
  { printf '%s\n' "$token"; cat; } | k exec -i openbao-0 -- sh -c 'read -r BAO_TOKEN; export BAO_TOKEN; exec bao "$@"' sh "$@"; }
psql_root() { k exec -i postgres-0 -- sh -c 'PGPASSWORD=$POSTGRES_PASSWORD exec psql -q -v ON_ERROR_STOP=1 -h127.0.0.1 -Upostgres -dpqca "$@"' sh "$@"; }

certificates() {
  [ -f "$D/ca.crt" ] && return
  openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:secp384r1 -nodes -days 1825 \
    -subj "/CN=PQC Agility local development CA" -addext "keyUsage=critical,keyCertSign,cRLSign" \
    -keyout "$D/ca.key" -out "$D/ca.crt" 2>/dev/null
  for s in openbao postgres; do
    openssl req -newkey ec -pkeyopt ec_paramgen_curve:secp384r1 -nodes -subj "/CN=$s" \
      -keyout "$D/$s.key" -out "$D/$s.csr" 2>/dev/null
    printf 'subjectAltName=IP:127.0.0.1,DNS:localhost,DNS:%s,DNS:%s.%s.svc\nextendedKeyUsage=serverAuth\nkeyUsage=critical,digitalSignature\nauthorityKeyIdentifier=keyid\nbasicConstraints=CA:FALSE\n' \
      "$s" "$s" "$NS" > "$D/ext.cnf"
    openssl x509 -req -in "$D/$s.csr" -CA "$D/ca.crt" -CAkey "$D/ca.key" -CAcreateserial -days 1825 \
      -extfile "$D/ext.cnf" -out "$D/$s.crt" 2>/dev/null
  done
  rm -f "$D"/ca.key "$D"/*.csr "$D"/ext.cnf "$D"/ca.srl   # the CA signs nothing else
}

unseal() {
  for _ in $(seq 1 60); do
    s=$(k exec openbao-0 -- bao status -format=json 2>/dev/null || true)
    [ -n "$s" ] && break; sleep 2
  done
  case "$s" in *'"initialized": false'*)
    [ ! -s "$D/openbao-init.json" ] || { echo "OpenBao is empty but $D/openbao-init.json exists; move it away first"; exit 1; }
    k exec openbao-0 -- bao operator init -key-shares=1 -key-threshold=1 -format=json > "$D/openbao-init.json"
    s='"sealed": true' ;;
  esac
  case "$s" in *'"sealed": true'*)
    field unseal_keys_b64.0 | "$PY" -c 'import json,sys; print(json.dumps({"key": sys.stdin.read()}))' \
      | k exec -i openbao-0 -- bao write sys/unseal - >/dev/null
    for _ in $(seq 1 30); do k exec openbao-0 -- bao status >/dev/null 2>&1 && break; sleep 1; done ;;
  esac
  k exec openbao-0 -- bao status >/dev/null && echo "OpenBao unsealed"
}

database() {
  if [ "$(echo "SELECT count(*) FROM pg_roles WHERE rolname = 'pqca_rt'" | psql_root -At)" = 0 ]; then
    for f in "$SPEC"/schema/postgresql/0*.sql "$SPEC/policy-packs/core/$PACK/pack.postgresql.sql" "$HERE/dev-users.sql"; do
      psql_root < "$f" >/dev/null 2>"$D/psql.log" || { cat "$D/psql.log"; exit 1; }
    done
    echo "Schema, policy pack $PACK, and development users loaded"
  fi
}

secrets_engines() {
  local root; root=$(field root_token)
  mounts=$(bao "$root" secrets list -format=json </dev/null)
  case "$mounts" in *'"database/"'*) return ;; esac
  case "$mounts" in *'"secret/"'*) ;; *) bao "$root" secrets enable -path=secret -version=2 kv </dev/null >/dev/null ;; esac
  # OpenBao's own database account: it may create users in the library's roles, and nothing else.
  local pw; pw=$(openssl rand -hex 24)
  psql_root <<SQL
DO \$\$ BEGIN IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'openbao_issuer') THEN CREATE ROLE openbao_issuer LOGIN CREATEROLE NOINHERIT; END IF; END \$\$;
ALTER ROLE openbao_issuer PASSWORD '$pw';
GRANT pqca_runtime, pqca_provisioning, pqca_policy_admin TO openbao_issuer WITH ADMIN OPTION;
SQL
  bao "$root" policy write pqca-dev - >/dev/null <<'HCL'
path "secret/data/pqc-agility-ci/*"     { capabilities = ["create", "read", "update", "delete"] }
path "secret/metadata/pqc-agility-ci/*" { capabilities = ["read", "list", "delete"] }
path "database/creds/pqca-*"            { capabilities = ["read"] }
HCL
  bao "$root" secrets enable database </dev/null >/dev/null
  printf '{"plugin_name":"postgresql-database-plugin","connection_url":"postgresql://{{username}}:{{password}}@postgres.%s.svc:5432/pqca?sslmode=verify-full&sslrootcert=/tls/ca.crt","username":"openbao_issuer","password":"%s","allowed_roles":"pqca-runtime,pqca-provisioning,pqca-policy"}' "$NS" "$pw" \
    | bao "$root" write database/config/pqca - >/dev/null
  for pair in pqca-runtime:pqca_runtime pqca-provisioning:pqca_provisioning pqca-policy:pqca_policy_admin; do
    printf '{"db_name":"pqca","default_ttl":"60s","max_ttl":"60s","creation_statements":["CREATE ROLE \\"{{name}}\\" WITH LOGIN PASSWORD '"'{{password}}'"' VALID UNTIL '"'{{expiration}}'"' IN ROLE %s;"],"revocation_statements":["DROP ROLE IF EXISTS \\"{{name}}\\";"]}' "${pair##*:}" \
      | bao "$root" write "database/roles/${pair%%:*}" - >/dev/null
  done
  echo "OpenBao: KV v2, dynamic PostgreSQL users, and the pqca-dev policy configured"
}

up() {
  certificates
  [ -s "$D/postgres-password" ] || openssl rand -hex 24 | tr -d '\n' > "$D/postgres-password"
  kubectl --context "$CONTEXT" get namespace "$NS" >/dev/null 2>&1 || kubectl --context "$CONTEXT" create namespace "$NS"
  for s in openbao postgres; do
    k get secret "$s-tls" >/dev/null 2>&1 || k create secret generic "$s-tls" --from-file=tls.crt="$D/$s.crt" --from-file=tls.key="$D/$s.key" --from-file=ca.crt="$D/ca.crt"
  done
  k get secret postgres-superuser >/dev/null 2>&1 || k create secret generic postgres-superuser --from-file=password="$D/postgres-password"
  k apply -f "$HERE/pqca-dev.yaml"
  k rollout status statefulset/postgres --timeout=180s & k rollout status statefulset/openbao --timeout=180s; wait
  k rollout status statefulset/relay --timeout=60s >/dev/null
  unseal; database; secrets_engines
  echo "pqca-dev is ready"
}

run() {
  [ $# -gt 0 ] || { echo "usage: pqca-dev.sh run <command>"; exit 2; }
  k exec openbao-0 -- bao status >/dev/null 2>&1 || unseal
  # A two-hour token limited to the pqca-dev policy; the root token never reaches the command.
  local token; token=$(bao "$(field root_token)" token create -policy=pqca-dev -ttl=2h -field=token </dev/null)
  unset MSYS_NO_PATHCONV
  PQCA_TEST_PG_HOST=127.0.0.1 PQCA_TEST_PG_PORT=25432 PQCA_TEST_PG_CA_FILE="$D/ca.crt" \
    PQCA_TEST_VAULT_TLS_ADDR=https://127.0.0.1:28210 PQCA_TEST_VAULT_TOKEN="$token" PQCA_TEST_VAULT_CA_FILE="$D/ca.crt" \
    "$PY" "$HERE/relay.py" "$CONTEXT" "25432=postgres.$NS.svc:5432" "28210=openbao.$NS.svc:8200" -- "$@"
}

case "${1:-}" in
  up) up ;;
  run) shift; run "$@" ;;
  status) k get pods,pvc; k exec openbao-0 -- bao status | grep -E '^(Sealed|Version|Storage)' || true ;;
  stop) k scale statefulset --all --replicas=0 ;;
  start) k scale statefulset --all --replicas=1; up ;;
  *) sed -n '3,14p' "$0"; exit 2 ;;
esac
