#!/usr/bin/env python3
"""Extract the conversational text of a Claude Code transcript (.jsonl).

Usage: dreaming-extract.py <session.jsonl> <offset-bytes> <output.md>
       dreaming-extract.py --mask <file>     (masks secrets in <file> in place)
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
    r'\b(?:sk|rk|pk)_(?:live|test)_[A-Za-z0-9]{16,}',   # Stripe
    r'\bwhsec_[A-Za-z0-9]{20,}',                         # Stripe webhooks
    r'\bglpat-[A-Za-z0-9_-]{20,}',                       # GitLab
    r'\bnpm_[A-Za-z0-9]{30,}',                           # npm
    r'\bhf_[A-Za-z0-9]{30,}',                            # Hugging Face
    r'\bSG\.[A-Za-z0-9_-]{16,}\.[A-Za-z0-9_-]{16,}',     # SendGrid
    r'\b(?:pypi|ya29)\.[A-Za-z0-9_-]{30,}',              # PyPI, Google OAuth
    r'\b(?:ATATT|xapp-)[A-Za-z0-9_=-]{20,}',              # Atlassian, Slack app
    r'https://hooks\.slack\.com/services/[A-Za-z0-9/]+',  # Slack webhooks
    r'https://discord(?:app)?\.com/api/webhooks/[0-9]+/[A-Za-z0-9_-]+',
    r'\b[a-z][a-z0-9+.-]*://[^\s:/@]+:[^\s/@]{3,}@',      # user:password@ in URLs and DSNs
    r'(?i:\b(?:[A-Z0-9]+_)*(?:password|passwd|pwd|contraseña|clave|secret|token|api[_-]?key|access[_-]?key|private[_-]?key|client[_-]?secret)(?:_[A-Z0-9]+)*\b)[*_]{0,2}\s*[:=]\s*[*_]{0,2}\s*["\'`]?[^\s"\'`,;*]{6,}',
    # A password said in prose: «la password X», «the password is `X`», «contraseña nueva, `X`».
    # Only values that look like one: quoted, or with letters+digits, a lower-then-upper
    # mix or a symbol, so ordinary words («contraseña nueva») are left alone.
    r'(?i:\b(?:password|passwd|passphrase|pwd|contraseña|clave)\b)[*_]{0,2}'
    r'(?:\s+(?i:is|es|was|era|será|sería|would be|nueva|new))?[*_]{0,2}\s*[:=,]?\s*[*_]{0,2}\s*'
    r'(?:`[^`\s]{6,}`|"[^"\s]{6,}"|\'[^\'\s]{6,}\''
    r'|(?=[^\s,;.]*[0-9])(?=[^\s,;.]*[A-Za-z])[^\s"\'`,;*]{8,}'
    r'|(?=[^\s,;.]*[a-z][^\s,;.]*[A-Z])[^\s"\'`,;*]{8,}'
    r'|(?=[^\s,;]*[!#$%&?@^~+=])[^\s"\'`,;*]{8,})',
]
SECRETS_RE = re.compile('|'.join(f'(?:{x})' for x in SECRETS), re.S)

def mask(t):
    return SECRETS_RE.sub('[SECRET-MASKED]', t)

if len(sys.argv) == 3 and sys.argv[1] == '--mask':
    # Second line of defence: mask whatever a proposal or memory text might still contain
    with open(sys.argv[2], encoding='utf-8') as f:
        text = f.read()
    masked = mask(text)
    if masked != text:
        with open(sys.argv[2], 'w', encoding='utf-8') as f:
            f.write(masked)
    print(len(SECRETS_RE.findall(text)))
    sys.exit(0)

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
