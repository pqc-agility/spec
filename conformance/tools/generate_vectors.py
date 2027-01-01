"""Generate the conformance vectors in conformance/vectors/ (Blueprint v8.2, Part II).

Usage: python conformance/tools/generate_vectors.py [repository-root]

Every vector is computed from first principles. Byte-format vectors reproduce Appendix B of
the blueprint exactly; conformance/tools/verify_vectors.py recomputes them independently and
cross-checks the values printed in Appendix B.
"""
import base64, datetime, hashlib, hmac, json, os, re, struct, sys

ROOT = sys.argv[1] if len(sys.argv) > 1 else '.'
OUT = os.path.join(ROOT, 'conformance', 'vectors')
FORMAT = 'pqca-conformance/v1'

# ----------------------------------------------------------------------------- encoding
def encode_value(f):
    t, v = f['type'], f.get('value')
    if t == 'absent':
        return b''
    if t in ('utf8', 'uuid'):
        return v.encode('utf-8')
    if t == 'uint32':
        return struct.pack('>I', v)
    if t == 'uint64':
        return struct.pack('>Q', int(v))
    if t == 'hex':
        return bytes.fromhex(v)
    raise ValueError(t)

def canonical(fields):
    out = b''
    for f in fields:
        b = encode_value(f)
        out += struct.pack('>I', len(b)) + b
    return out

def F(name, type_, value=None):
    d = {'name': name, 'type': type_}
    if type_ != 'absent':
        d['value'] = value
    return d

def write(name, doc):
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, name), 'w', encoding='utf-8', newline='\n') as fh:
        json.dump(doc, fh, ensure_ascii=False, indent=2)
        fh.write('\n')

KEYS = {
    'ds_key': bytes(range(0x20, 0x60)).hex(),   # 64-byte test HMAC key for *_ds (Appendix B.1)
    'bi_key': bytes(range(0x60, 0xA0)).hex(),   # 64-byte test HMAC key for *_bi (Appendix B.1)
}
ORG = '0190f1a2-7b3c-7d4e-8f50-123456789abc'
IV = bytes(range(16)).hex()
CT = '3f9a6c21d40b8e57a1c2f30e9d4b7a65e2'

def mac_vec(vid, domain, section, description, fields, key):
    c = canonical(fields)
    return {'id': vid, 'domain': domain, 'section': section, 'description': description,
            'operation': 'canonical_mac', 'fields': fields, 'mac': {'algorithm': 'HMAC-SHA512', 'key': key},
            'expected': {'canonical_length': len(c), 'canonical_hex': c.hex(),
                         'mac_hex': hmac.new(bytes.fromhex(KEYS[key]), c, hashlib.sha512).hexdigest()}}

# ----------------------------------------------------------------------------- canonical-v1.json
vectors = []

vectors.append(mac_vec('db-field-001', 'DB_FIELD:v1', '9.3; Appendix B.2', 'Database field signed input, Mode A, no row_version.', [
    F('domain_tag', 'utf8', 'DB_FIELD:v1'), F('org_id', 'uuid', ORG), F('key_label', 'utf8', 'customer-pii'),
    F('key_version', 'uint32', 3), F('table', 'utf8', 'customers'), F('column', 'utf8', 'email'),
    F('record_pk', 'uuid', '0190f1a2-7c00-7a11-9b22-0123456789ab'), F('row_version', 'absent'),
    F('kem_ciphertext', 'absent'), F('iv', 'hex', IV), F('ciphertext', 'hex', CT)], 'ds_key'))

vectors.append(mac_vec('db-field-subject-001', 'DB_FIELD_SUBJECT:v1', '9.2 (Mode C)', 'Mode C field signed input: DB_FIELD:v1 fields with data_subject_id and subject_key_id after org_id.', [
    F('domain_tag', 'utf8', 'DB_FIELD_SUBJECT:v1'), F('org_id', 'uuid', ORG), F('data_subject_id', 'uuid', '0190f1a2-8a00-7b11-9c22-0123456789ab'),
    F('subject_key_id', 'uuid', '0190f1a2-8b00-7c11-8d22-0123456789ab'),
    F('key_label', 'utf8', 'patient-pii'), F('key_version', 'uint32', 1), F('table', 'utf8', 'patients'), F('column', 'utf8', 'date_of_birth'),
    F('record_pk', 'uuid', '0190f1a2-7c00-7a11-9b22-0123456789ab'), F('row_version', 'absent'),
    F('kem_ciphertext', 'absent'), F('iv', 'hex', IV), F('ciphertext', 'hex', CT)], 'ds_key'))

# Subject key commitment (Mode C, DB_FIELD_SUBJECT:v2). The commitment is 32 zero bytes encrypted
# under the subject key with the field cipher and a nonce from SHA-256 over the nonce fields. The
# standard library has no AES, so the AES-256-CTR output is a constant here, computed with
# `openssl enc -aes-256-ctr -K <subject key> -iv <nonce>` over 32 zero bytes (OpenSSL 3.0.20); the
# Rust provider tests recompute it with each provider (aws-lc-rs, RustCrypto, OpenSSL).
SUBJECT_KEY = bytes(range(0xC0, 0xE0)).hex()
COMMIT_FIELDS = [F('domain_tag', 'utf8', 'PQCA-SUBJECT-KEY-COMMIT:v1'), F('data_subject_id', 'uuid', '0190f1a2-8a00-7b11-9c22-0123456789ab'),
                 F('subject_key_id', 'uuid', '0190f1a2-8b00-7c11-8d22-0123456789ab')]
