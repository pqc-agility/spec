#!/usr/bin/env bash
# =============================================================================
# PQC Agility — role and grant checks (run after 01-09 and tests/smoke_tests.sql)
# Usage: MYSQL_EXEC="kubectl -n pqca-schema-test exec -i mysql --" ROOT_PW=... ./grant_checks.sh
#        MYSQL_EXEC="docker exec -i pqca-mysql" ROOT_PW=... ./grant_checks.sh
#        MYSQL_EXEC="" MYSQL_ARGS="-h127.0.0.1 -P3306" ROOT_PW=... ./grant_checks.sh   (local client, e.g., CI)
# Creates throwaway test accounts, then verifies that each role can do exactly what the
# access model allows. Append-only and no-delete rules depend on these grants.
# =============================================================================
set -u
EXEC=${MYSQL_EXEC-}; ARGS=${MYSQL_ARGS-}
# DIALECT=mariadb runs the same suite against MariaDB 12.3 (schema/mariadb, generated from schema/mysql).
DIALECT=${DIALECT:-mysql}
if [ "$DIALECT" = mariadb ]; then CLIENT=mariadb; SCHEMA=schema/mariadb; ROLE_TO=FOR; else CLIENT=mysql; SCHEMA=schema/mysql; ROLE_TO=TO; fi; PW=${ROOT_PW:?set ROOT_PW}
root() { $EXEC $CLIENT $ARGS -uroot -p"$PW" -N -e "$1" 2>&1 | grep -v "Using a password"; }
as()   { $EXEC $CLIENT $ARGS -u"$1" -p"$1-test" -N -e "$2" 2>&1 | grep -v "Using a password"; }
pass=0; fail=0
check() { # name, user, sql, expect(ok|denied)
  out=$(as "$2" "$3"); if echo "$out" | grep -q "denied"; then got=denied; elif echo "$out" | grep -q "ERROR"; then got="error: $out"; else got=ok; fi
  if [ "$got" = "$4" ]; then pass=$((pass+1)); echo "passed  $1"; else fail=$((fail+1)); echo "FAILED  $1 (expected $4, got $got)"; fi
}

for r in rt:pqca_runtime prov:pqca_provisioning pol:pqca_policy_admin aud:pqca_auditor era:pqca_erasure_operator; do
  u=${r%%:*}; role=${r##*:}
  root "DROP USER IF EXISTS '$u'@'%'; CREATE USER '$u'@'%' IDENTIFIED BY '$u-test'; GRANT '$role' TO '$u'@'%'; SET DEFAULT ROLE '$role' $ROLE_TO '$u'@'%';"
done
H="history_id, change_type, changed_datetime, changed_datetime_epoch, changed_by_sm_memb_id, mek_id, key_label, key_version, encryption_algorithm_id, secret_store_provider, secret_key_ref, is_active_status, record_version, created_datetime, created_datetime_epoch, created_by_sm_memb_id"
AES=$(root "SELECT algorithm_id FROM security_keys.crypto_algorithm_registry WHERE algorithm_name='AES-256-CTR'")
V="'0190f1a2-0000-7000-8000-000000000c01','update',UTC_TIMESTAMP(6),100000000000000,'0190f1a2-0000-7000-8000-000000000001','0190f1a2-0000-7000-8000-000000000101','customer-pii',1,'$AES','hashicorp_vault','r','disabled',3,UTC_TIMESTAMP(6),100000000000000,'0190f1a2-0000-7000-8000-000000000001'"

check "runtime reads key metadata"                 rt   "SELECT COUNT(*) FROM security_keys.message_encryption_keys" ok
check "runtime cannot update key metadata"         rt   "UPDATE security_keys.message_encryption_keys SET record_version = record_version" denied
check "runtime cannot write history"               rt   "INSERT INTO security_keys.message_encryption_keys_history ($H) VALUES ($V)" denied
check "provisioning updates key metadata"          prov "UPDATE security_keys.message_encryption_keys SET record_version = 3 WHERE mek_id = '0190f1a2-0000-7000-8000-000000000101'" ok
check "provisioning writes history snapshot"       prov "INSERT INTO security_keys.message_encryption_keys_history ($H) VALUES ($V)" ok
check "provisioning cannot update history"         prov "UPDATE security_keys.message_encryption_keys_history SET key_label = 'x'" denied
check "provisioning cannot delete history"         prov "DELETE FROM security_keys.message_encryption_keys_history" denied
check "provisioning cannot delete key metadata"    prov "DELETE FROM security_keys.message_encryption_keys WHERE mek_id = '0190f1a2-0000-7000-8000-000000000101'" denied
check "provisioning cannot update audit log"       prov "UPDATE security_keys.key_lifecycle_audit_log SET new_value = 'x'" denied
check "provisioning creates/advances the chain head" prov "INSERT INTO security_keys.audit_chain_head (audit_chain_head_id, chain_name, last_row_hash, updated_datetime) VALUES ('0190f1a2-0000-7000-8000-000000000c11', 'key_lifecycle_audit_log', '0000000000000000000000000000000000000000000000000000000000000000', UTC_TIMESTAMP(6)) ON DUPLICATE KEY UPDATE updated_datetime = UTC_TIMESTAMP(6)" ok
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
check "erasure operator creates/moves the counter" era  "INSERT INTO security_keys.data_subject_erasure_head (data_subject_erasure_head_id, head_name, erasure_count, updated_datetime) VALUES ('0190f1a2-0000-7000-8000-000000000c12', 'data_subject_keys', 0, UTC_TIMESTAMP(6)) ON DUPLICATE KEY UPDATE erasure_count = erasure_count" ok
check "runtime reads the erasure counter"            rt   "SELECT erasure_count FROM security_keys.data_subject_erasure_head" ok
check "runtime cannot move the erasure counter"       rt   "UPDATE security_keys.data_subject_erasure_head SET erasure_count = 0" denied

for u in rt prov pol aud era; do root "DROP USER IF EXISTS '$u'@'%';"; done
echo "grant checks: $pass passed, $fail failed"; [ "$fail" -eq 0 ]
