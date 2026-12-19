"""Trim the RFC 10073 test vectors to the algorithms in this specification's registry.

Source: https://github.com/lamps-wg/draft-composite-sigs, file src/testvectors.json (Appendix E of
draft-ietf-lamps-pq-composite-sigs, published as RFC 10073). Certificates (x5c) and PKCS #8 forms
are dropped; every other value is copied unchanged.

Usage:
    python conformance/tools/trim_rfc10073.py <path to testvectors.json> <source commit>
"""
import json
import os
import sys

KEEP = [
    'id-ML-DSA-65',
    'id-ML-DSA-87',
    'id-MLDSA65-Ed25519-SHA512',
    'id-MLDSA87-ECDSA-P384-SHA512',
    'id-MLDSA87-Ed448-SHAKE256',
]
FIELDS = ['tcId', 'pk', 'sk', 's', 'sWithContext']

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def main():
    src, commit = sys.argv[1], sys.argv[2]
    with open(src, encoding='utf-8') as f:
        data = json.load(f)
    tests = {t['tcId']: t for t in data['tests']}
    missing = [k for k in KEEP if k not in tests]
    if missing:
        sys.exit(f'missing test cases: {missing}')
    out = {
        'description': 'RFC 10073 (Composite ML-DSA) test vectors for the algorithms in the registry. '
                       'Values are Base64, copied unchanged; x5c and sk_pkcs8 are omitted.',
        'source': {
            'repository': 'https://github.com/lamps-wg/draft-composite-sigs',
            'path': 'src/testvectors.json',
            'commit': commit,
        },
        'encoding': {
            'pk': 'ML-DSA public key || classical public key (Ed25519/Ed448 raw; ECDSA uncompressed SEC1 point)',
            'sk': 'ML-DSA seed (32 bytes) || classical private key (Ed25519/Ed448 raw seed; ECDSA DER ECPrivateKey '
                  'with namedCurve parameters and no publicKey)',
            's': 'Signature over m with an empty context',
            'sWithContext': 'Signature over m with context ctx',
        },
        'm': data['m'],
        'ctx': data['ctx'],
        'tests': [{k: tests[name][k] for k in FIELDS} for name in KEEP],
    }
    dst = os.path.join(ROOT, 'vectors', 'external', 'rfc10073', 'composite-sigs.json')
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    with open(dst, 'w', encoding='utf-8', newline='\n') as f:
        json.dump(out, f, indent=2)
        f.write('\n')
    print(f'wrote {len(out["tests"])} test cases to {dst}')


if __name__ == '__main__':
    main()