COMMIT_NONCE_INPUT = canonical(COMMIT_FIELDS)
COMMITMENT = 'c937a8a7c0b77eca75dc0d545671ec21864b98fd6c44c5f2d7217fd61afd40f0'

vectors.append(mac_vec('db-field-subject-002', 'DB_FIELD_SUBJECT:v2', '9.2 (Mode C)', 'Mode C field signed input with the subject key commitment: DB_FIELD_SUBJECT:v1 fields with key_commitment after subject_key_id (commitment from subject-key-commit-001). The stored value is key_commitment || iv || ciphertext.', [
    F('domain_tag', 'utf8', 'DB_FIELD_SUBJECT:v2'), F('org_id', 'uuid', ORG), F('data_subject_id', 'uuid', '0190f1a2-8a00-7b11-9c22-0123456789ab'),
    F('subject_key_id', 'uuid', '0190f1a2-8b00-7c11-8d22-0123456789ab'), F('key_commitment', 'hex', COMMITMENT),
    F('key_label', 'utf8', 'patient-pii'), F('key_version', 'uint32', 1), F('table', 'utf8', 'patients'), F('column', 'utf8', 'date_of_birth'),
    F('record_pk', 'uuid', '0190f1a2-7c00-7a11-9b22-0123456789ab'), F('row_version', 'absent'),
    F('kem_ciphertext', 'absent'), F('iv', 'hex', IV), F('ciphertext', 'hex', CT)], 'ds_key'))

vectors.append({'id': 'subject-key-commit-001', 'domain': 'PQCA-SUBJECT-KEY-COMMIT:v1', 'section': '9.2 (Mode C)',
    'description': 'Subject key commitment: nonce = the first iv_len(cipher) bytes of SHA-256 over the canonical nonce fields; commitment = 32 zero bytes encrypted under the subject key with the field cipher and that nonce (AES-256-CTR: the first 32 keystream bytes). Fixed test key.',
    'operation': 'subject_key_commitment_v1', 'cipher': 'AES-256-CTR', 'subject_key_hex': SUBJECT_KEY, 'nonce_fields': COMMIT_FIELDS,
    'expected': {'nonce_input_hex': COMMIT_NONCE_INPUT.hex(), 'nonce_input_sha256': hashlib.sha256(COMMIT_NONCE_INPUT).hexdigest(),
                 'nonce_hex': hashlib.sha256(COMMIT_NONCE_INPUT).hexdigest()[:32], 'commitment_hex': COMMITMENT}})

vectors.append(mac_vec('db-field-002', 'DB_FIELD:v1', '9.3', 'Database field signed input with row_version and an application-scope key (org_id absent).', [
    F('domain_tag', 'utf8', 'DB_FIELD:v1'), F('org_id', 'absent'), F('key_label', 'utf8', 'customer-pii'),
    F('key_version', 'uint32', 4), F('table', 'utf8', 'customers'), F('column', 'utf8', 'email'),
    F('record_pk', 'uuid', '0190f1a2-7c00-7a11-9b22-0123456789ab'), F('row_version', 'uint32', 7),
    F('kem_ciphertext', 'absent'), F('iv', 'hex', IV), F('ciphertext', 'hex', CT)], 'ds_key'))

vectors.append(mac_vec('db-field-003', 'DB_FIELD:v1', '9.1; 9.3', 'Brownfield composite primary key: one field per key column in declared order.', [
    F('domain_tag', 'utf8', 'DB_FIELD:v1'), F('org_id', 'uuid', ORG), F('key_label', 'utf8', 'orders-pii'),
    F('key_version', 'uint32', 1), F('table', 'utf8', 'order_lines'), F('column', 'utf8', 'delivery_address'),
    F('record_pk_part_1', 'utf8', '1001'), F('record_pk_part_2', 'utf8', '2'), F('row_version', 'absent'),
    F('kem_ciphertext', 'absent'), F('iv', 'hex', IV), F('ciphertext', 'hex', CT)], 'ds_key'))

vectors.append(mac_vec('blind-index-001', 'BLIND_INDEX:v1', '9.3; Appendix B.3', 'Blind-index input after normalization ("  Alice@Example.COM " -> "alice@example.com", NFC, trim, lowercase).', [
    F('domain_tag', 'utf8', 'BLIND_INDEX:v1'), F('org_id', 'uuid', ORG), F('key_label', 'utf8', 'customer-pii'),
    F('key_version', 'uint32', 3), F('table', 'utf8', 'customers'), F('column', 'utf8', 'email'),
    F('normalized_plaintext', 'utf8', 'alice@example.com')], 'bi_key'))
vectors[-1]['expected']['mac_base64'] = base64.b64encode(bytes.fromhex(vectors[-1]['expected']['mac_hex'])).decode()

vectors.append(mac_vec('blind-index-compound-001', 'BLIND_INDEX_COMPOUND:v1', '9.3', 'Compound blind index over (branch_code, status), both normalized with nfc_trim_lower.', [
    F('domain_tag', 'utf8', 'BLIND_INDEX_COMPOUND:v1'), F('org_id', 'uuid', ORG), F('key_label', 'utf8', 'customer-pii'),
    F('key_version', 'uint32', 3), F('table', 'utf8', 'customers'), F('part_count', 'uint32', 2),
    F('column_1', 'utf8', 'branch_code'), F('value_1', 'utf8', 'blr-01'),
    F('column_2', 'utf8', 'status'), F('value_2', 'utf8', 'active')], 'bi_key'))

