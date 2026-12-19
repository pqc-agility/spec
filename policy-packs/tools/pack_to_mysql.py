"""Validate a policy data pack and generate its MySQL import script.

Usage:
  python policy-packs/tools/pack_to_mysql.py policy-packs/core/2026.12.0/pack.json \
         --registry schema/mysql/05_seed_algorithm_registry.sql > pack.mysql.sql

Identifiers are derived deterministically (UUIDv8, SHA-256 name-based per RFC 9562
Appendix B.2) from the pack name and each entity's natural key, so every installation
gets the same identifiers and re-importing a pack is idempotent. Entities keep their
identifiers across pack versions; a changed fact is a new entry that names the entry it
supersedes.

The generated script inserts only rows that do not exist yet (INSERT ... SELECT ... WHERE
NOT EXISTS), so it needs INSERT privileges only (role pqca_policy_admin). The library's
importer (IPolicyAdministration.importDataPack) runs the same inserts and additionally
appends the audit event (data_pack_imported) to the hash-chained audit log.
"""
import argparse, datetime, hashlib, json, re, sys

NAMESPACE = bytes.fromhex('6b1f0a3c9d2e4f5a8b7c6d5e4f3a2b1c')  # fixed namespace for pqc-agility policy packs

def uuid8(name: str) -> str:
    b = bytearray(hashlib.sha256(NAMESPACE + name.encode('utf-8')).digest()[:16])
    b[6] = (b[6] & 0x0F) | 0x80   # version 8
    b[8] = (b[8] & 0x3F) | 0x80   # RFC 9562 variant
    h = b.hex()
    return f'{h[:8]}-{h[8:12]}-{h[12:16]}-{h[16:20]}-{h[20:]}'

def q(v):
    if v is None:
        return 'NULL'
    if isinstance(v, bool):
        return '1' if v else '0'
    if isinstance(v, int):
        return str(v)
    return "'" + str(v).replace('\\', '\\\\').replace("'", "''") + "'"

PURPOSE_TYPES = {'cipher': 'cipher', 'kem': 'kem', 'signature': 'signature', 'mac': 'mac', 'blind_index': 'mac',
                 'kdf': 'kdf', 'key_wrap': 'key_wrap', 'file_hash': 'hash'}

def rule_key(r):
    rev = r.get('revision', 1)
    return f"{r['publication']}|{r['algorithm_name']}|{r['effective_from']}" + (f'|r{rev}' if rev > 1 else '')

