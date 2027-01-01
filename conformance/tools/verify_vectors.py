"""Verify the conformance vectors independently of the generator.

Usage: python conformance/tools/verify_vectors.py [repository-root]

This is a second, separate implementation of the canonical encoding and of every vector
operation; it shares no code with generate_vectors.py. It also checks that the values printed
in Appendix B of the blueprint match the vectors, and, when the `jsonschema` package is
installed, validates the wire-envelope cases against the published JSON Schema.
Exit status 0 means every check passed.
"""
import base64, hashlib, hmac, json, os, re, sys

ROOT = sys.argv[1] if len(sys.argv) > 1 else '.'
VEC = os.path.join(ROOT, 'conformance', 'vectors')
SPEC = os.path.join(ROOT, 'docs', 'pqc_cryptographic_agility_architecture_blueprint_v8_2.md')
failures, passes = [], 0

def check(name, cond, detail=''):
    global passes
    if cond:
        passes += 1
    else:
        failures.append(f'{name}: {detail}')

def field_bytes(f):
    kind = f['type']
    if kind == 'absent':
        return b''
    if kind == 'utf8':
        return f['value'].encode('utf-8')
    if kind == 'uuid':
        v = f['value']
        assert re.fullmatch(r'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}', v), v
        return v.encode('ascii')
    if kind == 'uint32':
        return int(f['value']).to_bytes(4, 'big')
    if kind == 'uint64':
        return int(f['value']).to_bytes(8, 'big')
    if kind == 'hex':
        return bytes.fromhex(f['value'])
    raise ValueError(kind)

def encode(fields):
    return b''.join(len(b).to_bytes(4, 'big') + b for b in (field_bytes(f) for f in fields))

