#!/usr/bin/env python3
"""Extract the conversational text of a Claude Code transcript (.jsonl).

Usage: dreaming-extract.py <session.jsonl> <offset-bytes> <output.md>
Reads only from <offset-bytes> on (what was already consolidated is skipped). Masks
passwords, keys and tokens. Keeps what the user said, the text of the answers and the
files written or edited; drops internal reasoning, tool results and metadata.
Long sessions are split into <output>-partNN.md files of about CHUNK characters.
Prints the number of characters extracted.
"""
import json, re, sys

# Secrets that must never reach proposals or logs: replaced with [SECRET-MASKED]
SECRETS = [
    r'-----BEGIN [A-Z ]*PRIVATE KEY-----.*?-----END [A-Z ]*PRIVATE KEY-----',
    r'\bsk-(?:ant-)?[A-Za-z0-9_-]{20,}',             # Anthropic / OpenAI
    r'\b(?:ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{30,}',    # GitHub
    r'\bgithub_pat_[A-Za-z0-9_]{30,}',
    r'\b(?:AKIA|ASIA)[A-Z0-9]{16}\b',                 # AWS
    r'\bxox[abprs]-[A-Za-z0-9-]{10,}',                # Slack
    r'\bAIza[0-9A-Za-z_-]{35}\b',                     # Google
    r'\beyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}',  # JWT
    r'(?i:\bbearer)\s+[A-Za-z0-9._~+/=-]{20,}',
    r'(?i:\b(?:password|passwd|contraseña|api[_-]?key|secret|token)\b)\s*[:=]\s*["\']?[^\s"\']{6,}',
]
SECRETS_RE = re.compile('|'.join(f'(?:{x})' for x in SECRETS), re.S)

def mask(t):
    return SECRETS_RE.sub('[SECRET-MASKED]', t)

src, offset, out = sys.argv[1], int(sys.argv[2]), sys.argv[3]
MAX_USER, MAX_ASSIST = 4000, 2500
CHUNK = 120_000   # so that a subagent can read each part whole
lines = []
with open(src, 'rb') as fh:
    fh.seek(offset)
    if offset:
        fh.readline()  # the offset may fall mid-line
    for raw in fh:
        try:
            o = json.loads(raw)
        except Exception:
            continue
        if o.get('type') not in ('user', 'assistant') or o.get('isSidechain') or o.get('isMeta'):
            continue
        ts = (o.get('timestamp') or '')[:16].replace('T', ' ')
        content = (o.get('message') or {}).get('content')
        blocks = [{'type': 'text', 'text': content}] if isinstance(content, str) else (content or [])
        for b in blocks:
            t = b.get('type')
            if t == 'text':
                txt = mask((b.get('text') or '').strip())
                if not txt or txt.startswith('<system-reminder>') or txt.startswith('<local-command'):
                    continue
                if o['type'] == 'user':
                    lines.append(f"\n### USER ({ts})\n{txt[:MAX_USER]}")
                else:
                    lines.append(f"\n### CLAUDE\n{txt[:MAX_ASSIST]}")
            elif t == 'tool_use' and b.get('name') in ('Write', 'Edit', 'NotebookEdit'):
                p = (b.get('input') or {}).get('file_path', '')
                lines.append(f"[{b['name']}: {p}]")

parts, cur, size = [], [], 0
for l in lines:
    if size + len(l) > CHUNK and cur:
        parts.append(cur); cur, size = [], 0
    cur.append(l); size += len(l) + 1
if cur or not parts:
    parts.append(cur)
name = src.rsplit('/', 1)[-1]
for i, p in enumerate(parts, 1):
    dest = out if len(parts) == 1 else out.replace('.md', f'-part{i:02d}.md')
    with open(dest, 'w') as f:
        f.write(f"# Session {name} (from byte {offset})"
                + (f" — part {i} of {len(parts)}" if len(parts) > 1 else '') + "\n")
        f.write('\n'.join(p))
print(sum(len(l) for l in lines))