def validate(pack, registry_names, registry_types, registry_flags=None):
    errors = []
    registry_flags = registry_flags or {}
    auth = {a['short_name'] for a in pack['authorities']}
    pubs = {p['short_ref'] for p in pack['publications']}
    def check_date(d, where):
        try:
            datetime.date.fromisoformat(d)
        except ValueError:
            errors.append(f'{where}: invalid date {d}')
    def check_precision(d, prec, where):
        x = datetime.date.fromisoformat(d)
        nxt = x + datetime.timedelta(days=1)
        if prec == 'month' and nxt.month == x.month:
            errors.append(f'{where}: month precision must use the last day of the month ({d})')
        if prec == 'year' and (x.month, x.day) != (12, 31):
            errors.append(f'{where}: year precision must use 31 December ({d})')
    for p in pack['publications']:
        if p['authority'] not in auth: errors.append(f"publication {p['short_ref']}: unknown authority {p['authority']}")
        check_date(p['publication_date'], p['short_ref']); check_precision(p['publication_date'], p['publication_date_precision'], p['short_ref'])
    seen_rules = set()
    for r in pack['algorithm_rules']:
        where = f"rule {r['publication']}/{r['algorithm_name']}/{r['effective_from']}"
        if r['publication'] not in pubs: errors.append(f'{where}: unknown publication')
        if r['algorithm_name'] not in registry_names: errors.append(f'{where}: algorithm not in registry')
        if rule_key(r) in seen_rules: errors.append(f'{where}: duplicate (use revision for a superseding rule)')
        seen_rules.add(rule_key(r))
        if r.get('supersedes') and r['supersedes'] not in {rule_key(x) for x in pack['algorithm_rules']}: errors.append(f'{where}: supersedes unknown rule {r["supersedes"]}')
        check_date(r['effective_from'], where)
    for kind in ('milestones', 'requirements'):
        keys = set()
        for m in pack[kind]:
            if m['publication'] not in pubs: errors.append(f"{kind} {m['key']}: unknown publication")
            if m['key'] in keys: errors.append(f"{kind} {m['key']}: duplicate key")
            keys.add(m['key'])
            if 'due_date' in m:
                check_date(m['due_date'], m['key']); check_precision(m['due_date'], m.get('due_date_precision', 'day'), m['key'])
    for pr in pack['profiles']:
        for p in pr['publications']:
            if p not in pubs: errors.append(f"profile {pr['profile_name']}: unknown publication {p}")
        if pr['algorithm_settings'] not in pack['algorithm_setting_sets']:
            errors.append(f"profile {pr['profile_name']}: unknown setting set {pr['algorithm_settings']}")
    for name, s in pack['algorithm_setting_sets'].items():
        both = set(s['enabled']) & set(s['disabled'])
        if both: errors.append(f'setting set {name}: enabled and disabled {sorted(both)}')
        for a in s['enabled'] + s['disabled']:
            if a not in registry_names: errors.append(f'setting set {name}: {a} not in registry')
        missing = registry_names - set(s['enabled']) - set(s['disabled'])
        if missing: errors.append(f'setting set {name}: registry algorithms without a setting {sorted(missing)}')
        for purpose, alg in s.get('defaults', {}).items():
            if alg not in s['enabled']: errors.append(f'setting set {name}: default {purpose}={alg} is not enabled')
            elif registry_types.get(alg) != PURPOSE_TYPES[purpose]: errors.append(f'setting set {name}: default {purpose}={alg} has type {registry_types.get(alg)}, expected {PURPOSE_TYPES[purpose]}')
        if 'defaults' in s and set(s['defaults']) != set(PURPOSE_TYPES): errors.append(f'setting set {name}: defaults must cover {sorted(PURPOSE_TYPES)}')
        for a in s['enabled']:
            standalone, verify_only, status = registry_flags.get(a, (1, 0, 'supported'))
            if not standalone: errors.append(f'setting set {name}: {a} is component-only and cannot be enabled')
            if verify_only: errors.append(f'setting set {name}: {a} is verify-only and cannot be enabled')
            if status != 'supported': errors.append(f'setting set {name}: {a} has registry status {status} and cannot be enabled')
    for rv in pack.get('setting_revisions', []):
        where = f"setting revision {rv['algorithm_setting_set']}/{rv['algorithm_name']}"
        s = pack['algorithm_setting_sets'].get(rv['algorithm_setting_set'])
        if s is None: errors.append(f'{where}: unknown setting set'); continue
        if rv['algorithm_name'] not in registry_names: errors.append(f'{where}: algorithm not in registry')
        if rv['from_enabled'] == rv['to_enabled']: errors.append(f'{where}: from_enabled equals to_enabled')
        if (rv['algorithm_name'] in s['enabled']) != rv['to_enabled']: errors.append(f'{where}: to_enabled does not match the setting set')
        if rv['revised_in'] != pack['pack_version']: errors.append(f'{where}: revised_in must be this pack version')
    return errors

PERMITTED = ('approved', 'acceptable', 'approved_hybrid_only')

def endorsement_warnings(pack):
    """Every algorithm a profile enables must be permitted by at least one publication the profile follows,
    as of the pack's published date (otherwise the policy evaluator would report the profile's own settings)."""
    superseded = {r['supersedes'] for r in pack['algorithm_rules'] if r.get('supersedes')}
    current = [r for r in pack['algorithm_rules'] if rule_key(r) not in superseded]
    warnings = []
    for pr in pack['profiles']:
        sset = pack['algorithm_setting_sets'][pr['algorithm_settings']]
        for alg in sset['enabled']:
            ok = False
            for pub in pr['publications']:
                rs = sorted([r for r in current if r['publication'] == pub and r['algorithm_name'] == alg
                             and r['effective_from'] <= pack['published_date']], key=lambda r: r['effective_from'])
                if rs and rs[-1]['rule_status'] in PERMITTED:
                    ok = True
            if not ok:
                warnings.append(f"profile {pr['profile_name']}: enabled algorithm {alg} is not permitted by any followed publication")
    return warnings

