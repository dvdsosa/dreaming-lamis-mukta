---
name: dreaming-lamis-mukta
description: Consolida («dreaming») las memorias de Claude Code a partir de las conversaciones, siguiendo la idea de memoria y dreaming que presentó Lamis Mukta (Anthropic) en AI Native DevCon. Tiene tres modos. (1) Revisar y aplicar, con aprobación, las propuestas que deja la tarea nocturna. (2) Hacer un dreaming manual de un proyecto. (3) Instalar, comprobar o desactivar el dreaming nocturno incremental, que cada noche procesa solo las sesiones nuevas o cambiadas. Úsala cuando se pida «haz un dreaming», «consolida mis memorias», «revisa la propuesta de dreaming», «¿hace falta dreaming?», «instala/desactiva el dreaming nocturno» o «marca este proyecto como pendiente». Also use for English requests like "run a memory dreaming", "consolidate my Claude Code memories", "review the dreaming proposal" or "set up nightly dreaming". No sirve para la API de dreams de Managed Agents, que va por la plataforma de Claude.
version: 1
---

# dreaming-lamis-mukta

Claude Code guarda memorias automáticas por proyecto en `~/.claude/projects/<clave>/memory/`: un índice `MEMORY.md` y un archivo por memoria. Pero no las consolida. Con el tiempo se acumulan hechos obsoletos, duplicados y enlaces rotos, mientras lo importante que se dijo en las conversaciones nunca llega a la memoria.

El «dreaming», tal como lo presentó Lamis Mukta (Anthropic) en AI Native DevCon, consiste en releer las sesiones y la memoria actual y producir una memoria consolidada. La API de Managed Agents lo ofrece en la nube: `POST /v1/dreams`, con 1 a 100 sesiones por trabajo, y la memoria de entrada no se modifica. Esta skill hace lo mismo en local con Claude Code, en dos mejoras:

- **Es incremental.** Guarda una huella por sesión (tamaño y fecha) y el byte hasta el que se consolidó, así que solo procesa lo nuevo de cada conversación.
- **Siempre pide aprobación.** La consolidación produce una **propuesta**; las memorias solo cambian cuando el usuario aprueba.

## Reglas que no se saltan

1. **Nunca se modifican las memorias sin la aprobación explícita del usuario.** Antes de aplicar nada, se hace una copia de seguridad de `memory/` en `~/.claude/dreaming/backup-<proyecto>-memory-<fecha>/`.
2. **No se deja nada fuera sin preguntar.** No se usa `--init` (marca todo como consolidado) ni se baja el alcance para ahorrar coste sin que el usuario lo decida.
3. **Se separa lo que el usuario dijo o decidió de lo que solo propuso Claude.** Una recomendación de Claude no se guarda como si fuera una decisión.
4. **Las fechas relativas se pasan a absolutas.** No se guarda lo que ya está en los archivos del proyecto ni lo que solo importaba a una conversación.
5. **Los subagentes usan el modelo y el esfuerzo** que indiquen las instrucciones del usuario (por ejemplo AGENTS.md o CLAUDE.md). Si no dicen nada, se usa Sonnet con esfuerzo medio.

## Formato de una memoria de Claude Code

```markdown
---
name: <slug-en-kebab-case>
description: <una línea; se usa para decidir si es relevante>
metadata:
  type: user | feedback | project | reference
---

<el hecho; en feedback/project, seguido de **Why:** y **How to apply:**. Enlaces a otras memorias con [[slug]].>
```

`MEMORY.md` tiene una línea por memoria (`- [Título](archivo.md) — gancho`), sin frontmatter.

## Modo 1 — Revisar una propuesta nocturna

1. Busca la propuesta del proyecto actual en `~/.claude/dreaming/propuestas/<clave>-<fecha>.md`. La clave es la ruta del proyecto en NFC, con cada carácter no alfanumérico cambiado por `-`.
2. Lee la memoria actual del proyecto y la propuesta. Comprueba que cada cambio tiene su evidencia y no contradice algo más reciente.
3. Presenta los cambios numerados, breves, con tu recomendación cuando dudes de alguno.
4. Cuando el usuario apruebe, haz la copia de seguridad y aplica **solo** lo aprobado, actualizando también `MEMORY.md`.
5. Mueve la propuesta revisada a `~/.claude/dreaming/propuestas/revisadas/`.

