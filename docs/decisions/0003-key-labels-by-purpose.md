# 0003. Key labels by purpose, never per column

* Status: accepted
* Decision date-time: 2026-12-27 (time not recorded)
* Documented date-time: 2027-01-01T03:50Z
* Decided by: the project author; drafted with AI assistance

## Situation

Applications protect many columns, files and log fields. Each protected value records which key
protects it. The question was how many keys to have and what decides them: a key per column, per
table, or per purpose. Changing a mode or an algorithm later must not change how values are
stored or the application's code.

## Options considered

### A. One key label per column
Pros: the finest isolation. Cons: hundreds of keys to rotate and audit; rotation jobs multiply;
no clear owner per key.

### B. One key for everything
Pros: simplest. Cons: no isolation; one compromise exposes all data; readers cannot be separated.

### C. Key labels by purpose (start with one per kind of store: `db.`, `files.`, `logs.`; split when readers, rules, rotation or mode differ)
Pros: few keys, each with a clear reason; splits follow real needs. Cons: teams must decide when
to split; documentation must explain it.

## Decision

Option C. Each field has three independent settings: who decrypts (the key version's mode and
algorithms), key scope (the field policy), and storage (the application's schema). Every value
stores only `org_id`, `key_label`, `key_version` (and `data_subject_id` in Mode C).

## Consequences

* Changing algorithms or mode is a new key version, not a schema or code change.
* Guides explain when to split a label.

## Where it is implemented

Blueprint Section 8.5; website guides "Adding policy" and "Choosing a mode".