vectors.append(mac_vec('wire-001', 'WIRE:v1', '9.5; Appendix B.5', 'Webhook envelope signed input, Mode A.', [
    F('domain_tag', 'utf8', 'WIRE:v1'), F('channel', 'utf8', 'webhook'), F('sender_org_id', 'uuid', ORG),
    F('receiver_org_id', 'uuid', '0190f1a2-7e00-7c44-9d55-0123456789ab'), F('signer_key_label', 'utf8', 'acme-webhook-sig'),
    F('signer_key_version', 'uint32', 2), F('recipient_key_label', 'utf8', 'acme-webhook-enc'), F('recipient_key_version', 'uint32', 5),
    F('message_id', 'uuid', '0190f1a2-7f00-7d66-ae77-0123456789ab'), F('endpoint', 'utf8', 'POST /hooks/payments'),
    F('session_id', 'absent'), F('stream_id', 'absent'), F('sequence', 'absent'), F('sent_datetime_epoch', 'uint64', '1765000000000000'),
    F('kem_ciphertext', 'absent'), F('iv', 'hex', IV), F('ciphertext', 'hex', CT)], 'ds_key'))

vectors.append(mac_vec('wire-002', 'WIRE:v1', '9.5', 'WebTransport stream message: session, stream, and sequence bound; uint64 values above 2^53.', [
    F('domain_tag', 'utf8', 'WIRE:v1'), F('channel', 'utf8', 'wt'), F('sender_org_id', 'uuid', ORG),
    F('receiver_org_id', 'uuid', '0190f1a2-7e00-7c44-9d55-0123456789ab'), F('signer_key_label', 'utf8', 'gateway-sig'),
    F('signer_key_version', 'uint32', 1), F('recipient_key_label', 'utf8', 'gateway-enc'), F('recipient_key_version', 'uint32', 1),
    F('message_id', 'absent'), F('endpoint', 'absent'), F('session_id', 'utf8', 'sess-7f3a'),
    F('stream_id', 'uint64', '9007199254740993'), F('sequence', 'uint64', '18446744073709551615'),
    F('sent_datetime_epoch', 'uint64', '1765000000123456'),
    F('kem_ciphertext', 'absent'), F('iv', 'hex', IV), F('ciphertext', 'hex', CT)], 'ds_key'))

vectors.append(mac_vec('log-field-001', 'LOG_FIELD:v1', '9.7; Appendix B.7', 'Sensitive log field signed input.', [
    F('domain_tag', 'utf8', 'LOG_FIELD:v1'), F('org_id', 'uuid', ORG), F('key_label', 'utf8', 'audit-log-pii'),
    F('key_version', 'uint32', 1), F('log_stream', 'utf8', 'payments-api'), F('field_name', 'utf8', 'customer_email'),
    F('log_event_id', 'uuid', '0190f1a2-8000-7e88-bf99-0123456789ab'), F('row_version', 'absent'),
    F('kem_ciphertext', 'absent'), F('iv', 'hex', IV), F('ciphertext', 'hex', CT)], 'ds_key'))

# Ambiguity demonstration: plain concatenation collides, canonical encoding does not.
a = [F('a', 'utf8', 'ab'), F('b', 'utf8', 'cde')]
b = [F('a', 'utf8', 'abc'), F('b', 'utf8', 'de')]
vectors.append({'id': 'ambiguity-001', 'domain': 'encoding', 'section': '9.1', 'operation': 'canonical_distinct',
                'description': 'Plain concatenation of "ab"+"cde" and "abc"+"de" is identical; the length-prefixed canonical encodings must differ.',
                'fields_a': a, 'fields_b': b,
                'expected': {'canonical_hex_a': canonical(a).hex(), 'canonical_hex_b': canonical(b).hex(), 'distinct': True}})

# KEM_DEK:v1 (HKDF-SHA-256), Appendix B.4
pk = bytes([0x11]) * 1184
info_fields = [F('domain_tag', 'utf8', 'KEM_DEK:v1'), F('org_id', 'uuid', ORG), F('key_label', 'utf8', 'customer-pii'),
               F('key_version', 'uint32', 3), F('kem_algorithm', 'utf8', 'ML-KEM-768'),
               F('recipient_public_key_sha256', 'hex', hashlib.sha256(pk).hexdigest()), F('kem_ciphertext', 'hex', (bytes([0x5A]) * 1088).hex())]
ikm = bytes(range(0xA0, 0xC0))
info = canonical(info_fields)
prk = hmac.new(b'\x00' * 32, ikm, hashlib.sha256).digest()
dek = hmac.new(prk, info + b'\x01', hashlib.sha256).digest()[:32]
vectors.append({'id': 'kem-dek-001', 'domain': 'KEM_DEK:v1', 'section': '9.2; Appendix B.4', 'operation': 'hkdf_sha256',
                'description': 'Data-key derivation from a fixed test shared secret (pure ML-KEM-768 inputs).',
                'ikm_hex': ikm.hex(), 'salt_hex': '', 'info_fields': info_fields, 'length': 32,
                'expected': {'info_length': len(info), 'info_sha256': hashlib.sha256(info).hexdigest(), 'prk_hex': prk.hex(), 'okm_hex': dek.hex()}})

# FILE:v1 object, Appendix B.6
fid = '0190f1a2-7d00-7b22-8c33-0123456789ab'
header_fields = [F('domain_tag', 'utf8', 'FILE_HEADER:v1'), F('file_id', 'uuid', fid), F('org_id', 'uuid', ORG),
                 F('key_label', 'utf8', 'documents'), F('key_version', 'uint32', 1), F('encryption_algorithm', 'utf8', 'AES-256-CTR'),
                 F('ds_algorithm', 'utf8', 'HMAC-SHA512'), F('chunk_size', 'uint32', 16), F('base_iv', 'hex', IV), F('kem_ciphertext', 'absent')]
