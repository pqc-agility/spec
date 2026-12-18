"""Generate 09_history.sql from the CREATE TABLE statements in 01-03.

Usage: python tools/gen_history.py schema/mysql
"""
import re, sys, os
root = sys.argv[1]
src = ''.join(open(os.path.join(root, f), encoding='utf-8').read() for f in
              ('01_security_keys_core.sql', '02_policy.sql', '03_operations.sql'))

TABLES = [  # (table, entity id columns, block delete?)
    ('message_encryption_keys', ['mek_id'], True),
    ('message_digital_signature_keys', ['mdsk_id'], True),
    ('message_blind_index_keys', ['mbik_id'], True),
    ('counterparties', ['counterparty_id'], False),
    ('crypto_policy_profiles', ['profile_id'], False),
    ('crypto_policy_profile_algorithm_settings', ['profile_id', 'algorithm_id'], False),
    ('crypto_transition_actions', ['action_id'], False),
    ('field_crypto_policies', ['field_policy_id'], False),
    ('wire_channel_policies', ['wire_policy_id'], False),
    ('rotation_jobs', ['rotation_job_id'], False),
]

def columns(table):
    m = re.search(r'CREATE TABLE `' + table + r'` \((.*?)\n\) ENGINE', src, re.S)
    assert m, table
    cols = []
    for line in m.group(1).split('\n'):
        cm = re.match(r'\s+`(\w+)`\s+(.*?),?$', line)
        if not cm:
            continue
        name, defn = cm.group(1), cm.group(2)
        defn = re.sub(r"\s+COMMENT '[^']*'", '', defn)
        defn = re.sub(r'\s+AUTO_INCREMENT', '', defn)
        cols.append((name, defn))
    return cols

out = ['''-- =============================================================================
-- PQC Agility — Reference MySQL Schema (Blueprint v8.2)
-- 09: Current-state history tables (generated from 01-03; do not edit by hand)
-- =============================================================================
-- Current-state tables are updated in place and keep stable row identifiers (e.g., mek_id),
-- so foreign keys and business keys stay valid. Every INSERT, UPDATE, and DELETE writes a
-- full snapshot of the row to <table>_history through AFTER triggers, so history is complete
-- even for changes made outside the library. History tables are append-only.
--
-- To link a change to its audit event, the provisioning layer sets the session variable
-- @pqca_audit_event_id before the change and clears it afterwards.
--
-- Key metadata rows are never deleted (keys are retired through is_active_status), so DELETE
-- is rejected on the three key tables.
--
-- security_subject_keys.data_subject_keys deliberately has NO history table: copies of wrapped
-- subject keys would defeat erasure (Blueprint Section 9.8).
-- =============================================================================
USE `security_keys`;
''']

for table, ids, block_delete in TABLES:
    cols = columns(table)
    names = [c[0] for c in cols]
    h = table + '_history'
    defs = ',\n'.join(f'  `{n}` {d}' for n, d in cols)
    idx = ', '.join(f'`{c}`' for c in ids)
    out.append(f'''
-- -----------------------------------------------------------------------------
-- {h}
-- -----------------------------------------------------------------------------
CREATE TABLE `{h}` (
  `history_seq`            bigint UNSIGNED NOT NULL AUTO_INCREMENT,
  `change_type`            enum('insert','update','delete') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `history_datetime`       datetime(6) NOT NULL COMMENT 'UTC',
  `history_datetime_epoch` bigint NOT NULL,
  `audit_event_id`         char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'From @pqca_audit_event_id when set',
{defs},
  PRIMARY KEY (`history_seq`),
  KEY `idx_{h[:40]}_entity` ({idx}, `history_seq`)
) ENGINE=InnoDB COMMENT='Append-only snapshots of {table}';
''')
    col_list = ', '.join(f'`{n}`' for n in names)
    trig = []
    for event, change, ref in (('INSERT', 'insert', 'NEW'), ('UPDATE', 'update', 'NEW'), ('DELETE', 'delete', 'OLD')):
        vals = ', '.join(f'{ref}.`{n}`' for n in names)
        tname = f'trg_{table[:40]}_h_{change[:3]}'
        trig.append(f'''CREATE TRIGGER `{tname}` AFTER {event} ON `{table}` FOR EACH ROW
BEGIN
  INSERT INTO `{h}` (`change_type`, `history_datetime`, `history_datetime_epoch`, `audit_event_id`, {col_list})
  VALUES ('{change}', UTC_TIMESTAMP(6), FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000), @pqca_audit_event_id, {vals});
END//''')
    if block_delete:
        trig.append(f'''CREATE TRIGGER `trg_{table[:40]}_no_del` BEFORE DELETE ON `{table}` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '{table}: key metadata is never deleted; retire keys through is_active_status'; END//''')
    trig.append(f'''CREATE TRIGGER `trg_{h[:40]}_no_upd` BEFORE UPDATE ON `{h}` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '{h} is append-only'; END//
CREATE TRIGGER `trg_{h[:40]}_no_del` BEFORE DELETE ON `{h}` FOR EACH ROW
BEGIN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '{h} is append-only'; END//''')
    out.append('DELIMITER //\n' + '\n'.join(trig) + '\nDELIMITER ;\n')

open(os.path.join(root, '09_history.sql'), 'w', encoding='utf-8').write('\n'.join(out))
print('generated', len(TABLES), 'history tables')
