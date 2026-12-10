#!/usr/bin/env python3
"""Apply a dreaming proposal's changes to a memory folder, according to the chosen mode.

Usage: dreaming-apply.py <proposal.md> <memory-dir> <mode> <backup-dir>
  mode review        → applies nothing (everything stays for review)
  mode intermediate  → applies only NEW memories (action «create») based on what the user
                       said or decided; corrections, deletions, merges and Claude's
                       recommendations stay for review
  mode automatic     → applies every change
Before writing anything it copies <memory-dir> into <backup-dir> and writes a SHA-256
manifest there (MANIFEST.sha256). It appends to the proposal what was applied and what is
still pending. The proposal must end with a ```json dreaming-changes [...]``` block
(produced by dreaming-nightly.sh).
"""
import hashlib, json, os, re, shutil, sys

prop, mem, mode, backup = sys.argv[1:5]
text = open(prop, encoding='utf-8').read()
blocks = re.findall(r'```json dreaming-changes\s*\n(.*?)\n```', text, re.S)
if not blocks:
    print('no-block'); sys.exit(0)
try:
    changes = json.loads(blocks[-1])
except json.JSONDecodeError as e:
    with open(prop, 'a', encoding='utf-8') as f:
        f.write(f'\n\n## Nothing applied\nThe changes block is not valid JSON ({e}). Everything stays for review.\n')
    print('invalid-json'); sys.exit(0)

NAME = re.compile(r'^[A-Za-z0-9][A-Za-z0-9._-]*\.md$')
index = os.path.join(mem, 'MEMORY.md')

def valid(c):
    f = c.get('file', '')
    return bool(NAME.match(f)) and f != 'MEMORY.md' and c.get('action') in ('create', 'update', 'delete', 'merge')

def applicable(c):
    if not valid(c) or mode == 'review':
        return False
    if mode == 'automatic':
        return True
    # intermediate: only new memories that do not exist yet and come from the user
    return (c['action'] == 'create' and c.get('origin') == 'user'
            and not os.path.exists(os.path.join(mem, c['file'])) and c.get('content', '').startswith('---'))

def write_manifest(d):
    """MANIFEST.sha256: fingerprint of every file in the backup, checked before an undo."""
    with open(os.path.join(d, 'MANIFEST.sha256'), 'w', encoding='utf-8') as m:
        for n in sorted(os.listdir(d)):
            p = os.path.join(d, n)
            if n != 'MANIFEST.sha256' and os.path.isfile(p):
                m.write(f"{hashlib.sha256(open(p, 'rb').read()).hexdigest()}  {n}\n")

apply = [c for c in changes if applicable(c)]
pending = [c for c in changes if c not in apply]

if apply:
    if os.path.isdir(mem):
        shutil.copytree(mem, backup, dirs_exist_ok=True)
    else:
        os.makedirs(backup, exist_ok=True)  # empty backup: undo = back to «no memory»
    write_manifest(backup)
    os.makedirs(mem, exist_ok=True)
    lines = open(index, encoding='utf-8').read().splitlines() if os.path.exists(index) else []

    def drop_from_index(name):
        return [l for l in lines if f']({name})' not in l]

    for c in apply:
        path = os.path.join(mem, c['file'])
        if c['action'] == 'delete':
            if os.path.exists(path):
                os.remove(path)
            lines = drop_from_index(c['file'])
            continue
        with open(path, 'w', encoding='utf-8') as f:
            f.write(c['content'].rstrip() + '\n')
        for old in c.get('delete', []) if c['action'] == 'merge' else []:
            if NAME.match(old) and old != 'MEMORY.md':
                p = os.path.join(mem, old)
                if os.path.exists(p):
                    os.remove(p)
                lines = drop_from_index(old)
        if c.get('index'):
            lines = drop_from_index(c['file']) + [c['index'].strip()]
    with open(index, 'w', encoding='utf-8') as f:
        f.write('\n'.join(lines) + '\n')

def label(c):
    return f"{c.get('n', '?')}. {c.get('action', '?')} `{c.get('file', '?')}`"

with open(prop, 'a', encoding='utf-8') as f:
    f.write(f'\n\n## Result (mode «{mode}»)\n')
    if apply:
        f.write('**Already applied:** ' + '; '.join(label(c) for c in apply) + '\n')
        f.write(f'Backup of the previous memory: `{backup}`. To undo: `~/.claude/dreaming/dreaming-undo.sh {backup}`\n')
    else:
        f.write('Nothing was applied.\n')
    if pending:
        f.write('**Pending your review:** ' + '; '.join(label(c) for c in pending) + '\n')
print(f'applied={len(apply)} pending={len(pending)}')