chunks = [bytes(range(0x30, 0x40)).hex(), bytes(range(0x40, 0x45)).hex()]
hdr = canonical(header_fields)
hashes = [hashlib.sha512(canonical([F('domain_tag', 'utf8', 'FILE_CHUNK:v1'), F('file_id', 'uuid', fid), F('chunk_index', 'uint64', str(i)),
                                     F('is_final_chunk', 'hex', '01' if i == len(chunks) - 1 else '00'), F('chunk_ciphertext', 'hex', c)])).digest()
          for i, c in enumerate(chunks)]
sig_in = canonical([F('domain_tag', 'utf8', 'FILE:v1'), F('file_id', 'uuid', fid), F('header_sha512', 'hex', hashlib.sha512(hdr).hexdigest()),
                    F('chunk_count', 'uint64', str(len(chunks))), F('total_plaintext_length', 'uint64', '21'),
                    F('chunk_hashes_sha512', 'hex', hashlib.sha512(b''.join(hashes)).hexdigest())])
fds = hmac.new(bytes.fromhex(KEYS['ds_key']), sig_in, hashlib.sha512).digest()
footer = canonical([F('domain_tag', 'utf8', 'FILE_FOOTER:v1'), F('chunk_count', 'uint64', '2'), F('total_plaintext_length', 'uint64', '21')]
                   + [F(f'h_{i}', 'hex', h.hex()) for i, h in enumerate(hashes)] + [F('file_ds', 'hex', fds.hex())])
obj = b'PQCF' + struct.pack('>I', len(hdr)) + hdr + b''.join(bytes.fromhex(c) for c in chunks) + footer + struct.pack('>Q', len(footer))
vectors.append({'id': 'file-001', 'domain': 'FILE:v1', 'section': '9.4; Appendix B.6', 'operation': 'file_object_v1',
                'description': 'Two-chunk file object (opaque test ciphertext), HMAC-SHA512 file signature.',
                'header_fields': header_fields, 'chunk_ciphertexts_hex': chunks, 'total_plaintext_length': 21,
                'mac': {'algorithm': 'HMAC-SHA512', 'key': 'ds_key'},
                'expected': {'header_hex': hdr.hex(), 'header_sha512': hashlib.sha512(hdr).hexdigest(),
                             'chunk_hashes_hex': [h.hex() for h in hashes], 'signed_input_sha512': hashlib.sha512(sig_in).hexdigest(),
                             'file_ds_hex': fds.hex(), 'footer_length': len(footer), 'object_length': len(obj),
                             'object_sha256': hashlib.sha256(obj).hexdigest()}})

# AUDIT_EVENT:v1 hash chain (interfaces/contracts.md, Section 4.4)
def audit_fields(e):
    return [F('domain_tag', 'utf8', 'AUDIT_EVENT:v1'), F('audit_event_id', 'uuid', e['audit_event_id']), F('event_type', 'utf8', e['event_type']),
            F('org_id', 'absent') if e['org_id'] is None else F('org_id', 'uuid', e['org_id']),
            F('key_label', 'utf8', e['key_label']), F('key_version', 'uint32', e['key_version']),
            F('target_table', 'utf8', e['target_table']), F('target_id', 'uuid', e['target_id']),
            F('old_value', 'absent') if e['old_value'] is None else F('old_value', 'utf8', e['old_value']),
            F('new_value', 'utf8', e['new_value']),
            F('request_ref', 'utf8', e['request_ref']), F('details_json', 'utf8', e['details_json']),
            F('actor_sm_memb_id', 'uuid', e['actor']), F('event_datetime_epoch', 'uint64', e['epoch'])]
events = [
    {'audit_event_id': '0190f1a2-9000-7a01-8b02-0123456789ab', 'event_type': 'key_version_added', 'org_id': None, 'key_label': 'customer-pii',
     'key_version': 4, 'target_table': 'message_encryption_keys', 'target_id': '0190f1a2-9000-7a01-8b02-0000000000a4', 'old_value': None,
     'new_value': 'active', 'request_ref': 'CHG-2026-1201', 'details_json': '{"reason":"scheduled rotation"}',
     'actor': '0190f1a2-0000-7000-8000-000000000001', 'epoch': '1766016000000123'},
    {'audit_event_id': '0190f1a2-9000-7a02-8b03-0123456789ab', 'event_type': 'status_changed', 'org_id': None, 'key_label': 'customer-pii',
     'key_version': 3, 'target_table': 'message_encryption_keys', 'target_id': '0190f1a2-9000-7a01-8b02-0000000000a3', 'old_value': 'active',
     'new_value': 'verify_decrypt_only', 'request_ref': 'CHG-2026-1201', 'details_json': '{}',
     'actor': '0190f1a2-0000-7000-8000-000000000001', 'epoch': '1766016000500456'},
]
prev = b'\x00' * 32
chain = []
for e in events:
    fields = audit_fields(e)
    row = hashlib.sha256(prev + canonical(fields)).digest()
    chain.append({'fields': fields, 'expected': {'prev_row_hash': prev.hex(), 'row_hash': row.hex()}})
    prev = row
# RFC 8785 (JCS) for audit details: members sorted by UTF-16 code units, no whitespace, RFC 8785
# string escaping; numbers restricted to integers.
def jcs(v):
    if v is None:
        return 'null'
    if v is True:
        return 'true'
    if v is False:
        return 'false'
    if isinstance(v, int):
        return str(v)
    if isinstance(v, float):
        raise ValueError('details_json numbers must be integers')
    if isinstance(v, str):
        return json.dumps(v, ensure_ascii=False)
    if isinstance(v, list):
        return '[' + ','.join(jcs(x) for x in v) + ']'
    if isinstance(v, dict):
        return '{' + ','.join(json.dumps(k, ensure_ascii=False) + ':' + jcs(v[k]) for k in sorted(v, key=lambda k: k.encode('utf-16-be'))) + '}'
    raise TypeError(type(v))