# ----------------------------------------------------------------------------- canonical
canon = json.load(open(os.path.join(VEC, 'canonical-v1.json'), encoding='utf-8'))
keys = {k: bytes.fromhex(v) for k, v in canon['keys'].items()}
for v in canon['vectors']:
    vid, op, exp = v['id'], v['operation'], v.get('expected', {})
    if op == 'canonical_mac':
        c = encode(v['fields'])
        check(vid + ' canonical', c.hex() == exp['canonical_hex'] and len(c) == exp['canonical_length'])
        m = hmac.new(keys[v['mac']['key']], c, hashlib.sha512).digest()
        check(vid + ' mac', m.hex() == exp['mac_hex'])
        if 'mac_base64' in exp:
            check(vid + ' mac base64', base64.b64encode(m).decode() == exp['mac_base64'])
    elif op == 'canonical_distinct':
        ca, cb = encode(v['fields_a']), encode(v['fields_b'])
        naive = lambda fs: b''.join(field_bytes(f) for f in fs)
        check(vid + ' naive collides', naive(v['fields_a']) == naive(v['fields_b']))
        check(vid + ' canonical distinct', ca != cb and ca.hex() == exp['canonical_hex_a'] and cb.hex() == exp['canonical_hex_b'])
    elif op == 'hkdf_sha256':
        info = encode(v['info_fields'])
        salt = bytes.fromhex(v['salt_hex']) or bytes(32)
        prk = hmac.new(salt, bytes.fromhex(v['ikm_hex']), hashlib.sha256).digest()
        okm, t, i = b'', b'', 1
        while len(okm) < v['length']:
            t = hmac.new(prk, t + info + bytes([i]), hashlib.sha256).digest(); okm += t; i += 1
        check(vid + ' info', len(info) == exp['info_length'] and hashlib.sha256(info).hexdigest() == exp['info_sha256'])
        check(vid + ' prk', prk.hex() == exp['prk_hex'])
        check(vid + ' okm', okm[:v['length']].hex() == exp['okm_hex'])
    elif op == 'file_object_v1':
        header = encode(v['header_fields'])
        file_id = next(f['value'] for f in v['header_fields'] if f['name'] == 'file_id')
        chunks = [bytes.fromhex(c) for c in v['chunk_ciphertexts_hex']]
        n = len(chunks)
        hashes = [hashlib.sha512(encode([{'type': 'utf8', 'value': 'FILE_CHUNK:v1'}, {'type': 'uuid', 'value': file_id},
                                         {'type': 'uint64', 'value': i}, {'type': 'hex', 'value': '01' if i == n - 1 else '00'},
                                         {'type': 'hex', 'value': c.hex()}])).digest() for i, c in enumerate(chunks)]
        signed = encode([{'type': 'utf8', 'value': 'FILE:v1'}, {'type': 'uuid', 'value': file_id},
                         {'type': 'hex', 'value': hashlib.sha512(header).hexdigest()}, {'type': 'uint64', 'value': n},
                         {'type': 'uint64', 'value': v['total_plaintext_length']},
                         {'type': 'hex', 'value': hashlib.sha512(b''.join(hashes)).hexdigest()}])
        fds = hmac.new(keys[v['mac']['key']], signed, hashlib.sha512).digest()
        footer = encode([{'type': 'utf8', 'value': 'FILE_FOOTER:v1'}, {'type': 'uint64', 'value': n}, {'type': 'uint64', 'value': v['total_plaintext_length']}]
                        + [{'type': 'hex', 'value': h.hex()} for h in hashes] + [{'type': 'hex', 'value': fds.hex()}])
        obj = b'PQCF' + len(header).to_bytes(4, 'big') + header + b''.join(chunks) + footer + len(footer).to_bytes(8, 'big')
        check(vid + ' header', header.hex() == exp['header_hex'] and hashlib.sha512(header).hexdigest() == exp['header_sha512'])
        check(vid + ' chunk hashes', [h.hex() for h in hashes] == exp['chunk_hashes_hex'])
        check(vid + ' signed input', hashlib.sha512(signed).hexdigest() == exp['signed_input_sha512'])
        check(vid + ' file_ds', fds.hex() == exp['file_ds_hex'])
        check(vid + ' object', len(footer) == exp['footer_length'] and len(obj) == exp['object_length'] and hashlib.sha256(obj).hexdigest() == exp['object_sha256'])
    elif op == 'jcs_details_v1':
        # Independent check: json.dumps with sorted keys, then reorder members by UTF-16 code units.
        def jcs_canon(x):
            if isinstance(x, dict):
                return '{' + ','.join(json.dumps(k, ensure_ascii=False) + ':' + jcs_canon(x[k]) for k in sorted(x, key=lambda k: [ord(u) for u in k.encode('utf-16-be').decode('latin-1')])) + '}'
            if isinstance(x, list):
                return '[' + ','.join(jcs_canon(i) for i in x) + ']'
            if isinstance(x, float):
                raise ValueError('float')
            return json.dumps(x, ensure_ascii=False)
        for i, c in enumerate(v['cases']):
            check(f'{vid} case {i}', jcs_canon(json.loads(c['input'])) == c['canonical'])
        for i, bad in enumerate(v['invalid']):
            try:
                jcs_canon(json.loads(bad))
                check(f'{vid} invalid {i} rejected', False)
            except ValueError:
                check(f'{vid} invalid {i} rejected', True)
    elif op == 'subject_key_commitment_v1':
        ni = encode(v['nonce_fields'])
        digest = hashlib.sha256(ni).hexdigest()
        check(vid + ' nonce', ni.hex() == exp['nonce_input_hex'] and digest == exp['nonce_input_sha256'] and exp['nonce_hex'] == digest[:32])
        # The AES-256-CTR commitment itself needs AES (not in the standard library): the Rust
        # provider tests recompute it with three providers.
        check(vid + ' commitment length', len(bytes.fromhex(exp['commitment_hex'])) == 32)
    elif op == 'audit_checkpoint_v1':
        check(vid + ' tag', field_bytes(v['fields'][0]) == b'AUDIT_CHECKPOINT:v1')
        c = encode(v['fields'])
        check(vid + ' canonical', c.hex() == exp['canonical_hex'] and len(c) == exp['canonical_length']
              and hashlib.sha256(c).hexdigest() == exp['canonical_sha256'])
    elif op in ('audit_chain_v1', 'erasure_chain_v1'):
        # Both chains: row_hash = SHA-256(prev_row_hash || canonical event), from 32 zero bytes.
        tag = {'audit_chain_v1': 'AUDIT_EVENT:v1', 'erasure_chain_v1': 'ERASURE_EVENT:v1'}[op]
        prev = bytes(32)
        for i, e in enumerate(v['events']):
            check(f'{vid} event {i} tag', field_bytes(e['fields'][0]) == tag.encode())
            check(f'{vid} event {i} prev', prev.hex() == e['expected']['prev_row_hash'])
            row = hashlib.sha256(prev + encode(e['fields'])).digest()
            check(f'{vid} event {i} row_hash', row.hex() == e['expected']['row_hash'])
            prev = row
    else:
        failures.append(f'{vid}: unknown operation {op}')

