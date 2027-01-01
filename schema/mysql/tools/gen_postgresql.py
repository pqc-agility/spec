"""Generate the PostgreSQL variant of the reference schema from schema/mysql.

Usage: python schema/mysql/tools/gen_postgresql.py schema/mysql schema/postgresql

The MySQL files are the single source; the PostgreSQL files must not be edited by hand (CI
regenerates them and fails on any difference). Mapping (PostgreSQL 19; see
schema/postgresql/README.md):

* MySQL databases become schemas of one PostgreSQL database; USE becomes SET search_path.
* char(36) identifiers become native uuid (the format checks become redundant and are dropped).
* ascii_bin text becomes COLLATE "C"; other text uses the ICU collation pqca_ci
  (case- and accent-insensitive, like utf8mb4_0900_ai_ci).
* enum(...) becomes text with a CHECK; unsigned integers become the next wider type with a
  CHECK (>= 0); datetime(6) becomes timestamp(6) (UTC by convention); json becomes jsonb.
* UNIQUE keys that include org_id are NULLS NOT DISTINCT (application-scope keys, org_id NULL,
  are unique too—enforced in application logic on MySQL).
* KEY becomes CREATE INDEX; COMMENT becomes COMMENT ON; <=> becomes IS NOT DISTINCT FROM;
  REGEXP_LIKE(col, p, 'c') becomes col ~ p; booleans compared with 0/1 use false/true.
* Seed INSERTs: 0/1 for boolean columns become false/true; JSON_ARRAY(...) becomes a jsonb literal;
  UTC_TIMESTAMP(6) becomes CURRENT_TIMESTAMP AT TIME ZONE 'UTC'.
* Roles and grants: CREATE ROLE without IF NOT EXISTS (wrapped), schema USAGE grants, and
  GRANT ... ON ALL TABLES IN SCHEMA for database-wide grants.
"""
import json
import os
import re
import sys

src, dst = sys.argv[1], sys.argv[2]
os.makedirs(dst, exist_ok=True)

COLUMN = re.compile(r'^\s*`(?P<name>[a-z0-9_]+)`\s+(?P<type>enum\((?:[^()]|\([^()]*\))*\)|[a-z]+(?:\([0-9, ]+\))?(?:\s+UNSIGNED)?)(?P<rest>.*?),?\s*$')
COMMENT = re.compile(r"\s*COMMENT\s+'((?:[^']|'')*)'")

tables = {}          # table -> {'bool': set(), 'uuid': set(), 'schema': str}
index_names = set()  # PostgreSQL index names are unique per schema


def q(name):
    return '"' + name + '"'


def strip_ticks(s):
    return re.sub(r'`([A-Za-z0-9_]+)`', r'"\1"', s)


def convert_expr(expr, table):
    info = tables.get(table, {'bool': set(), 'uuid': set()})

    def regexp(m):
        col, pattern = m.group(1), m.group(2)
        if col in info['uuid']:
            return 'TRUE'  # native uuid enforces the format
        return f'("{col}" ~ {pattern})'
    expr = re.sub(r"REGEXP_LIKE\(`([a-z0-9_]+)`, ('(?:[^']|'')*'), 'c'\)", regexp, expr)
    expr = expr.replace('<=>', 'IS NOT DISTINCT FROM')
    expr = strip_ticks(expr)
    for col in info['bool']:
        expr = re.sub(rf'"{col}"\s*=\s*1\b', f'"{col}" = TRUE', expr)
        expr = re.sub(rf'"{col}"\s*=\s*0\b', f'"{col}" = FALSE', expr)
        expr = re.sub(rf'"{col}"\s*<>\s*0\b', f'"{col}" <> FALSE', expr)
    return expr


def always_true(check):
    """A CHECK whose conditions all became TRUE (uuid format checks on native uuid columns)."""
    inner = re.fullmatch(r'CHECK \((.*)\)', check.strip())
    if not inner:
        return False
    expr = inner.group(1)
    while True:
        simpler = re.sub(r'\("[a-z0-9_]+" IS NULL OR TRUE\)', 'TRUE', expr)
        simpler = re.sub(r'^"[a-z0-9_]+" IS NULL OR TRUE$', 'TRUE', simpler)
        simpler = re.sub(r'\bTRUE AND TRUE\b', 'TRUE', simpler)
        simpler = re.sub(r'^\(TRUE\)$', 'TRUE', simpler)
        if simpler == expr:
            return expr == 'TRUE'
        expr = simpler


