#!/usr/bin/env bash
# =============================================================================
# PQC Agility — role and grant checks for PostgreSQL (run after 01-09 and tests/smoke_tests.sql)
# Usage: PG_EXEC="docker exec -i pqca-postgres" PG_ARGS="-h127.0.0.1" ROOT_PW=... ./grant_checks.sh
# The same checks as schema/mysql/tests/grant_checks.sh.
# =============================================================================
set -u -o pipefail
EXEC=${PG_EXEC-}; ARGS=${PG_ARGS-}; PW=${ROOT_PW:?set ROOT_PW}; DB=${PG_DATABASE:-pqca}
root() { $EXEC env PGPASSWORD="$PW" psql $ARGS -U postgres -d "$DB" -tA -v ON_ERROR_STOP=1 -c "$1" 2>&1; }
as()   { $EXEC env PGPASSWORD="$1-test" psql $ARGS -U "$1" -d "$DB" -tA -v ON_ERROR_STOP=1 -c "$2" 2>&1; }

pass=0; fail=0
check() { # name, user, sql, expect(ok|denied)
  out=$(as "$2" "$3"); if echo "$out" | grep -q "permission denied"; then got=denied; elif echo "$out" | grep -q "ERROR"; then got="error: $out"; else got=ok; fi
  if [ "$got" = "$4" ]; then pass=$((pass+1)); echo "passed  $1"; else fail=$((fail+1)); echo "FAILED  $1 (expected $4, got $got)"; fi
}