jcs_cases = [
    '{ "reason" : "retire",  "correlation_id": "0190f1a2-9000-7a01-8b02-0123456789ab", "n": 42 }',
    '{"b":[1,{"z":true,"a":null}],"a":"line\\nbreak \\"q\\" \\\\ \\u0001 \\u007f \u00e9 \u20ac"}',
    '{"\uff01":"fullwidth","\U0001f600":"emoji","a":-9007199254740993}',
    '{}',
]
jcs_invalid = ['{"x":1.5}', '{"x":1e3}', 'not json']
vectors.append({'id': 'audit-details-jcs-001', 'domain': 'AUDIT_EVENT:v1', 'section': 'interfaces/contracts.md 4.4', 'operation': 'jcs_details_v1',
                'description': 'details_json canonical form (RFC 8785 JCS, integers only): members sorted by UTF-16 code units (U+1F600 sorts before U+FF01), no whitespace, RFC 8785 escaping. The stored text may differ; verifiers parse and canonicalize again.',
                'cases': [{'input': c, 'canonical': jcs(json.loads(c))} for c in jcs_cases],
                'invalid': jcs_invalid})

vectors.append({'id': 'audit-chain-002', 'domain': 'AUDIT_EVENT:v1', 'section': 'interfaces/contracts.md 4.4', 'operation': 'audit_chain_v1',
                'description': 'Two chained audit events (event_datetime_epoch in microseconds): row_hash = SHA-256(prev_row_hash || canonical event); the first prev_row_hash is 32 zero bytes.',
                'events': chain})

# ERASURE_EVENT:v1 hash chain of data_subject_erasure_events (interfaces/contracts.md, Section 4.4)
def erasure_fields(e):
    return [F('domain_tag', 'utf8', 'ERASURE_EVENT:v1'), F('erasure_event_id', 'uuid', e['erasure_event_id']),
            F('org_id', 'absent') if e['org_id'] is None else F('org_id', 'uuid', e['org_id']),
            F('data_subject_id', 'uuid', e['data_subject_id']),
            F('key_label', 'absent') if e['key_label'] is None else F('key_label', 'utf8', e['key_label']),
            F('legal_hold_id', 'absent') if e['legal_hold_id'] is None else F('legal_hold_id', 'uuid', e['legal_hold_id']),
            F('outcome', 'utf8', e['outcome']), F('request_ref', 'utf8', e['request_ref']),
            F('actor_sm_memb_id', 'uuid', e['actor']), F('event_datetime_epoch', 'uint64', e['epoch'])]
erasure_events = [
    {'erasure_event_id': '0190f1a2-9100-7a01-8b02-0123456789ab', 'org_id': '0190f1a2-0000-7000-8000-0000000000c1',
     'data_subject_id': '0190f1a2-0000-7000-8000-0000000000d1', 'key_label': None,
     'legal_hold_id': '0190f1a2-9100-7a00-8b01-0123456789ab', 'outcome': 'hold_placed',
     'request_ref': 'Litigation hold LH-12', 'actor': '0190f1a2-0000-7000-8000-000000000001', 'epoch': '1766016000000001'},
    {'erasure_event_id': '0190f1a2-9100-7a02-8b03-0123456789ab', 'org_id': '0190f1a2-0000-7000-8000-0000000000c1',
     'data_subject_id': '0190f1a2-0000-7000-8000-0000000000d1', 'key_label': None,
     'legal_hold_id': '0190f1a2-9100-7a00-8b01-0123456789ab', 'outcome': 'hold_released',
     'request_ref': 'LH-12', 'actor': '0190f1a2-0000-7000-8000-000000000001', 'epoch': '1766016000500250'},
    {'erasure_event_id': '0190f1a2-9100-7a03-8b04-0123456789ab', 'org_id': None,
     'data_subject_id': '0190f1a2-0000-7000-8000-0000000000d2', 'key_label': 'customer-pii',
     'legal_hold_id': None, 'outcome': 'executed',
     'request_ref': 'DSR-2026-0042', 'actor': '0190f1a2-0000-7000-8000-000000000002', 'epoch': '1766016001000999'},
]
prev = b'\x00' * 32
erasure_chain = []
for e in erasure_events:
    fields = erasure_fields(e)
    row = hashlib.sha256(prev + canonical(fields)).digest()
    erasure_chain.append({'fields': fields, 'expected': {'prev_row_hash': prev.hex(), 'row_hash': row.hex()}})
    prev = row
vectors.append({'id': 'erasure-chain-002', 'domain': 'ERASURE_EVENT:v1', 'section': 'interfaces/contracts.md 4.4', 'operation': 'erasure_chain_v1',
                'description': 'Three chained erasure events (event_datetime_epoch in microseconds; a hold placed and released, then an erasure without org_id): row_hash = SHA-256(prev_row_hash || canonical event); the first prev_row_hash is 32 zero bytes.',
                'events': erasure_chain})

AWS_SIGNER = 'arn:aws:kms:eu-west-2:111122223333:key/0190f1a2-aaaa-7bbb-8ccc-0123456789ab'