def column_sql(table, m, info, comments, schema):
    name, typ, rest = m.group('name'), m.group('type'), m.group('rest')
    cm = COMMENT.search(rest)
    if cm:
        comments.append((f'{schema}.{q(table)}.{q(name)}' if False else f'{q(schema)}.{q(table)}.{q(name)}', cm.group(1)))
        rest = COMMENT.sub('', rest)
    ascii_bin = 'CHARACTER SET ascii COLLATE ascii_bin' in rest
    rest = rest.replace('CHARACTER SET ascii COLLATE ascii_bin', '')
    checks = []
    t = typ.lower()
    collate = ''
    if t == 'char(36)':
        pg = 'uuid'
        info['uuid'].add(name)
    elif t.startswith('enum('):
        values = typ[typ.index('(') + 1:-1]
        pg = 'text'
        checks.append(f'CHECK ({q(name)} IN ({values}))')
        collate = ' COLLATE "C"'
    elif t.startswith(('varchar', 'char')) or t in ('text', 'mediumtext'):
        pg = 'text' if t in ('text', 'mediumtext') else typ
        collate = ' COLLATE "C"' if ascii_bin else ' COLLATE pqca_ci'
    elif t == 'json':
        pg = 'jsonb'
    elif t == 'boolean':
        pg = 'boolean'
        info['bool'].add(name)
    elif t == 'datetime(6)':
        pg = 'timestamp(6)'
    elif t == 'date':
        pg = 'date'
    elif t.endswith('unsigned'):
        base = t.split()[0]
        pg = {'tinyint': 'smallint', 'smallint': 'integer', 'int': 'bigint', 'bigint': 'bigint'}[base]
        checks.append(f'CHECK ({q(name)} >= 0)')
    elif t in ('tinyint', 'smallint'):
        pg = 'smallint'
    elif t == 'int':
        pg = 'integer'
    elif t == 'bigint':
        pg = 'bigint'
    else:
        raise SystemExit(f'{table}.{name}: unmapped type {typ}')
    rest = re.sub(r'\s+', ' ', rest).strip()
    rest = strip_ticks(rest)  # a column CHECK names its column
    if pg == 'boolean':
        rest = rest.replace('DEFAULT 1', 'DEFAULT TRUE').replace('DEFAULT 0', 'DEFAULT FALSE')
    parts = [q(name), pg + collate] + ([rest] if rest else []) + checks
    return '  ' + ' '.join(parts)


def unique_name(name, table):
    if name in index_names:
        name = f'{table}_{name}'
    index_names.add(name)
    return name


def paren_balance(s):
    depth, in_str = 0, False
    for c in s:
        if c == "'":
            in_str = not in_str
        elif not in_str:
            depth += (c == '(') - (c == ')')
    return depth


def group_items(lines):
    """Joins the lines of one table item (column, key, or constraint) that spans several lines."""
    items, cur, depth = [], '', 0
    for line in lines:
        if not cur and line.strip().startswith('--'):
            items.append(line)
            continue
        cur = (cur + ' ' + line.strip()) if cur else line
        depth += paren_balance(line)
        if depth == 0:
            items.append(cur)
            cur = ''
    if cur:
        items.append(cur)
    return items