# Appendix B must print the same values as the vectors
spec = open(SPEC, encoding='utf-8').read()
byid = {v['id']: v for v in canon['vectors']}
for vid, key in [('db-field-001', 'mac_hex'), ('blind-index-001', 'mac_hex'), ('blind-index-001', 'mac_base64'), ('wire-001', 'mac_hex'),
                 ('log-field-001', 'mac_hex'), ('kem-dek-001', 'okm_hex'), ('kem-dek-001', 'prk_hex'), ('file-001', 'file_ds_hex'),
                 ('file-001', 'object_sha256'), ('file-001', 'header_sha512')]:
    check(f'Appendix B shows {vid}.{key}', byid[vid]['expected'][key] in spec)
for vid in ('db-field-001', 'blind-index-001', 'wire-001', 'log-field-001'):
    blocks = re.findall(r'```text\n(.*?)```', spec, re.S)
    check(f'Appendix B prints {vid} canonical bytes', any(''.join(b.split()) == byid[vid]['expected']['canonical_hex'] for b in blocks))

# ----------------------------------------------------------------------------- identifiers
ids = json.load(open(os.path.join(VEC, 'identifiers-v1.json'), encoding='utf-8'))
def normalize_uuid(s):
    return s.lower() if re.fullmatch(r'[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}', s) else None
for c in ids['uuid_normalization']['cases']:
    check('uuid: ' + c['description'], normalize_uuid(c['input']) == c['expected'])
def pk_parts(cols):
    out = []
    for col in cols:
        if col['type'] == 'uuid':
            out.append(normalize_uuid(col['value']))
        elif col['type'] == 'integer':
            out.append(str(int(col['value'])))
        else:
            out.append(col['value'])
    return out
for c in ids['record_pk']['cases']:
    parts = pk_parts(c['columns'])
    stored = parts[0] if len(parts) == 1 else json.dumps(parts, separators=(',', ':'))
    check('record_pk: ' + c['description'], parts == c['expected']['parts'] and stored == c['expected']['sidecar_record_pk'])
def uuid_v7_layout(ms, counter, random_hex):
    # Byte-wise construction, independent of the generator's integer arithmetic.
    b = bytearray(ms.to_bytes(6, 'big'))
    rand_a = counter >> 14
    b += bytes([0x70 | (rand_a >> 8), rand_a & 0xFF])
    low = counter & 0x3FFF
    b += bytes([0x80 | (low >> 8), low & 0xFF])
    b += bytes.fromhex(random_hex)
    h = b.hex()
    return f'{h[0:8]}-{h[8:12]}-{h[12:16]}-{h[16:20]}-{h[20:32]}'
layout = ids['uuid_v7_layout']['cases']
for c in layout:
    got = uuid_v7_layout(c['unix_ms'], c['counter'], c['random_hex'])
    check('uuid_v7_layout: ' + c['description'], got == c['expected'] and got[14] == '7' and got[19] in '89ab')
same_ms = sorted((c for c in layout if c['unix_ms'] == 0x0190F1A27B3C and c['random_hex'] == '000000000000'), key=lambda c: c['counter'])
check('uuid_v7_layout: identifiers increase with the counter', [c['expected'] for c in same_ms] == sorted(c['expected'] for c in same_ms))
for c in ids['key_label']['cases']:
    ok = bool(re.fullmatch(r'[a-z0-9][a-z0-9._:-]*', c['input'])) and len(c['input'].encode()) <= 200
    check(f"key_label {c['input'][:40]!r} ({len(c['input'])} bytes)", ok == c['valid'])