def checkpoint_vec(vid, description, checkpoint_id, count, last_hash, last_id,
                   chain_name='key_lifecycle_audit_log', created='1766016060000789', signer=AWS_SIGNER):
    fields = [F('domain_tag', 'utf8', 'AUDIT_CHECKPOINT:v1'), F('checkpoint_id', 'uuid', checkpoint_id),
              F('chain_name', 'utf8', chain_name), F('event_count', 'uint64', str(count)),
              F('last_row_hash', 'hex', last_hash),
              F('last_audit_event_id', 'uuid', last_id) if last_id else F('last_audit_event_id', 'absent'),
              F('created_datetime_epoch', 'uint64', created), F('signature_algorithm', 'utf8', 'ML-DSA-65'),
              F('signer_key_id', 'utf8', signer)]
    c = canonical(fields)
    return {'id': vid, 'domain': 'AUDIT_CHECKPOINT:v1', 'section': 'interfaces/contracts.md 4.5', 'operation': 'audit_checkpoint_v1',
            'description': description, 'fields': fields,
            'expected': {'canonical_length': len(c), 'canonical_hex': c.hex(), 'canonical_sha256': hashlib.sha256(c).hexdigest()}}

vectors.append(checkpoint_vec('audit-checkpoint-003', 'Signed input of a checkpoint after the two events of audit-chain-002 (ML-DSA-65 signs these bytes; signatures are randomized, so only the input is fixed).',
                              '0190f1a2-9100-7c01-8d02-0123456789ab', len(chain), chain[-1]['expected']['row_hash'], chain[-1]['fields'][1]['value']))
vectors.append(checkpoint_vec('audit-checkpoint-004', 'Signed input of a checkpoint of an empty chain: event_count 0, last_row_hash 32 zero bytes, last_audit_event_id zero-length.',
                              '0190f1a2-9100-7c01-8d02-0123456789ac', 0, '00' * 32, None))
vectors.append(checkpoint_vec('erasure-checkpoint-002', 'Signed input of a checkpoint of the erasure event chain after the three events of erasure-chain-002: chain_name data_subject_erasure_events, and last_audit_event_id carries the last erasure event\'s id (ML-DSA-65 signs these bytes; signatures are randomized, so only the input is fixed).',
                              '0190f1a2-9100-7c01-8d02-0123456789ad', len(erasure_chain), erasure_chain[-1]['expected']['row_hash'],
                              erasure_chain[-1]['fields'][1]['value'], chain_name='data_subject_erasure_events',
                              created='1766016120000321', signer='transit/erasure-audit:v1'))

write('canonical-v1.json', {'format': FORMAT, 'suite': 'canonical', 'spec': 'Blueprint v8.2, Section 9.1 and Appendix B',
                            'field_types': {'utf8': 'UTF-8 bytes', 'uuid': 'lowercase 36-character string as UTF-8 bytes',
                                            'uint32': '4-byte big-endian', 'uint64': '8-byte big-endian (value given as a decimal string)',
                                            'hex': 'raw bytes given in hex', 'absent': 'zero-length field'},
                            'encoding': 'Each field is uint32_be(byte_length) || bytes; fields are concatenated in the listed order.',
                            'keys': KEYS, 'vectors': vectors})

# ----------------------------------------------------------------------------- identifiers-v1.json
uuid_cases = [
    ('lowercase canonical', '0190f1a2-7b3c-7d4e-8f50-123456789abc', '0190f1a2-7b3c-7d4e-8f50-123456789abc'),
    ('uppercase is lowercased', '0190F1A2-7B3C-7D4E-8F50-123456789ABC', '0190f1a2-7b3c-7d4e-8f50-123456789abc'),
    ('mixed case is lowercased', '0190f1A2-7b3C-7D4e-8f50-123456789AbC', '0190f1a2-7b3c-7d4e-8f50-123456789abc'),
    ('UUIDv8 accepted', '019b2ec1-a000-8937-92e4-4818453ee196', '019b2ec1-a000-8937-92e4-4818453ee196'),
    ('braces rejected', '{0190f1a2-7b3c-7d4e-8f50-123456789abc}', None),
    ('URN prefix rejected', 'urn:uuid:0190f1a2-7b3c-7d4e-8f50-123456789abc', None),
    ('missing hyphens rejected', '0190f1a27b3c7d4e8f50123456789abc', None),
    ('non-hex character rejected', '0190f1a2-7b3c-7d4e-8f50-123456789abg', None),
    ('wrong length rejected', '0190f1a2-7b3c-7d4e-8f50-123456789ab', None),
    ('surrounding whitespace rejected', ' 0190f1a2-7b3c-7d4e-8f50-123456789abc', None),
]
pk_cases = [
    {'description': 'UUID primary key', 'columns': [{'type': 'uuid', 'value': '0190F1A2-7C00-7A11-9B22-0123456789AB'}],
     'expected': {'parts': ['0190f1a2-7c00-7a11-9b22-0123456789ab'], 'sidecar_record_pk': '0190f1a2-7c00-7a11-9b22-0123456789ab'}},
    {'description': 'Integer primary key', 'columns': [{'type': 'integer', 'value': '1001'}], 'expected': {'parts': ['1001'], 'sidecar_record_pk': '1001'}},
    {'description': 'Integer with leading zeros in its source text', 'columns': [{'type': 'integer', 'value': '0007'}], 'expected': {'parts': ['7'], 'sidecar_record_pk': '7'}},
    {'description': 'Negative integer', 'columns': [{'type': 'integer', 'value': '-42'}], 'expected': {'parts': ['-42'], 'sidecar_record_pk': '-42'}},
    {'description': 'Composite key in declared key-column order', 'columns': [{'type': 'integer', 'value': '1001'}, {'type': 'integer', 'value': '2'}],
     'expected': {'parts': ['1001', '2'], 'sidecar_record_pk': '["1001","2"]'}},
    {'description': 'Composite key with a string part', 'columns': [{'type': 'integer', 'value': '1001'}, {'type': 'string', 'value': 'IN-KA'}],
     'expected': {'parts': ['1001', 'IN-KA'], 'sidecar_record_pk': '["1001","IN-KA"]'}},
]
label_cases = [('customer-pii', True), ('app-logs.v2', True), ('tenant:acme:documents', True), ('Customer-PII', False),
               ('customer pii', False), ('-leading-hyphen', False), ('kunde-ä', False), ('', False),
               ('a' * 200, True), ('a' * 201, False)]
