#!/usr/bin/env python3
"""Aplica a la memoria los cambios de una propuesta de dreaming, según el modo elegido.

Uso: dreaming-apply.py <propuesta.md> <dir-memory> <modo> <dir-copia>
  modo revisar     → no aplica nada (todo queda para revisión)
  modo intermedio  → aplica solo memorias NUEVAS (acción «crear») basadas en lo que dijo
                     o decidió el usuario; correcciones, borrados, fusiones y
                     recomendaciones de Claude quedan para revisión
  modo automatico  → aplica todos los cambios
Antes de escribir nada copia <dir-memory> en <dir-copia>. Añade al final de la propuesta
qué se aplicó y qué queda pendiente. La propuesta debe terminar con un bloque
```json dreaming-cambios [...]``` (lo genera dreaming-nightly.sh).
"""
import json, os, re, shutil, sys

prop, mem, modo, copia = sys.argv[1:5]
texto = open(prop, encoding='utf-8').read()
bloques = re.findall(r'```json dreaming-cambios\s*\n(.*?)\n```', texto, re.S)
if not bloques:
    print('sin-bloque'); sys.exit(0)
try:
    cambios = json.loads(bloques[-1])
except json.JSONDecodeError as e:
    with open(prop, 'a', encoding='utf-8') as f:
        f.write(f'\n\n## No se aplicó nada\nEl bloque de cambios no es JSON válido ({e}). Todo queda para revisión.\n')
    print('json-invalido'); sys.exit(0)

NOMBRE = re.compile(r'^[A-Za-z0-9][A-Za-z0-9._-]*\.md$')
indice = os.path.join(mem, 'MEMORY.md')

def valido(c):
    a = c.get('archivo', '')
    return bool(NOMBRE.match(a)) and a != 'MEMORY.md' and c.get('accion') in ('crear', 'actualizar', 'borrar', 'fusionar')

def aplicable(c):
    if not valido(c) or modo == 'revisar':
        return False
    if modo == 'automatico':
        return True
    # intermedio: solo memorias nuevas, que no existan, y basadas en el usuario
    return (c['accion'] == 'crear' and c.get('origen') == 'usuario'
            and not os.path.exists(os.path.join(mem, c['archivo'])) and c.get('contenido', '').startswith('---'))

def escribir_manifiesto(d):
    """MANIFEST.sha256: huella de cada archivo de la copia, para verificarla al deshacer."""
    import hashlib
    with open(os.path.join(d, 'MANIFEST.sha256'), 'w', encoding='utf-8') as m:
        for n in sorted(os.listdir(d)):
            p = os.path.join(d, n)
            if n != 'MANIFEST.sha256' and os.path.isfile(p):
                m.write(f"{hashlib.sha256(open(p, 'rb').read()).hexdigest()}  {n}\n")

aplicar = [c for c in cambios if aplicable(c)]
pendientes = [c for c in cambios if c not in aplicar]

if aplicar:
    if os.path.isdir(mem):
        shutil.copytree(mem, copia, dirs_exist_ok=True)
    else:
        os.makedirs(copia, exist_ok=True)  # copia vacía: deshacer = volver a «sin memoria»
    escribir_manifiesto(copia)
    os.makedirs(mem, exist_ok=True)
    lineas = open(indice, encoding='utf-8').read().splitlines() if os.path.exists(indice) else []

    def quitar_del_indice(archivo):
        return [l for l in lineas if f']({archivo})' not in l]

    for c in aplicar:
        ruta = os.path.join(mem, c['archivo'])
        if c['accion'] == 'borrar':
            if os.path.exists(ruta):
                os.remove(ruta)
            lineas = quitar_del_indice(c['archivo'])
            continue
        with open(ruta, 'w', encoding='utf-8') as f:
            f.write(c['contenido'].rstrip() + '\n')
        for viejo in c.get('borrar', []) if c['accion'] == 'fusionar' else []:
            if NOMBRE.match(viejo) and viejo != 'MEMORY.md':
                p = os.path.join(mem, viejo)
                if os.path.exists(p):
                    os.remove(p)
                lineas = quitar_del_indice(viejo)
        if c.get('indice'):
            lineas = quitar_del_indice(c['archivo']) + [c['indice'].strip()]
    with open(indice, 'w', encoding='utf-8') as f:
        f.write('\n'.join(lineas) + '\n')

def etiqueta(c):
    return f"{c.get('n', '?')}. {c.get('accion', '?')} `{c.get('archivo', '?')}`"

with open(prop, 'a', encoding='utf-8') as f:
    f.write(f'\n\n## Resultado (modo «{modo}»)\n')
    if aplicar:
        f.write('**Aplicado ya:** ' + '; '.join(etiqueta(c) for c in aplicar) + '\n')
        f.write(f'Copia de la memoria anterior: `{copia}`. Para deshacer: `dreaming-undo.sh {copia}`\n')
    else:
        f.write('No se ha aplicado nada.\n')
    if pendientes:
        f.write('**Pendiente de tu revisión:** ' + '; '.join(etiqueta(c) for c in pendientes) + '\n')
print(f'aplicados={len(aplicar)} pendientes={len(pendientes)}')