# ----------------------------------------------------------------------------- adapter scenarios
adapters = json.load(open(os.path.join(ROOT, 'conformance', 'adapters', 'adapter-scenarios-v1.json'), encoding='utf-8'))
scen = adapters['scenarios']
ids_seen = [s['id'] for s in scen]
check('adapter scenarios: identifiers unique', len(ids_seen) == len(set(ids_seen)))
check('adapter scenarios: identifier form', all(re.fullmatch(r'[A-Z]{2}-\d{2}', i) for i in ids_seen))
check('adapter scenarios: known levels', all(s['level'] in adapters['levels'] for s in scen))
check('adapter scenarios: port scenarios name their port', all(s.get('port', '').startswith('I') for s in scen if s['level'] == 'port'))
check('adapter scenarios: store scenarios list MySQL evidence', all(s.get('mysql_evidence') for s in scen if s['level'] == 'store'))
check('adapter scenarios: store scenarios list PostgreSQL evidence', all(s.get('postgresql_evidence') for s in scen if s['level'] == 'store'))
check('adapter scenarios: every scenario states a requirement and references', all(s['requirement'] and s['refs'] for s in scen))

# ----------------------------------------------------------------------------- wire envelopes
wire = json.load(open(os.path.join(VEC, 'wire-envelope-v1.json'), encoding='utf-8'))
try:
    import jsonschema
    schema = json.load(open(os.path.join(ROOT, wire['json_schema']), encoding='utf-8'))
    validator = jsonschema.Draft202012Validator(schema)
    for c in wire['cases']:
        check('wire: ' + c['description'], (not list(validator.iter_errors(c['envelope']))) == c['valid'])
except ImportError:
    print('note: jsonschema not installed; wire-envelope schema cases skipped')
valid = next(c for c in wire['cases'] if c['valid'])
sig = base64.b64decode(valid['envelope']['signature'])
check('wire: valid envelope signature equals wire-001 MAC', sig.hex() == byid[valid['signed_input_vector']]['expected']['mac_hex'])

# ----------------------------------------------------------------------------- policy resolution
pol = json.load(open(os.path.join(VEC, 'policy-resolution-v1.json'), encoding='utf-8'))
pack = json.load(open(os.path.join(ROOT, pol['pack']['path']), encoding='utf-8'))
check('policy vectors name the pack they were generated from', pack['pack_version'] == pol['pack']['version'] and pol['pack']['path'].endswith(pack['pack_version'] + '/pack.json'))
order = ['approved', 'acceptable', 'approved_hybrid_only', 'legacy_use', 'deprecated', 'disallowed']
def key_of(r):
    return '|'.join([r['publication'], r['algorithm_name'], r['effective_from']]) + ('' if r.get('revision', 1) == 1 else f"|r{r['revision']}")
gone = {r['supersedes'] for r in pack['algorithm_rules'] if 'supersedes' in r}
live = [r for r in pack['algorithm_rules'] if key_of(r) not in gone]
prof = {p['profile_name']: p for p in pack['profiles']}
for c in pol['algorithm_cases']:
    p = prof[c['profile']]
    found = {}
    for pub in p['publications']:
        applicable = [r for r in live if r['publication'] == pub and r['algorithm_name'] == c['algorithm'] and r['effective_from'] <= c['date']]
        if applicable:
            latest = max(applicable, key=lambda r: r['effective_from'])
            found[pub] = {'status': latest['rule_status'], 'recommendation': latest.get('recommendation', 'none')}
    effective = None
    for s in (v['status'] for v in found.values()):
        if effective is None or order.index(s) > order.index(effective):
            effective = s
    sset = pack['algorithm_setting_sets'][p['algorithm_settings']]
    got = {'publication_rules': found, 'effective_status': effective, 'enabled_for_new_keys': c['algorithm'] in sset['enabled'],
           'default_for_purposes': [k for k, v in sset.get('defaults', {}).items() if v == c['algorithm']]}
    check(f"policy: {c['profile']} {c['algorithm']} {c['date']}", got == c['expected'], f'{got} != {c["expected"]}')
for c in pol['milestone_cases']:
    ms = [m for m in pack['milestones'] if m['publication'] in prof[c['profile']]['publications'] and m['milestone_type'] == c['milestone_type']]
    first = min(ms, key=lambda m: m['due_date']) if ms else None
    got = None if first is None else {'key': first['key'], 'publication': first['publication'], 'due_date': first['due_date']}
    check(f"milestone: {c['profile']} {c['milestone_type']}", got == c['expected_earliest'], f'{got}')

print(f'{passes} checks passed, {len(failures)} failed')
for f in failures:
    print('FAILED', f)
sys.exit(1 if failures else 0)
