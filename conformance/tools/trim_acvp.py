"""Trim NIST ACVP vectors to the parameter sets and interfaces in this specification's registry.

Source: https://github.com/usnistgov/ACVP-Server, gen-val/json-files/<mode>/internalProjection.json
(prompts and expected results combined). Groups are selected by parameter set and interface; tests
and all values are copied unchanged.

Usage:
    python conformance/tools/trim_acvp.py <directory with the downloaded files> <source commit>
The directory holds one file per mode, named <mode>.json (for example, ML-KEM-keyGen-FIPS203.json).
"""
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MLKEM = {'ML-KEM-768', 'ML-KEM-1024'}
MLDSA = {'ML-DSA-65', 'ML-DSA-87'}
SLHDSA = {'SLH-DSA-SHA2-128s', 'SLH-DSA-SHA2-192s', 'SLH-DSA-SHA2-256s'}


def external_pure(g):
    return g.get('signatureInterface') == 'external' and g.get('preHash') == 'pure'


# mode -> (output name, group filter)
SELECT = {
    'ML-KEM-keyGen-FIPS203': ('ml-kem-keygen', lambda g: g['parameterSet'] in MLKEM),
    'ML-KEM-encapDecap-FIPS203': ('ml-kem-encapdecap', lambda g: g['parameterSet'] in MLKEM),
    'ML-DSA-keyGen-FIPS204': ('ml-dsa-keygen', lambda g: g['parameterSet'] in MLDSA),
    'ML-DSA-sigGen-FIPS204': ('ml-dsa-siggen', lambda g: g['parameterSet'] in MLDSA and external_pure(g)),
    'ML-DSA-sigVer-FIPS204': ('ml-dsa-sigver', lambda g: g['parameterSet'] in MLDSA and external_pure(g)),
    'SLH-DSA-keyGen-FIPS205': ('slh-dsa-keygen', lambda g: g['parameterSet'] in SLHDSA),
    'SLH-DSA-sigVer-FIPS205': ('slh-dsa-sigver', lambda g: g['parameterSet'] in SLHDSA and external_pure(g)),
}


def main():
    src_dir, commit = sys.argv[1], sys.argv[2]
    out_dir = os.path.join(ROOT, 'vectors', 'external', 'acvp')
    os.makedirs(out_dir, exist_ok=True)
    for mode, (name, keep) in SELECT.items():
        with open(os.path.join(src_dir, mode + '.json'), encoding='utf-8') as f:
            data = json.load(f)
        groups = [g for g in data['testGroups'] if keep(g)]
        if not groups:
            sys.exit(f'{mode}: no groups selected')
        out = {
            'source': {
                'repository': 'https://github.com/usnistgov/ACVP-Server',
                'path': f'gen-val/json-files/{mode}/internalProjection.json',
                'commit': commit,
            },
            **{k: v for k, v in data.items() if k != 'testGroups'},
            'testGroups': groups,
        }
        path = os.path.join(out_dir, name + '.json')
        with open(path, 'w', encoding='utf-8', newline='\n') as f:
            json.dump(out, f, indent=1)
            f.write('\n')
        tests = sum(len(g['tests']) for g in groups)
        print(f'{name}: {len(groups)} groups, {tests} tests, {os.path.getsize(path)} bytes')


if __name__ == '__main__':
    main()
