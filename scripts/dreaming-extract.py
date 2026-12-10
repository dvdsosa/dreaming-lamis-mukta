#!/usr/bin/env python3
"""Extrae el texto conversacional de una transcripción de Claude Code (.jsonl).

Uso: dreaming-extract.py <sesion.jsonl> <offset-bytes> <salida.md>
Solo lee desde <offset-bytes> (lo ya consolidado se salta). Conserva lo que dijo el
usuario, el texto de las respuestas y los archivos escritos o editados; descarta
razonamiento interno, resultados de herramientas y metadatos.
"""
import json, sys

src, offset, out = sys.argv[1], int(sys.argv[2]), sys.argv[3]
MAX_USER, MAX_ASSIST = 4000, 2500
lines = []
with open(src, 'rb') as fh:
    fh.seek(offset)
    if offset:
        fh.readline()  # el offset puede caer a mitad de línea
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
                txt = (b.get('text') or '').strip()
                if not txt or txt.startswith('<system-reminder>') or txt.startswith('<local-command'):
                    continue
                if o['type'] == 'user':
                    lines.append(f"\n### USUARIO ({ts})\n{txt[:MAX_USER]}")
                else:
                    lines.append(f"\n### CLAUDE\n{txt[:MAX_ASSIST]}")
            elif t == 'tool_use' and b.get('name') in ('Write', 'Edit', 'NotebookEdit'):
                p = (b.get('input') or {}).get('file_path', '')
                lines.append(f"[{b['name']}: {p}]")
# Troceo: partes de ~CHUNK caracteres para que un subagente pueda leer cada una entera
CHUNK = 120_000
parts, cur, size = [], [], 0
for l in lines:
    if size + len(l) > CHUNK and cur:
        parts.append(cur); cur, size = [], 0
    cur.append(l); size += len(l) + 1
if cur or not parts:
    parts.append(cur)
name = src.rsplit('/', 1)[-1]
for i, p in enumerate(parts, 1):
    dest = out if len(parts) == 1 else out.replace('.md', f'-parte{i:02d}.md')
    with open(dest, 'w') as f:
        f.write(f"# Sesión {name} (desde byte {offset})"
                + (f" — parte {i} de {len(parts)}" if len(parts) > 1 else '') + "\n")
        f.write('\n'.join(p))
print(sum(len(l) for l in lines))