def convert_table(block, schema, out):
    lines = block.split('\n')
    head = lines[0]
    table = re.match(r'CREATE TABLE `([a-z0-9_]+)` \(', head).group(1)
    info = tables.setdefault(table, {'bool': set(), 'uuid': set(), 'schema': schema})
    body, indexes, comments = [], [], []
    tail = lines[-1]
    for line in group_items(lines[1:-1]):
        s = line.strip().rstrip(',')
        if not s:
            continue
        if s.startswith('PRIMARY KEY'):
            body.append('  ' + strip_ticks(s))
        elif s.startswith('UNIQUE KEY'):
            m = re.match(r'UNIQUE KEY `([a-z0-9_]+)` \((.*)\)$', s)
            cols = strip_ticks(m.group(2))
            nnd = ' NULLS NOT DISTINCT' if '"org_id"' in cols else ''
            body.append(f'  CONSTRAINT {q(unique_name(m.group(1), table))} UNIQUE{nnd} ({cols})')
        elif s.startswith('KEY'):
            m = re.match(r'KEY `([a-z0-9_]+)` \((.*)\)$', s)
            indexes.append(f'CREATE INDEX {q(unique_name(m.group(1), table))} ON {q(schema)}.{q(table)} ({strip_ticks(m.group(2))});')
        elif s.startswith('CONSTRAINT'):
            m = re.match(r'CONSTRAINT `([a-z0-9_]+)` (.*)$', s)
            expr = convert_expr(m.group(2), table)
            if always_true(expr):
                continue  # only id formats, which the native uuid type already enforces
            body.append(f'  CONSTRAINT {q(m.group(1))} {expr}')
        elif s.startswith('--'):
            body.append('  ' + s)
        else:
            m = COLUMN.match(line)
            if not m:
                raise SystemExit(f'{table}: cannot parse {line!r}')
            body.append(column_sql(table, m, info, comments, schema))
    # Commas between items, not after comments.
    items = []
    for i, b in enumerate(body):
        last = all(x.strip().startswith('--') for x in body[i + 1:])
        items.append(b if b.strip().startswith('--') or last else b + ',')
    out.append(f'CREATE TABLE {q(table)} (\n' + '\n'.join(items) + '\n);')
    tc = re.search(r"COMMENT='((?:[^']|'')*)'", tail)
    if tc:
        out.append(f"COMMENT ON TABLE {q(schema)}.{q(table)} IS '{tc.group(1)}';")
    out.extend(indexes)
    for target, text in comments:
        out.append(f"COMMENT ON COLUMN {target} IS '{text}';")


def split_values(s):
    """Splits a VALUES list into rows of raw value strings."""
    rows, row, cur, depth, i, in_str = [], [], '', 0, 0, False
    while i < len(s):
        c = s[i]
        if in_str:
            cur += c
            if c == "'":
                if i + 1 < len(s) and s[i + 1] == "'":
                    cur += "'"
                    i += 1
                else:
                    in_str = False
        elif c == "'":
            in_str, cur = True, cur + c
        elif c == '(':
            depth += 1
            if depth > 1:
                cur += c
        elif c == ')':
            depth -= 1
            if depth == 0:
                row.append(cur.strip())
                rows.append(row)
                row, cur = [], ''
            else:
                cur += c
        elif c == ',' and depth == 1:
            row.append(cur.strip())
            cur = ''
        elif depth >= 1:
            cur += c
        i += 1
    return rows


def convert_value(v, column, info):
    if v == 'UTC_TIMESTAMP(6)':
        return "(CURRENT_TIMESTAMP AT TIME ZONE 'UTC')"
    if column in info['bool'] and v in ('0', '1'):
        return 'TRUE' if v == '1' else 'FALSE'
    m = re.match(r'JSON_ARRAY\((.*)\)$', v, re.S)
    if m:
        items = [x.strip().strip("'") for x in m.group(1).split(',')] if m.group(1).strip() else []
        return "'" + json.dumps(items, separators=(',', ':')).replace("'", "''") + "'::jsonb"
    return v


def convert_insert(stmt):
    m = re.match(r'INSERT INTO `([a-z0-9_]+)`\s*\((.*?)\)\s*VALUES\s*(.*);\s*$', stmt, re.S)
    if not m:
        raise SystemExit(f'cannot parse INSERT: {stmt[:80]!r}')
    table = m.group(1)
    cols = [c.strip().strip('`') for c in m.group(2).split(',')]
    info = tables[table]
    # Comment lines between rows (outside string literals) are dropped before splitting.
    values = '\n'.join(l for l in m.group(3).split('\n') if not l.strip().startswith('--'))
    rows = split_values(values)
    out_rows = []
    for r in rows:
        if len(r) != len(cols):
            raise SystemExit(f'{table}: {len(r)} values for {len(cols)} columns')
        out_rows.append('  (' + ', '.join(convert_value(v, c, info) for v, c in zip(r, cols)) + ')')
    return (f'INSERT INTO {q(table)} (' + ', '.join(q(c) for c in cols) + ') VALUES\n'
            + ',\n'.join(out_rows) + ';')


