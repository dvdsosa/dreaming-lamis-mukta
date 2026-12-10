---
name: dreaming-lamis-mukta
description: Consolida («dreaming») las memorias de Claude Code a partir de las conversaciones, siguiendo la idea de memoria y dreaming que presentó Lamis Mukta (Anthropic) en AI Native DevCon. Tiene tres modos. (1) Revisar y aplicar, con aprobación, las propuestas que deja la tarea nocturna. (2) Hacer un dreaming manual de un proyecto. (3) Instalar, comprobar, cambiar de modo (revisar / intermedio / automatico) o desactivar el dreaming nocturno incremental, que cada noche procesa solo las sesiones nuevas o cambiadas. Siempre con copia de seguridad y opción de deshacer, ocultando secretos, y con un repaso semanal entre proyectos que solo propone. Úsala SIEMPRE que se diga «revisa el dreaming», «revisa el sueño», «vamos a revisar el sueño», «vamos a revisar el dreaming», «¿qué ha soñado?», «qué hay del dreaming», «haz un dreaming», «consolida mis memorias», «¿hace falta dreaming?», «instala/desactiva el dreaming nocturno», «cambia el modo del dreaming» o «marca este proyecto como pendiente». Also use for English requests like "review the dreaming", "review the dream", "run a memory dreaming", "consolidate my Claude Code memories" or "set up nightly dreaming". No sirve para la API de dreams de Managed Agents, que va por la plataforma de Claude.
version: 4
---

# dreaming-lamis-mukta

Claude Code guarda memorias automáticas por proyecto en `~/.claude/projects/<clave>/memory/`: un índice `MEMORY.md` y un archivo por memoria. Pero no las consolida. Con el tiempo se acumulan hechos obsoletos, duplicados y enlaces rotos, mientras lo importante que se dijo en las conversaciones nunca llega a la memoria.

El «dreaming», tal como lo presentó Lamis Mukta (Anthropic) en AI Native DevCon, consiste en releer las sesiones y la memoria actual y producir una memoria consolidada. La API de Managed Agents lo ofrece en la nube: `POST /v1/dreams`, con 1 a 100 sesiones por trabajo, y la memoria de entrada no se modifica. Esta skill hace lo mismo en local con Claude Code, en dos mejoras:

- **Es incremental.** Guarda una huella por sesión (tamaño y fecha) y el byte hasta el que se consolidó, así que solo procesa lo nuevo de cada conversación.
- **Tiene modos.** El usuario elige cuánto se aplica solo:
  - `revisar`: todo es una propuesta y nada cambia sin aprobación;
  - `intermedio`: aplica solo memorias nuevas basadas en lo que el usuario dijo o decidió; las correcciones, borrados, fusiones y recomendaciones de Claude esperan revisión;
  - `automatico`: lo aplica todo.
  - Siempre hay copia de seguridad previa, verificada con un manifiesto SHA-256, y se puede deshacer.
- **Oculta secretos.** Contraseñas, claves de API y tokens de las conversaciones se sustituyen por `[SECRETO-OCULTO]` antes de que Claude los lea. Así nunca acaban en propuestas, registros ni memorias.
- **Hace un repaso semanal entre proyectos.** Busca preferencias repetidas en varios proyectos (candidatas a instrucción global), contradicciones entre proyectos, hechos que otro proyecto necesita y duplicados. **Solo propone**, sea cual sea el modo.

## Referencias