for r in rt:pqca_runtime prov:pqca_provisioning pol:pqca_policy_admin aud:pqca_auditor era:pqca_erasure_operator; do
  u=${r%%:*}; role=${r##*:}
  root "DROP USER IF EXISTS $u; CREATE USER $u PASSWORD '$u-test' IN ROLE $role;" > /dev/null
done
H="history_id, change_type, changed_datetime, changed_datetime_epoch, changed_by_sm_memb_id, mek_id, key_label, key_version, encryption_algorithm_id, secret_store_provider, secret_key_ref, is_active_status, record_version, created_datetime, created_datetime_epoch, created_by_sm_memb_id"
AES=$(root "SELECT algorithm_id FROM security_keys.crypto_algorithm_registry WHERE algorithm_name='AES-256-CTR'")
NOW="(CURRENT_TIMESTAMP AT TIME ZONE 'UTC')"
V="'0190f1a2-0000-7000-8000-000000000c01','update',$NOW,100000000000000,'0190f1a2-0000-7000-8000-000000000001','0190f1a2-0000-7000-8000-000000000101','customer-pii',1,'$AES','hashicorp_vault','r','disabled',3,$NOW,100000000000000,'0190f1a2-0000-7000-8000-000000000001'"

check "runtime reads key metadata"                 rt   "SELECT COUNT(*) FROM security_keys.message_encryption_keys" ok
check "runtime cannot update key metadata"         rt   "UPDATE security_keys.message_encryption_keys SET record_version = record_version" denied
check "runtime cannot write history"               rt   "INSERT INTO security_keys.message_encryption_keys_history ($H) VALUES ($V)" denied
check "provisioning updates key metadata"          prov "UPDATE security_keys.message_encryption_keys SET record_version = 3 WHERE mek_id = '0190f1a2-0000-7000-8000-000000000101'" ok
check "provisioning writes history snapshot"       prov "INSERT INTO security_keys.message_encryption_keys_history ($H) VALUES ($V)" ok
check "provisioning cannot update history"         prov "UPDATE security_keys.message_encryption_keys_history SET key_label = 'x'" denied
check "provisioning cannot delete history"         prov "DELETE FROM security_keys.message_encryption_keys_history" denied
check "provisioning cannot delete key metadata"    prov "DELETE FROM security_keys.message_encryption_keys WHERE mek_id = '0190f1a2-0000-7000-8000-000000000101'" denied
check "provisioning cannot update audit log"       prov "UPDATE security_keys.key_lifecycle_audit_log SET new_value = 'x'" denied
check "provisioning creates/advances the chain head" prov "INSERT INTO security_keys.audit_chain_head (audit_chain_head_id, chain_name, last_row_hash, updated_datetime) VALUES ('0190f1a2-0000-7000-8000-000000000c11', 'key_lifecycle_audit_log', '0000000000000000000000000000000000000000000000000000000000000000', $NOW) ON CONFLICT (chain_name) DO UPDATE SET updated_datetime = EXCLUDED.updated_datetime" ok
check "policy admin cannot update rules"           pol  "UPDATE security_keys.publication_algorithm_rules SET rule_status = 'approved'" denied
check "policy admin cannot delete rules"           pol  "DELETE FROM security_keys.publication_algorithm_rules" denied
check "policy admin cannot change key metadata"    pol  "UPDATE security_keys.message_encryption_keys SET record_version = record_version" denied
check "policy admin cannot update checkpoints"   pol  "UPDATE security_keys.audit_checkpoints SET signature = 'x'" denied
check "policy admin cannot delete checkpoints"   pol  "DELETE FROM security_keys.audit_checkpoints" denied
check "provisioning cannot write checkpoints"    prov "DELETE FROM security_keys.audit_checkpoints" denied
check "auditor reads checkpoints"                aud  "SELECT COUNT(*) FROM security_keys.audit_checkpoints" ok
check "auditor reads audit log"                    aud  "SELECT COUNT(*) FROM security_keys.key_lifecycle_audit_log" ok
check "auditor cannot read subject keys"           aud  "SELECT COUNT(*) FROM security_subject_keys.data_subject_keys" denied
check "erasure operator cannot delete events"      era  "DELETE FROM security_keys.data_subject_erasure_events" denied
check "erasure operator reads checkpoints"      era  "SELECT COUNT(*) FROM security_keys.data_subject_erasure_checkpoints" ok
check "erasure operator cannot change checkpoints" era "UPDATE security_keys.data_subject_erasure_checkpoints SET signature = signature" denied
check "erasure operator cannot delete checkpoints" era "DELETE FROM security_keys.data_subject_erasure_checkpoints" denied
check "runtime cannot write erasure checkpoints"  rt   "DELETE FROM security_keys.data_subject_erasure_checkpoints" denied
check "runtime cannot insert audit checkpoints"     rt   "INSERT INTO security_keys.audit_checkpoints (checkpoint_id) VALUES (NULL)" denied
check "provisioning cannot insert audit checkpoints" prov "INSERT INTO security_keys.audit_checkpoints (checkpoint_id) VALUES (NULL)" denied
check "auditor cannot insert audit checkpoints"     aud  "INSERT INTO security_keys.audit_checkpoints (checkpoint_id) VALUES (NULL)" denied
check "runtime cannot insert erasure checkpoints"   rt   "INSERT INTO security_keys.data_subject_erasure_checkpoints (checkpoint_id) VALUES (NULL)" denied
check "provisioning cannot insert erasure checkpoints" prov "INSERT INTO security_keys.data_subject_erasure_checkpoints (checkpoint_id) VALUES (NULL)" denied
check "auditor cannot insert erasure checkpoints"   aud  "INSERT INTO security_keys.data_subject_erasure_checkpoints (checkpoint_id) VALUES (NULL)" denied
check "provisioning refreshes its inventory"        prov "UPDATE security_keys.crypto_provider_inventory SET observed_datetime_epoch = observed_datetime_epoch WHERE content_sha256 = 'x' AND observed_datetime_epoch < 0" ok
check "policy admin refreshes its inventory"        pol  "UPDATE security_keys.crypto_provider_inventory SET observed_datetime_epoch = observed_datetime_epoch WHERE content_sha256 = 'x' AND observed_datetime_epoch < 0" ok
check "erasure operator refreshes its inventory"    era  "UPDATE security_keys.crypto_provider_inventory SET observed_datetime_epoch = observed_datetime_epoch WHERE content_sha256 = 'x' AND observed_datetime_epoch < 0" ok
# The upsert each part runs (no row): ON CONFLICT reads EXCLUDED columns, which needs SELECT on them.
UPSERT="INSERT INTO security_keys.crypto_provider_inventory AS i (content_sha256) SELECT 'x' WHERE false ON CONFLICT (content_sha256) DO UPDATE SET observed_datetime = EXCLUDED.observed_datetime, observed_datetime_epoch = EXCLUDED.observed_datetime_epoch WHERE i.observed_datetime_epoch < EXCLUDED.observed_datetime_epoch - 3600000000"
for r in rt prov pol era; do check "$r writes its inventory with the upsert" $r "$UPSERT" ok; done
check "erasure operator cannot read inventory rows" era  "SELECT node_id FROM security_keys.crypto_provider_inventory" denied
check "erasure operator cannot change inventory rows" era "UPDATE security_keys.crypto_provider_inventory SET node_id = 'x' WHERE 1 = 0" denied
check "erasure operator cannot delete inventory rows" era "DELETE FROM security_keys.crypto_provider_inventory" denied
check "auditor cannot write inventory rows"         aud  "INSERT INTO security_keys.crypto_provider_inventory (observation_id) VALUES (NULL)" denied
check "erasure operator cannot delete hold records" era "DELETE FROM security_keys.data_subject_legal_holds" denied
check "erasure operator advances the chain head"  era  "UPDATE security_keys.data_subject_erasure_chain_head SET last_row_hash = last_row_hash WHERE 1 = 0" ok
check "erasure operator cannot change the chain start" era "UPDATE security_keys.data_subject_erasure_chain_head SET unchained_event_count = 0" denied
check "erasure operator closes a hold record"     era  "UPDATE security_keys.data_subject_legal_holds SET release_ref = release_ref WHERE 1 = 0" ok
check "erasure operator cannot change a hold reason" era "UPDATE security_keys.data_subject_legal_holds SET hold_reason = 'x'" denied
check "erasure operator cannot change who placed a hold" era "UPDATE security_keys.data_subject_legal_holds SET placed_by_sm_memb_id = placed_by_sm_memb_id" denied
check "erasure operator creates/moves the counter" era  "INSERT INTO security_keys.data_subject_erasure_head AS h (data_subject_erasure_head_id, head_name, erasure_count, updated_datetime) VALUES ('0190f1a2-0000-7000-8000-000000000c12', 'data_subject_keys', 0, $NOW) ON CONFLICT (head_name) DO UPDATE SET erasure_count = h.erasure_count" ok
check "runtime reads the erasure counter"            rt   "SELECT erasure_count FROM security_keys.data_subject_erasure_head" ok
check "runtime cannot move the erasure counter"       rt   "UPDATE security_keys.data_subject_erasure_head SET erasure_count = 0" denied

for u in rt prov pol aud era; do root "DROP USER IF EXISTS $u;" > /dev/null; done
echo "grant checks: $pass passed, $fail failed"; [ "$fail" -eq 0 ]