## Modo 2 — Dreaming manual de un proyecto

1. `~/.claude/dreaming/dreaming-check.sh <carpeta-proyecto>` dice qué ha cambiado desde el último dreaming. `--sessions` lista `ruta byte-inicial` de cada sesión pendiente.
2. Extrae el texto nuevo de cada sesión con `python3 ~/.claude/dreaming/dreaming-extract.py <sesion.jsonl> <byte-inicial> <salida.md>`. Las sesiones largas salen troceadas en `-parteNN.md` de unos 120.000 caracteres.
3. Lanza en paralelo:
   - un subagente por sesión o parte, que extrae los hechos duraderos con cita y fecha;
   - otro subagente que audita la memoria contra los archivos del proyecto: hechos obsoletos, enlaces `[[...]]` rotos, archivos sin entrada en el índice.
4. Une los resultados en una propuesta (crear, actualizar, borrar o fusionar, con su evidencia) y preséntala.
5. Cuando el usuario apruebe, haz la copia de seguridad, aplica los cambios y ejecuta `dreaming-check.sh <carpeta-proyecto> --save`.

## Modo 3 — Dreaming nocturno (macOS)

- **Instalar o actualizar:** `zsh <esta-skill>/scripts/install.sh [--hour 3]`.
  - Copia los scripts a `~/.claude/dreaming/` y crea la tarea de launchd `com.<usuario>.dreaming-nightly`.
  - Al instalar no se lanza nada; el primer dreaming será a la hora programada.
- **Cuándo se ejecuta:**
  - cada noche a la hora programada;
  - si el Mac está dormido, al despertar;
  - si estaba apagado, al iniciar sesión.
  - Solo se ejecuta si la última ejecución es anterior a la última hora programada, así que nunca repite.
- **Qué hace en cada proyecto con sesiones nuevas o cambiadas:**
  1. Salta las sesiones activas (última hora) y las carpetas temporales.
  2. Extrae solo el texto nuevo.
  3. Lanza `claude -p` con Sonnet en modo **solo lectura** (sin Write, Edit ni Bash). Claude responde con la propuesta y el script la guarda en `propuestas/`.
  4. Marca esas sesiones como consolidadas y avisa con una notificación de macOS.
  - Si algo falla, las sesiones quedan pendientes para la noche siguiente.
  - Si hay muy poco texto nuevo (menos de 1.500 caracteres), lo marca sin llamar a Claude, salvo que exista `~/.claude/dreaming/<clave>.force`.
- **Comprobar sin coste:** `~/.claude/dreaming/dreaming-nightly.sh --dry-run`, y después mira `~/.claude/dreaming/logs/<año-mes>.log`.
- **Ejecutar ya:** `--force`. Para un solo proyecto: `ONLY=<texto-de-la-ruta> ~/.claude/dreaming/dreaming-nightly.sh --force`.
- **Marcar un proyecto como pendiente desde cero:** borra `~/.claude/dreaming/<clave>.sessions` (usa `./` delante, porque la clave empieza por `-`). Si además tiene poco texto, crea `<clave>.force`.
- **Encender el Mac para la tarea** (opcional, lo ejecuta el usuario porque pide contraseña): `sudo pmset repeat wakeorpoweron MTWRFSU 02:55:00`.
- **Desinstalar:** `zsh <esta-skill>/scripts/install.sh --uninstall`.

## Archivos

| Archivo | Qué hace |
|---|---|
| `scripts/dreaming-check.sh` | Huellas de memoria, sesiones y proyecto. Modos: informe, `--sessions`, `--save`. |
| `scripts/dreaming-extract.py` | Pasa una transcripción `.jsonl` a texto legible desde un byte dado, troceado. |
| `scripts/dreaming-nightly.sh` | El proceso nocturno. Opciones: `--dry-run`, `--force`, `--init`, `ONLY=`. |
| `scripts/install.sh` | Instala o desinstala la tarea de launchd. |

Estado en `~/.claude/dreaming/`:
- `<clave>.state` y `<clave>.sessions`: el estado de cada proyecto;
- `propuestas/`, `logs/`, `work/`;
- `last-nightly`: cuándo fue la última ejecución.