ROLE_GRANT = re.compile(r"GRANT (.+?) ON `([a-z0-9_]+)`\.(`([a-z0-9_]+)`|\*) TO '([a-z_]+)';")


def convert_grants(text):
    out, usage = [], set()
    for line in text.split('\n'):
        s = line.strip()
        m = re.match(r"CREATE ROLE IF NOT EXISTS (.*);", s)
        if m:
            for role in [r.strip().strip("'") for r in m.group(1).split(',')]:
                out.append(f"DO $$ BEGIN CREATE ROLE {role} NOLOGIN; EXCEPTION WHEN duplicate_object THEN NULL; END $$;")
            continue
        m = ROLE_GRANT.match(s)
        if m:
            privs, schema, _, table, role = m.groups()
            privs = privs.replace('`', '"')  # column lists, as in UPDATE (`a`, `b`)
            if (schema, role) not in usage:
                usage.add((schema, role))
                out.append(f'GRANT USAGE ON SCHEMA {q(schema)} TO {role};')
            target = f'ALL TABLES IN SCHEMA {q(schema)}' if table is None else f'{q(schema)}.{q(table)}'
            out.append(f'GRANT {privs} ON {target} TO {role};')
            continue
        out.append(line)
    return '\n'.join(out)


def convert_file(name, text):
    out = [f'-- PostgreSQL 19 variant of schema/mysql/{name}, generated by schema/mysql/tools/gen_postgresql.py.',
           '-- Do not edit; change the MySQL file and regenerate.']
    if name.startswith('09'):
        out.append(convert_grants(text))
        return '\n'.join(out) + '\n'
    if name.startswith('01'):
        out.append("-- Case- and accent-insensitive text, like MySQL's utf8mb4_0900_ai_ci.")
        out.append("DO $$ BEGIN CREATE COLLATION public.pqca_ci (provider = icu, locale = 'und-u-ks-level1', deterministic = false); "
                   "EXCEPTION WHEN duplicate_object THEN NULL; END $$;")
    schema = None
    i, lines = 0, text.split('\n')
    while i < len(lines):
        line = lines[i]
        s = line.strip()
        if s.startswith('CREATE DATABASE'):
            schema = re.search(r'`([a-z0-9_]+)`', s).group(1)
            while not lines[i].rstrip().endswith(';'):
                i += 1
            out.append(f'CREATE SCHEMA IF NOT EXISTS {q(schema)};')
        elif s.startswith('USE '):
            schema = re.search(r'`([a-z0-9_]+)`', s).group(1)
            out.append(f'SET search_path TO {q(schema)}, public;')
        elif s.startswith('CREATE TABLE'):
            j = i
            while not lines[j].startswith(')'):
                j += 1
            while not lines[j].rstrip().endswith(';'):
                j += 1
            convert_table('\n'.join(lines[i:j + 1]), schema, out)
            i = j
        elif s.startswith('CREATE VIEW'):
            j = i
            while not lines[j].rstrip().endswith(';'):
                j += 1
            out.append(strip_ticks('\n'.join(lines[i:j + 1])))
            i = j
        elif s.startswith('INSERT INTO'):
            j = i
            while not lines[j].rstrip().endswith(';'):
                j += 1
            out.append(convert_insert('\n'.join(lines[i:j + 1])))
            i = j
        elif s.startswith('--') or not s:
            out.append(line)
        else:
            raise SystemExit(f'{name}: unhandled statement {s[:80]!r}')
        i += 1
    return '\n'.join(out) + '\n'


for name in sorted(os.listdir(src)):
    if not (name.endswith('.sql') and name[:2].isdigit()):
        continue
    text = open(os.path.join(src, name), encoding='utf-8').read()
    with open(os.path.join(dst, name), 'w', encoding='utf-8', newline='\n') as f:
        f.write(convert_file(name, text))
print(f'PostgreSQL schema written to {dst}')