def uuid_v7_counter(ms, counter, random_hex):
    value = (ms << 80) | (0x7 << 76) | ((counter >> 14) << 64) | (0b10 << 62) | ((counter & 0x3FFF) << 48) | int(random_hex, 16)
    h = f'{value:032x}'
    return f'{h[0:8]}-{h[8:12]}-{h[12:16]}-{h[16:20]}-{h[20:32]}'
layout_cases = [
    ('counter zero', 0x0190F1A27B3C, 0x0000000, '000000000000'),
    ('counter one', 0x0190F1A27B3C, 0x0000001, '000000000000'),
    ('lower 14 counter bits full', 0x0190F1A27B3C, 0x0003FFF, '000000000000'),
    ('first bit of rand_a', 0x0190F1A27B3C, 0x0004000, '000000000000'),
    ('largest counter (2^26 - 1)', 0x0190F1A27B3C, 0x3FFFFFF, '000000000000'),
    ('random bits all ones', 0x0190F1A27B3C, 0x1234567, 'ffffffffffff'),
    ('largest 48-bit timestamp', 0xFFFFFFFFFFFF, 0x0ABCDEF, '0123456789ab'),
]
write('identifiers-v1.json', {'format': FORMAT, 'suite': 'identifiers', 'spec': 'Blueprint v8.2, Sections 8.1 and 9.1; schema/mysql README',
    'uuid_v7_layout': {'rule': 'Monotonic UUIDv7 (RFC 9562 Section 6.2, Method 1): unix_ts_ms (48 bits) | version 7 (4) | counter >> 14 (12, rand_a) | variant 0b10 (2) | counter & 0x3FFF (14) | random (48). The counter is below 2^26.',
                       'cases': [{'description': d, 'unix_ms': ms, 'counter': c, 'random_hex': r, 'expected': uuid_v7_counter(ms, c, r)} for d, ms, c, r in layout_cases]},
    'uuid_normalization': {'rule': 'Accept the 36-character hyphenated form in any case; emit lowercase. Reject every other form.',
                           'cases': [{'description': d, 'input': i, 'expected': e} for d, i, e in uuid_cases]},
    'record_pk': {'rule': 'UUID: lowercase string. Integer: decimal string without leading zeros. Composite: one part per key column in declared order; sidecar storage is a JSON array of the parts without whitespace.',
                  'cases': pk_cases},
    'key_label': {'rule': "Must match ^[a-z0-9][a-z0-9._:-]*$ (lowercase ASCII), at most 200 bytes.",
                  'cases': [{'input': i, 'valid': v} for i, v in label_cases]}})

# ----------------------------------------------------------------------------- wire-envelope-v1.json
env = {'v': 'WIRE:v1', 'channel': 'webhook', 'sender_org_id': ORG, 'receiver_org_id': '0190f1a2-7e00-7c44-9d55-0123456789ab',
       'signer_key_label': 'acme-webhook-sig', 'signer_key_version': 2, 'recipient_key_label': 'acme-webhook-enc', 'recipient_key_version': 5,
       'message_id': '0190f1a2-7f00-7d66-ae77-0123456789ab', 'endpoint': 'POST /hooks/payments', 'session_id': None, 'stream_id': None,
       'sequence': None, 'sent_datetime_epoch': '1765000000000000', 'kem_ciphertext': None, 'iv': base64.b64encode(bytes.fromhex(IV)).decode(),
       'ciphertext': base64.b64encode(bytes.fromhex(CT)).decode(),
       'signature': base64.b64encode(bytes.fromhex(next(v for v in vectors if v['id'] == 'wire-001')['expected']['mac_hex'])).decode()}
def variant(desc, **changes):
    e = dict(env); e.update(changes)
    return {'description': desc, 'envelope': {k: v for k, v in e.items() if v is not ...}, 'valid': False}
wire_cases = [{'description': 'Appendix B.5 envelope', 'envelope': env, 'valid': True, 'signed_input_vector': 'wire-001'},
              variant('uint64 sent as a JSON number', sent_datetime_epoch=1765000000000000),
              variant('unknown field', extra='x'),
              variant('unknown version', v='WIRE:v2'),
              variant('webhook without endpoint', endpoint=None),
              variant('uppercase UUID', sender_org_id=ORG.upper()),
              variant('WebSocket message without sequence', channel='ws', session_id='s1', sequence=None),
              variant('WebTransport message without stream_id', channel='wt', session_id='s1', sequence='1', stream_id=None),
              variant('missing signature', signature=...),
              variant('endpoint without method', endpoint='/hooks/payments')]
write('wire-envelope-v1.json', {'format': FORMAT, 'suite': 'wire-envelope', 'spec': 'Blueprint v8.2, Section 9.5',
                                'json_schema': 'interfaces/schemas/wire-envelope-v1.schema.json', 'cases': wire_cases})