- **Charla de origen:** Lamis Mukta (Anthropic), *Learning while you sleep: Beyond memory to dreaming*, AI Native DevCon, junio de 2026. https://www.youtube.com/watch?v=tTcxVv8HHNw
  - [18:11 · The dreaming paradigm](https://www.youtube.com/watch?v=tTcxVv8HHNw&t=1091s)
  - [21:54 · Designing dreaming workflows](https://www.youtube.com/watch?v=tTcxVv8HHNw&t=1314s)
- **Documentación oficial de dreams (Claude Managed Agents, research preview):** https://platform.claude.com/docs/en/managed-agents/dreams (en español: https://platform.claude.com/docs/es/managed-agents/dreams). Un dream toma un memory store y entre 1 y 100 sesiones y crea un memory store **nuevo**; el de entrada no se modifica. Es asíncrono y requiere las cabeceras beta `managed-agents-2026-04-01` y `dreaming-2026-04-21`.
- **Anuncio:** https://claude.com/changelog/managed-agents-dreaming-preview y https://claude.com/blog/new-in-claude-managed-agents

La API de dreams es para agentes creados con Claude Managed Agents en la plataforma de Claude, no para Claude Code. Esta skill traslada la idea a las memorias locales de Claude Code.

## Reglas que no se saltan

1. **Las memorias solo cambian dentro de lo que permite el modo configurado** (`MODO=` en `~/.claude/dreaming/config`) o con la aprobación explícita del usuario. Antes de aplicar nada, se hace una copia de seguridad de `memory/`:
   - la tarea nocturna la guarda en `~/.claude/dreaming/backups/<clave>/<fecha_hora>/`;
   - a mano, en `~/.claude/dreaming/backup-<proyecto>-memory-<fecha>/`.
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

## Modo 1 — «Revisa el dreaming» / «revisa el sueño»

Es la orden principal y la que el usuario recordará. No hay que pedirle que distinga entre la propuesta del proyecto y el repaso semanal: busca **todo lo pendiente** y revísalo en una sola conversación.

**Paso 0. Qué hay pendiente.** Son pendientes los archivos de `~/.claude/dreaming/propuestas/` (no los de `revisadas/`):
- la propuesta del **proyecto actual**: `<clave>-<fecha>.md`. La clave es la ruta del proyecto en NFC, con cada carácter no alfanumérico cambiado por `-`;
- el **repaso semanal**: `transversal-<fecha>.md`;
- las propuestas de **otros proyectos**: solo menciónalas («también hay sueño pendiente en X e Y; se revisan abriendo Claude allí»), porque su memoria se revisa mejor desde su propio proyecto.

Si no hay nada pendiente, dilo en una línea con la fecha del último dreaming (de `logs/`).

**Paso 1. Lo que ya se aplicó solo.** Cada propuesta de proyecto termina con «Resultado (modo …)», que dice qué se **aplicó ya** y en qué copia se guardó la memoria anterior. Resúmelo en 1-3 líneas y pregunta si algo no le convence. Para quitar algo, edítalo a mano. Para volver atrás del todo: `~/.claude/dreaming/dreaming-undo.sh <copia>`, que verifica la copia, restaura y guarda el estado actual en `<copia>.antes-de-deshacer`.

**Paso 2. Lo pendiente, punto por punto.** Lee la memoria actual y la propuesta, y comprueba que cada cambio tiene su evidencia y no contradice algo más reciente. Pregunta en bloques pequeños, en lenguaje sencillo y con tu recomendación. Por ejemplo: «En models y John Hernández pone que no quieres la coautoría de Claude en los commits. ¿La hago regla global? (Recomiendo sí.)». Usa AskUserQuestion cuando las opciones estén claras.

**Paso 3. Aplicar solo lo aprobado**, con copia previa de cada archivo que se toque:
- memorias del proyecto actual: copia de `memory/` en `~/.claude/dreaming/backup-<proyecto>-memory-<fecha>/`, aplicar y actualizar `MEMORY.md`;
- puntos del repaso semanal: según el caso, una instrucción global en `~/.claude/CLAUDE.md` o `AGENTS.md`, o una memoria de otro proyecto. Copia ese archivo antes de tocarlo.

**Paso 4. Cerrar.** Mueve cada propuesta revisada a `~/.claude/dreaming/propuestas/revisadas/`, aunque se haya rechazado todo, y resume en 2-3 líneas qué cambió.

## Modo 2 — Dreaming manual de un proyecto

1. `~/.claude/dreaming/dreaming-check.sh <carpeta-proyecto>` dice qué ha cambiado desde el último dreaming. `--sessions` lista `ruta byte-inicial` de cada sesión pendiente.
2. Extrae el texto nuevo de cada sesión con `python3 ~/.claude/dreaming/dreaming-extract.py <sesion.jsonl> <byte-inicial> <salida.md>`. Las sesiones largas salen troceadas en `-parteNN.md` de unos 120.000 caracteres.
3. Lanza en paralelo:
   - un subagente por sesión o parte, que extrae los hechos duraderos con cita y fecha;
   - otro subagente que audita la memoria contra los archivos del proyecto: hechos obsoletos, enlaces `[[...]]` rotos, archivos sin entrada en el índice.
4. Une los resultados en una propuesta (crear, actualizar, borrar o fusionar, con su evidencia) y preséntala.
5. Cuando el usuario apruebe, haz la copia de seguridad, aplica los cambios y ejecuta `dreaming-check.sh <carpeta-proyecto> --save`.

## El repaso semanal

`~/.claude/dreaming/propuestas/transversal-<fecha>.md` se crea una vez por semana y se revisa dentro de «revisa el dreaming» (Modo 1). Nunca lo apliques por tu cuenta. Para lanzarlo ya: `~/.claude/dreaming/dreaming-nightly.sh --semanal`.

## Modo 3 — Dreaming nocturno (macOS)

- **Instalar o actualizar:** `zsh <esta-skill>/scripts/install.sh --mode <modo> [--hour 3]`.
  - **El modo es obligatorio.** Antes de instalar, pregunta al usuario cuál quiere, con AskUserQuestion. Explica los tres modos con sencillez y recomienda `intermedio`.
  - Para cambiar de modo, vuelve a ejecutar `install.sh` con otro `--mode`.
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
  3. Lanza `claude -p` con Sonnet en modo **solo lectura** (sin Write, Edit ni Bash). Claude responde con la propuesta, que termina en un bloque `json dreaming-cambios`, y el script la guarda en `propuestas/`.
  4. `dreaming-apply.py` aplica lo que permite el modo:
     - hace copia previa;
     - solo admite nombres de archivo simples dentro de `memory/`;
     - en `intermedio`, nunca sobrescribe una memoria existente;
     - si la memoria cambió mientras Claude trabajaba, no aplica nada.
  5. Marca esas sesiones como consolidadas y avisa con una notificación de macOS.
  6. Una vez por semana, al final, hace el repaso transversal de todas las memorias.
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
| `scripts/dreaming-extract.py` | Pasa una transcripción `.jsonl` a texto legible desde un byte dado, troceado y con los secretos ocultos. |
| `scripts/dreaming-nightly.sh` | El proceso nocturno y el repaso semanal. Opciones: `--dry-run`, `--force`, `--init`, `--semanal`, `ONLY=`. |
| `scripts/dreaming-apply.py` | Aplica la propuesta según el modo, con copia previa, y anota en ella qué se aplicó y qué queda pendiente. |
| `scripts/dreaming-undo.sh` | Deshace un dreaming aplicado restaurando su copia; antes la verifica con su `MANIFEST.sha256`. |
| `scripts/install.sh` | Instala o desinstala la tarea de launchd y fija el modo. |

Estado en `~/.claude/dreaming/`:
- `config`: el modo elegido;
- `backups/`: las copias de seguridad;
- `<clave>.state` y `<clave>.sessions`: el estado de cada proyecto;
- `propuestas/`, `logs/`, `work/`;
- `last-nightly` y `last-weekly`: cuándo fueron las últimas ejecuciones.