def main():
    # Always emit UTF-8 with LF line endings, whatever the platform's default encoding
    # (on Windows, redirected stdout would otherwise use the ANSI code page).
    sys.stdout.reconfigure(encoding='utf-8', newline='\n')
    ap = argparse.ArgumentParser()
    ap.add_argument('pack'); ap.add_argument('--registry', required=True)
    ap.add_argument('--strict', action='store_true', help='treat endorsement warnings as errors (used in CI for the current pack)')
    a = ap.parse_args()
    raw = open(a.pack, 'rb').read()
    pack = json.loads(raw)
    registry_types = dict(re.findall(r"^\('[0-9a-f-]{36}','([A-Za-z0-9-]+)','([a-z_]+)',", open(a.registry, encoding='utf-8').read(), re.M))
    registry_names = set(registry_types)
    registry_flags = {m[0]: (int(m[1]), int(m[2]), m[3]) for m in re.findall(
        r"^\('[0-9a-f-]{36}','([A-Za-z0-9-]+)',.*?'[a-z0-9:-]+',([01]),([01]),'([a-z]+)'", open(a.registry, encoding='utf-8').read(), re.M | re.S)}
    errors = validate(pack, registry_names, registry_types, registry_flags)
    warnings = endorsement_warnings(pack) if not errors else []
    if a.strict:
        errors += warnings
    elif warnings:
        sys.stderr.write('\n'.join('warning: ' + w for w in warnings) + '\n')
    if errors:
        sys.stderr.write('\n'.join(errors) + '\n'); sys.exit(1)

    name, ver = pack['pack_name'], pack['pack_version']
    pid = lambda kind, key: uuid8(f'{name}:{kind}:{key}')
    pack_id = uuid8(f'{name}:pack:{ver}')
    actor = uuid8('pqc-agility:actor:policy-pack-importer')
    pub_dt = pack['published_date'] + ' 00:00:00.000000'
    epoch = int(datetime.datetime.fromisoformat(pack['published_date']).replace(tzinfo=datetime.timezone.utc).timestamp() * 1000)
    created = f"{q(pub_dt)}, {epoch}, {q(actor)}"

    out = [f"-- Generated by policy-packs/tools/pack_to_mysql.py from {name} {ver}; do not edit by hand.",
           f"-- content_sha256: {hashlib.sha256(raw).hexdigest()}",
           "SET NAMES utf8mb4;", "USE `security_keys`;", "START TRANSACTION;"]
    def ins(table, cols, vals, pk_col, pk_val):
        out.append(f"INSERT INTO `{table}` ({', '.join(f'`{c}`' for c in cols)})\n  SELECT {', '.join(vals)} FROM DUAL\n"
                   f"  WHERE NOT EXISTS (SELECT 1 FROM `{table}` WHERE `{pk_col}` = {q(pk_val)});")

    ins('crypto_policy_data_packs', ['data_pack_id', 'pack_name', 'pack_version', 'published_date', 'content_sha256', 'imported_datetime', 'imported_datetime_epoch', 'imported_by_sm_memb_id'],
        [q(pack_id), q(name), q(ver), q(pack['published_date']), q(hashlib.sha256(raw).hexdigest()), 'UTC_TIMESTAMP(6)', 'FLOOR(UNIX_TIMESTAMP(NOW(6)) * 1000)', q(actor)], 'data_pack_id', pack_id)

    for x in pack['authorities']:
        i = pid('authority', x['short_name'])
        ins('policy_authorities', ['authority_id', 'short_name', 'name', 'jurisdiction', 'authority_type', 'website_url', 'data_pack_id', 'created_datetime', 'created_datetime_epoch', 'created_by_sm_memb_id'],
            [q(i), q(x['short_name']), q(x['name']), q(x['jurisdiction']), q(x['authority_type']), q(x.get('website_url')), q(pack_id), created], 'authority_id', i)

    for x in pack['publications']:
        i = pid('publication', x['short_ref'])
        sup = pid('publication', x['supersedes']) if x.get('supersedes') else None
        ins('policy_publications', ['publication_id', 'authority_id', 'short_ref', 'title', 'publication_type', 'publication_category', 'legal_force', 'applicability_scope', 'lifecycle_status', 'version_label',
            'publication_date', 'publication_date_precision', 'effective_date', 'url', 'verification_status', 'notes', 'supersedes_publication_id', 'recorded_at', 'data_pack_id', 'created_datetime', 'created_datetime_epoch', 'created_by_sm_memb_id'],
            [q(i), q(pid('authority', x['authority'])), q(x['short_ref']), q(x['title']), q(x['publication_type']), q(x['publication_category']), q(x['legal_force']), q(x.get('applicability_scope')), q(x['lifecycle_status']), q(x.get('version_label')),
             q(x['publication_date']), q(x['publication_date_precision']), q(x.get('effective_date')), q(x.get('url')), q(x['verification_status']), q(x.get('notes')), q(sup), q(pub_dt), q(pack_id), created], 'publication_id', i)

    for x in pack['algorithm_rules']:
        i = pid('rule', rule_key(x))
        sup = pid('rule', x['supersedes']) if x.get('supersedes') else None
        alg = f"(SELECT `algorithm_id` FROM `crypto_algorithm_registry` WHERE `algorithm_name` = {q(x['algorithm_name'])})"
        ins('publication_algorithm_rules', ['rule_id', 'publication_id', 'algorithm_id', 'rule_status', 'recommendation', 'effective_from', 'scope', 'source_reference', 'verification_status', 'notes', 'supersedes_rule_id', 'recorded_at', 'data_pack_id', 'created_by_sm_memb_id'],
            [q(i), q(pid('publication', x['publication'])), alg, q(x['rule_status']), q(x.get('recommendation', 'none')), q(x['effective_from']), q(x.get('scope')), q(x['source_reference']), q(x['verification_status']), q(x.get('notes')), q(sup), q(pub_dt), q(pack_id), q(actor)], 'rule_id', i)

    for x in pack['milestones']:
        i = pid('milestone', x['key'])
        sup = pid('milestone', x['supersedes']) if x.get('supersedes') else None
        ins('publication_milestones', ['milestone_id', 'publication_id', 'milestone_type', 'scope', 'due_date', 'due_date_precision', 'description', 'source_reference', 'verification_status', 'supersedes_milestone_id', 'recorded_at', 'data_pack_id', 'created_by_sm_memb_id'],
            [q(i), q(pid('publication', x['publication'])), q(x['milestone_type']), q(x.get('scope')), q(x['due_date']), q(x['due_date_precision']), q(x['description']), q(x['source_reference']), q(x['verification_status']), q(sup), q(pub_dt), q(pack_id), q(actor)], 'milestone_id', i)

    for x in pack['requirements']:
        i = pid('requirement', x['key'])
        sup = pid('requirement', x['supersedes']) if x.get('supersedes') else None
        ins('publication_requirements', ['requirement_id', 'publication_id', 'requirement_type', 'description', 'due_date', 'due_date_precision', 'source_reference', 'verification_status', 'supersedes_requirement_id', 'recorded_at', 'data_pack_id', 'created_by_sm_memb_id'],
            [q(i), q(pid('publication', x['publication'])), q(x['requirement_type']), q(x['description']), q(x.get('due_date')), q(x.get('due_date_precision', 'day')), q(x['source_reference']), q(x['verification_status']), q(sup), q(pub_dt), q(pack_id), q(actor)], 'requirement_id', i)

    for x in pack['profiles']:
        i = pid('profile', x['profile_name'])
        ins('crypto_policy_profiles', ['profile_id', 'profile_name', 'description', 'planning_lead_time_months', 'require_validated_module', 'is_preloaded', 'data_pack_id', 'created_datetime', 'created_datetime_epoch', 'created_by_sm_memb_id'],
            [q(i), q(x['profile_name']), q(x['description'] + (' ' + x['notes'] if x.get('notes') else '')), q(x['planning_lead_time_months']), q(x['require_validated_module']), '1', q(pack_id), created], 'profile_id', i)
        out.append(f"INSERT INTO `crypto_policy_profiles_history` (`history_id`, `change_type`, `changed_datetime`, `changed_datetime_epoch`, `changed_by_sm_memb_id`, `profile_id`, `profile_name`, `description`, `planning_lead_time_months`, `require_validated_module`, `is_preloaded`, `data_pack_id`, `status`, `record_version`, `created_datetime`, `created_datetime_epoch`, `created_by_sm_memb_id`)\n"
                   f"  SELECT {q(pid('profile-history', x['profile_name'] + '|1'))}, 'insert', {created}, p.`profile_id`, p.`profile_name`, p.`description`, p.`planning_lead_time_months`, p.`require_validated_module`, p.`is_preloaded`, p.`data_pack_id`, p.`status`, p.`record_version`, p.`created_datetime`, p.`created_datetime_epoch`, p.`created_by_sm_memb_id`\n"
                   f"  FROM `crypto_policy_profiles` p WHERE p.`profile_id` = {q(i)} AND NOT EXISTS (SELECT 1 FROM `crypto_policy_profiles_history` h WHERE h.`profile_id` = {q(i)} AND h.`record_version` = 1);")
        for pub in x['publications']:
            pubid = pid('publication', pub)
            out.append(f"INSERT INTO `crypto_policy_profile_publications` (`profile_id`, `publication_id`, `created_datetime`, `created_by_sm_memb_id`)\n"
                       f"  SELECT {q(i)}, {q(pubid)}, {q(pub_dt)}, {q(actor)} FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM `crypto_policy_profile_publications` WHERE `profile_id` = {q(i)} AND `publication_id` = {q(pubid)});")
        sset = pack['algorithm_setting_sets'][x['algorithm_settings']]
        for enabled, names in ((1, sset['enabled']), (0, sset['disabled'])):
            for alg_name in names:
                alg = f"(SELECT `algorithm_id` FROM `crypto_algorithm_registry` WHERE `algorithm_name` = {q(alg_name)})"
                out.append(f"INSERT INTO `crypto_policy_profile_algorithm_settings` (`profile_id`, `algorithm_id`, `enabled`, `reason`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)\n"
                           f"  SELECT {q(i)}, {alg}, {enabled}, {q('Preloaded default (' + x['algorithm_settings'] + ')')}, {created} FROM DUAL\n"
                           f"  WHERE NOT EXISTS (SELECT 1 FROM `crypto_policy_profile_algorithm_settings` WHERE `profile_id` = {q(i)} AND `algorithm_id` = {alg});")
                hid = q(pid('setting-history', x['profile_name'] + '|' + alg_name + '|1'))
                out.append(f"INSERT INTO `crypto_policy_profile_algorithm_settings_history` (`history_id`, `change_type`, `changed_datetime`, `changed_datetime_epoch`, `changed_by_sm_memb_id`, `profile_id`, `algorithm_id`, `enabled`, `reason`, `record_version`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)\n"
                           f"  SELECT {hid}, 'insert', {created}, s.`profile_id`, s.`algorithm_id`, s.`enabled`, s.`reason`, s.`record_version`, s.`last_updated_datetime`, s.`last_updated_datetime_epoch`, s.`last_updated_by_sm_memb_id`\n"
                           f"  FROM `crypto_policy_profile_algorithm_settings` s WHERE s.`profile_id` = {q(i)} AND s.`algorithm_id` = {alg}\n"
                           f"  AND NOT EXISTS (SELECT 1 FROM `crypto_policy_profile_algorithm_settings_history` h WHERE h.`profile_id` = {q(i)} AND h.`algorithm_id` = {alg} AND h.`record_version` = 1);")
        for purpose, alg_name in sset.get('defaults', {}).items():
            alg = f"(SELECT `algorithm_id` FROM `crypto_algorithm_registry` WHERE `algorithm_name` = {q(alg_name)})"
            out.append(f"INSERT INTO `crypto_policy_profile_defaults` (`profile_id`, `purpose`, `algorithm_id`, `reason`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)\n"
                       f"  SELECT {q(i)}, {q(purpose)}, {alg}, {q('Preloaded default (' + x['algorithm_settings'] + ')')}, {created} FROM DUAL\n"
                       f"  WHERE NOT EXISTS (SELECT 1 FROM `crypto_policy_profile_defaults` WHERE `profile_id` = {q(i)} AND `purpose` = {q(purpose)});")
            hid = q(pid('default-history', x['profile_name'] + '|' + purpose + '|1'))
            out.append(f"INSERT INTO `crypto_policy_profile_defaults_history` (`history_id`, `change_type`, `changed_datetime`, `changed_datetime_epoch`, `changed_by_sm_memb_id`, `profile_id`, `purpose`, `algorithm_id`, `reason`, `record_version`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)\n"
                       f"  SELECT {hid}, 'insert', {created}, d.`profile_id`, d.`purpose`, d.`algorithm_id`, d.`reason`, d.`record_version`, d.`last_updated_datetime`, d.`last_updated_datetime_epoch`, d.`last_updated_by_sm_memb_id`\n"
                       f"  FROM `crypto_policy_profile_defaults` d WHERE d.`profile_id` = {q(i)} AND d.`purpose` = {q(purpose)}\n"
                       f"  AND NOT EXISTS (SELECT 1 FROM `crypto_policy_profile_defaults_history` h WHERE h.`profile_id` = {q(i)} AND h.`purpose` = {q(purpose)} AND h.`record_version` = 1);")
    for rv in pack.get('setting_revisions', []):
        alg = f"(SELECT `algorithm_id` FROM `crypto_algorithm_registry` WHERE `algorithm_name` = {q(rv['algorithm_name'])})"
        reason = f"Preloaded default revised in {rv['revised_in']} ({rv['algorithm_setting_set']}): {rv['reason']}"
        for x in pack['profiles']:
            if x['algorithm_settings'] != rv['algorithm_setting_set']:
                continue
            i = pid('profile', x['profile_name'])
            out.append(f"-- Revision {rv['revised_in']}: {x['profile_name']} {rv['algorithm_name']} -> {'enabled' if rv['to_enabled'] else 'disabled'} (only if never changed by the organization)")
            out.append(f"UPDATE `crypto_policy_profile_algorithm_settings` SET `enabled` = {q(rv['to_enabled'])}, `reason` = {q(reason)}, `record_version` = `record_version` + 1,\n"
                       f"  `last_updated_datetime` = {q(pub_dt)}, `last_updated_datetime_epoch` = {epoch}, `last_updated_by_sm_memb_id` = {q(actor)}\n"
                       f"  WHERE `profile_id` = {q(i)} AND `algorithm_id` = {alg} AND `enabled` = {q(rv['from_enabled'])} AND `reason` LIKE 'Preloaded default%';")
            hid = q(pid('setting-history', x['profile_name'] + '|' + rv['algorithm_name'] + '|rev|' + rv['revised_in']))
            out.append(f"INSERT INTO `crypto_policy_profile_algorithm_settings_history` (`history_id`, `change_type`, `changed_datetime`, `changed_datetime_epoch`, `changed_by_sm_memb_id`, `profile_id`, `algorithm_id`, `enabled`, `reason`, `record_version`, `last_updated_datetime`, `last_updated_datetime_epoch`, `last_updated_by_sm_memb_id`)\n"
                       f"  SELECT {hid}, 'update', {created}, s.`profile_id`, s.`algorithm_id`, s.`enabled`, s.`reason`, s.`record_version`, s.`last_updated_datetime`, s.`last_updated_datetime_epoch`, s.`last_updated_by_sm_memb_id`\n"
                       f"  FROM `crypto_policy_profile_algorithm_settings` s WHERE s.`profile_id` = {q(i)} AND s.`algorithm_id` = {alg} AND s.`reason` = {q(reason)}\n"
                       f"  AND NOT EXISTS (SELECT 1 FROM `crypto_policy_profile_algorithm_settings_history` h WHERE h.`profile_id` = {q(i)} AND h.`algorithm_id` = {alg} AND h.`record_version` = s.`record_version`);")
    out.append("COMMIT;")
    sys.stdout.write('\n'.join(out) + '\n')

if __name__ == '__main__':
    main()