# ----------------------------------------------------------------------------- policy-resolution-v1.json
pack_path = os.path.join(ROOT, 'policy-packs', 'core', '2026.12.4', 'pack.json')
pack = json.load(open(pack_path, encoding='utf-8'))
ORDER = ['approved', 'acceptable', 'approved_hybrid_only', 'legacy_use', 'deprecated', 'disallowed']
def rule_key(r):
    rev = r.get('revision', 1)
    return f"{r['publication']}|{r['algorithm_name']}|{r['effective_from']}" + (f'|r{rev}' if rev > 1 else '')
superseded = {r['supersedes'] for r in pack['algorithm_rules'] if r.get('supersedes')}
current = [r for r in pack['algorithm_rules'] if rule_key(r) not in superseded]
profiles = {p['profile_name']: p for p in pack['profiles']}
def resolve(profile, alg, date):
    p = profiles[profile]
    per_pub = {}
    for pub in p['publications']:
        rs = sorted([r for r in current if r['publication'] == pub and r['algorithm_name'] == alg and r['effective_from'] <= date],
                    key=lambda r: r['effective_from'])
        if rs:
            per_pub[pub] = {'status': rs[-1]['rule_status'], 'recommendation': rs[-1].get('recommendation', 'none')}
    effective = max((v['status'] for v in per_pub.values()), key=ORDER.index) if per_pub else None
    sset = pack['algorithm_setting_sets'][p['algorithm_settings']]
    defaults = [k for k, v in sset.get('defaults', {}).items() if v == alg]
    return {'publication_rules': per_pub, 'effective_status': effective, 'enabled_for_new_keys': alg in sset['enabled'],
            'default_for_purposes': defaults}
cases = [(pr, alg, d) for pr, alg, d in [
    ('NIST_FIPS', 'ML-KEM-768', '2026-12-18'), ('NIST_FIPS', 'ML-KEM-1024', '2026-12-18'), ('NIST_FIPS', 'Ed25519', '2027-06-30'),
    ('NIST_FIPS', 'Ed25519', '2031-01-01'), ('NIST_FIPS', 'Ed25519', '2036-01-01'), ('NIST_FIPS', 'RSA-4096', '2030-12-31'),
    ('NIST_FIPS', 'X25519MLKEM768', '2040-01-01'), ('NIST_FIPS', 'XCHACHA20', '2026-12-18'), ('EU_BSI_HYBRID', 'ML-KEM-768', '2026-12-18'),
    ('EU_BSI_HYBRID', 'X25519MLKEM768', '2026-12-18'), ('EU_BSI_HYBRID', 'MLDSA65-Ed25519-SHA512', '2026-12-18'), ('RBI', 'ML-DSA-65', '2026-12-18')]]
# Security categories (Blueprint Section 7.6; NIST IR 8547 Tables 1-8), read from the registry seed.
seed = open(os.path.join(ROOT, 'schema', 'mysql', '05_seed_algorithm_registry.sql'), encoding='utf-8').read()
registry = [(m[0], m[1], None if m[2] == 'NULL' else int(m[2])) for m in re.findall(
    r"^\('[0-9a-f-]{36}','([A-Za-z0-9-]+)','([a-z_]+)','[a-z_]+','[^']*','[^']*',(NULL|[1-5]),", seed, re.M)]
FLOORED = ('cipher', 'kem', 'signature', 'key_wrap')
def meets(alg_type, cat, floor):
    return alg_type not in FLOORED or cat is None or cat >= floor
def earliest(profile, mtype):
    ms = [m for m in pack['milestones'] if m['publication'] in profiles[profile]['publications'] and m['milestone_type'] == mtype]
    m = min(ms, key=lambda m: m['due_date']) if ms else None
    return None if m is None else {'key': m['key'], 'publication': m['publication'], 'due_date': m['due_date']}
write('policy-resolution-v1.json', {'format': FORMAT, 'suite': 'policy-resolution', 'spec': 'Blueprint v8.2, Sections 7.3 and 7.4',
    'pack': {'name': pack['pack_name'], 'version': pack['pack_version'], 'path': os.path.relpath(pack_path, ROOT).replace(os.sep, '/')},
    'rules': {'rule_over_time': 'For each followed publication, the non-superseded rule with the latest effective_from on or before the date.',
              'strictest_wins': 'The effective status is the most restrictive across followed publications that address the algorithm, in the order ' + ' < '.join(ORDER) + '.',
              'not_addressed': 'If no followed publication addresses the algorithm, effective_status is null.'},
    'algorithm_cases': [{'profile': pr, 'algorithm': alg, 'date': d, 'expected': resolve(pr, alg, d)} for pr, alg, d in cases],
    'milestone_cases': [{'profile': pr, 'milestone_type': t, 'expected_earliest': earliest(pr, t)} for pr, t in [
        ('NIST_FIPS', 'key_establishment_migrated'), ('NIST_FIPS', 'signatures_migrated'), ('RBI', 'migration_completed'),
        ('EU_BSI_HYBRID', 'migration_completed'), ('SG_CSA_MAS', 'migration_completed'), ('UK_NCSC', 'migration_plan')]],
    'security_category_rule': 'A profile minimum_security_category applies to algorithm types ' + ', '.join(FLOORED) + '; an algorithm of those types with a category below the minimum cannot be used for a new key version. Algorithms without a category (classical, MAC, KDF) and hashes are not subject to it.',
    'profile_minimums': {p['profile_name']: p['minimum_security_category'] for p in pack['profiles']},
    'security_category_cases': [{'algorithm': n, 'algorithm_type': t, 'nist_security_category': c,
                                 'meets_minimum': {str(f): meets(t, c, f) for f in (1, 3, 5)}} for n, t, c in registry]})
print('vectors written to', OUT)
