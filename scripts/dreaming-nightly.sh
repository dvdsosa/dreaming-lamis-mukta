#!/bin/zsh
# dreaming-nightly.sh — dreaming incremental nocturno de las memorias de Claude Code.
#
# Lo lanza launchd a las 3:00 (y al iniciar sesión, para recuperar una noche perdida).
# Para cada proyecto con sesiones nuevas o cambiadas:
#   1. extrae SOLO el texto nuevo de esas sesiones (dreaming-extract.py)
#   2. lanza Claude Code sin interfaz (Sonnet, subagentes Sonnet) para que proponga cambios
#   3. Claude solo lee y responde (sin permiso de escritura); el script guarda su respuesta
#      en ~/.claude/dreaming/propuestas/ — NUNCA se tocan las memorias
#   4. marca esas sesiones como consolidadas (dreaming-check.sh --save)
# Opciones: --force (ejecuta aunque ya se haya hecho hoy), --dry-run (solo dice qué haría),
#           --init (registra el estado actual de todos los proyectos sin procesar nada),
#           --semanal (solo el repaso transversal entre proyectos, ya).
# Una vez por semana, al final, hace un repaso transversal de TODAS las memorias
# (patrones repetidos, contradicciones entre proyectos, candidatos a instrucciones
# globales). Ese repaso SOLO propone: nunca se aplica solo, sea cual sea el modo.
setopt null_glob
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
D=~/.claude/dreaming
CHECK=$D/dreaming-check.sh
MAX_SES=${MAX_SES:-15}          # máximo de sesiones por proyecto y noche
MIN_CHARS=${MIN_CHARS:-1500}    # por debajo de esto, el texto nuevo no merece un dreaming
mkdir -p $D/propuestas $D/logs $D/work; cd $D
log=$D/logs/$(date +%Y-%m).log
exec >>$log 2>&1
echo "=== $(date '+%Y-%m-%d %H:%M:%S') inicio ${*:-}"

# Recuperación sin repeticiones: ejecutar solo si la última ejecución es anterior a la
# última hora programada (DREAM_HOUR, por defecto 3:00). Así, si el Mac estaba apagado a
# esa hora, la ejecución al iniciar sesión la recupera; si ya se hizo, no se repite.
stamp=$D/last-nightly
H=${DREAM_HOUR:-3}
hoy=$(date -j -f '%Y-%m-%d %H:%M:%S' "$(date +%Y-%m-%d) $(printf %02d $H):00:00" +%s)
ultima_prog=$(( $(date +%s) >= hoy ? hoy : hoy - 86400 ))
if [[ -z $1 && -f $stamp ]] && (( $(stat -f %m $stamp) >= ultima_prog )); then
  echo "Ya se ejecutó después de la última hora programada; nada que hacer."; exit 0
fi

# Modo de aplicación (obligatorio): lo fija install.sh --mode en $D/config
[[ -f $D/config ]] && source $D/config
case $MODO in
  revisar|intermedio|automatico) ;;
  *) echo "ERROR: falta el modo. Ejecuta install.sh --mode revisar|intermedio|automatico"; exit 1;;
esac
echo "Modo: $MODO"

fecha=$(date +%Y-%m-%d)
nuevas=()
memdirs=()
for cc in ~/.claude/projects/*(/); do
  key=${cc:t}
  [[ $key == *claude-tmp* || $key == *-claude-dreaming* || $key == -private-* || $key == -tmp-* ]] && continue
  mds=($cc/memory/*.md(N))
  (( ${#mds} )) && memdirs+=($cc/memory)
  [[ $1 == --semanal ]] && continue
  js=($cc/*.jsonl(om))
  (( ${#js} )) || continue
  # Carpeta real del proyecto: el primer cwd de sus sesiones cuya clave coincide con la carpeta
  proj=$(python3 -c 'import json,sys,re,unicodedata
key=sys.argv[1]
def k(p): return re.sub(r"[^A-Za-z0-9]","-",unicodedata.normalize("NFC",p))
for f in sys.argv[2:]:
    for i,l in enumerate(open(f)):
        if i>500: break
        if "\"cwd\"" in l:
            try: c=json.loads(l).get("cwd","")
            except Exception: continue
            if k(c)==key: print(c); sys.exit()' $key $js)
  [[ -n $proj && -d $proj ]] || { echo "· $key: no encuentro la carpeta del proyecto, se salta"; continue }
  [[ $proj == /private/* || $proj == /tmp/* || $proj == /var/* || $proj == */.claude/* ]] && continue
  [[ -n $ONLY && $proj != *$ONLY* ]] && continue   # ONLY=texto: limitar a un proyecto (pruebas)

  if [[ $1 == --init ]]; then $CHECK $proj --save | sed "s|^|· $proj: |"; continue; fi

  lista=("${(@f)$($CHECK $proj --sessions)}")
  lista=(${lista:#})
  (( ${#lista} )) || continue
  lista=(${lista[1,$MAX_SES]})
  if [[ $1 == --dry-run ]]; then echo "· $proj: ${#lista} sesiones → dreaming"; continue; fi

  work=$D/work/$key/$fecha; rm -rf $work; mkdir -p $work
  total=0
  for linea in $lista; do
    f=${linea% *}; off=${linea##* }
    n=$(python3 $D/dreaming-extract.py $f $off $work/${f:t:r}.md) || n=0
    total=$((total + n))
  done
  # <proyecto>.force: procesar aunque haya poco texto (se borra tras usarse)
  if (( total < MIN_CHARS )) && [[ ! -f $D/$key.force ]]; then
    echo "· $proj: solo $total caracteres nuevos; se marca sin dreaming"
    $CHECK $proj --save >/dev/null; continue
  fi

  mem=$cc/memory
  out=$D/propuestas/$key-$fecha.md
  echo "· $proj: ${#lista} sesiones, $total caracteres → Claude"
  prompt="Eres el proceso de «dreaming» nocturno de las memorias de Claude Code del proyecto $proj.

ENTRADAS
- Memoria actual (solo lectura): $mem/ (índice MEMORY.md y un archivo por memoria, con frontmatter name/description/metadata.type).
- Texto NUEVO de las sesiones desde el último dreaming: los archivos .md de $work/ (uno por sesión; USUARIO = la persona, CLAUDE = el asistente).

TAREA
1. Lee toda la memoria actual.
2. Lanza un subagente por archivo de $work/ (herramienta Agent, model \"sonnet\", effort \"medium\"; agrupa los archivos pequeños en un mismo subagente; las sesiones largas vienen troceadas en «-parteNN»: un subagente por parte, y luego tú unes sus resultados en orden). No leas tú los archivos de sesión: delega siempre, para no llenar tu contexto. Los subagentes extraen hechos DURADEROS: decisiones, plazos y fechas, estados que cambiaron, preferencias y correcciones del usuario sobre cómo trabajar, referencias externas. Nada que solo importara a esa conversación ni lo que ya está en los archivos del proyecto.
3. Contrasta con la memoria: qué es nuevo, qué contradice o deja obsoleta una memoria, qué duplica algo existente, enlaces [[...]] rotos, entradas del índice que faltan.
4. Tu RESPUESTA FINAL es la propuesta y nada más (en el idioma en que están escritas las memorias). Empieza exactamente por «# Propuesta de dreaming» y contiene: resumen de 3 líneas; luego cada cambio numerado con acción (crear / actualizar / borrar / fusionar), archivo, texto propuesto completo con su frontmatter, y evidencia (archivo de sesión, fecha y cita breve). Fechas relativas → absolutas. Marca qué es decisión del usuario y qué es solo recomendación de Claude. Si no hay nada que merezca la pena, responde «# Propuesta de dreaming» + «Sin cambios propuestos» y el motivo.
5. Termina SIEMPRE la respuesta con un bloque legible por máquina con los mismos cambios (lista vacía [] si no hay ninguno), exactamente así:
\`\`\`json dreaming-cambios
[{\"n\": 1, \"accion\": \"crear|actualizar|borrar|fusionar\", \"archivo\": \"nombre.md\", \"origen\": \"usuario|claude\", \"contenido\": \"archivo COMPLETO con frontmatter (vacío si borrar)\", \"indice\": \"- [Título](nombre.md) — gancho (vacío si borrar)\", \"borrar\": [\"archivos que absorbe, solo en fusionar\"]}]
\`\`\`
   «origen» es \"usuario\" solo si el hecho lo dijo o decidió el usuario; si es una recomendación o propuesta de Claude, \"claude\". «archivo» es solo el nombre (sin carpetas), nunca MEMORY.md.

REGLAS
- No escribas ni modifiques ningún archivo: solo lees y respondes.
- Distingue lo que el usuario dijo o decidió de lo que solo propuso Claude.
- Datos personales: no los copies más allá de lo que ya hay en la memoria."

  hmem() { cat /dev/null $mem/*.md(N) | shasum -a 256 }
  antes=$(hmem)
  claude -p "$prompt" --model sonnet --permission-mode dontAsk --no-session-persistence \
    --add-dir $mem $work \
    --allowedTools Read Glob Grep Agent --disallowedTools Write Edit NotebookEdit Bash \
    < /dev/null > $D/logs/$key-$fecha.out 2>&1
  rc=$?
  if (( rc == 0 )) && grep -q '^# Propuesta de dreaming' $D/logs/$key-$fecha.out; then
    sed -n '/^# Propuesta de dreaming/,$p' $D/logs/$key-$fecha.out > $out
    # Si la memoria cambió mientras Claude trabajaba (p. ej. una sesión abierta), no se aplica nada
    modo_ef=$MODO
    if [[ $(hmem) != $antes ]]; then modo_ef=revisar; echo "  la memoria cambió durante el dreaming: no se aplica nada"; fi
    res=$(python3 $D/dreaming-apply.py $out $mem $modo_ef $D/backups/$key/$(date +%Y-%m-%d_%H%M))
    echo "  $res"
    $CHECK $proj --save >/dev/null
    rm -f $D/$key.force
    nuevas+=(${proj:t})
    echo "  propuesta: $out"
  else
    echo "  ERROR (rc=$rc): no se generó la propuesta; ver $D/logs/$key-$fecha.out. Las sesiones quedan pendientes."
  fi
done

# ── Repaso transversal semanal (solo propone) ──
sem=$D/last-weekly
if [[ $1 != --dry-run && $1 != --init && -z $ONLY ]] && (( ${#memdirs} >= 2 )) && \
   { [[ $1 == --semanal || ! -f $sem ]] || (( $(date +%s) - $(stat -f %m $sem) >= 6*86400 + 43200 )) }; then
  tw=$D/work/transversal/$fecha; rm -rf $tw; mkdir -p $tw
  for g in ~/.claude/CLAUDE.md ~/.claude/AGENTS.md; do [[ -f $g ]] && cp $g $tw/global-${g:t}; done
  outt=$D/propuestas/transversal-$fecha.md
  echo "· Repaso transversal: ${#memdirs} carpetas de memoria → Claude"
  promptt="Eres el repaso SEMANAL transversal de las memorias de Claude Code de todos los proyectos de esta persona.

ENTRADAS (solo lectura)
- Carpetas de memoria, una por proyecto (el nombre de la carpeta padre es la ruta del proyecto con '-' en lugar de '/'):
$(printf '  %s\n' $memdirs)
- Instrucciones globales actuales (si existen): $tw/global-CLAUDE.md y $tw/global-AGENTS.md

TAREA
Si hay mucho que leer, reparte las carpetas entre subagentes (Agent, model \"sonnet\", effort \"medium\"). Busca SOLO lo que se ve al mirar varios proyectos a la vez:
1. Preferencias o correcciones sobre cómo trabajar que se repiten en 2 o más proyectos → candidatas a instrucción global (CLAUDE.md o AGENTS.md), si no están ya.
2. Contradicciones entre proyectos (el mismo hecho con valores distintos: fechas, estados, nombres) → cuál parece más reciente y por qué.
3. Hechos de un proyecto que otro proyecto necesita saber → enlace o memoria sugerida.
4. Memorias duplicadas en varios proyectos.
Exige evidencia: cada punto cita al menos 2 memorias (proyecto/archivo). Nada que se vea mirando un solo proyecto.

RESPUESTA FINAL: solo el informe, en el idioma de las memorias, empezando exactamente por «# Revisión transversal de memorias». Resumen de 3 líneas y luego los puntos numerados por apartado, cada uno con su evidencia y el cambio propuesto (texto exacto). Si no hay nada, dilo. No escribas ni modifiques ningún archivo."
  claude -p "$promptt" --model sonnet --permission-mode dontAsk --no-session-persistence \
    --add-dir $memdirs $tw \
    --allowedTools Read Glob Grep Agent --disallowedTools Write Edit NotebookEdit Bash \
    < /dev/null > $D/logs/transversal-$fecha.out 2>&1
  if (( $? == 0 )) && grep -q '^# Revisión transversal de memorias' $D/logs/transversal-$fecha.out; then
    sed -n '/^# Revisión transversal de memorias/,$p' $D/logs/transversal-$fecha.out > $outt
    touch $sem; nuevas+=(transversal); echo "  propuesta: $outt"
  else
    echo "  ERROR: no se generó el repaso transversal; ver $D/logs/transversal-$fecha.out"
  fi
fi

[[ $1 == --dry-run || $1 == --init || $1 == --semanal || -n $ONLY ]] || touch $stamp
if (( ${#nuevas} )); then
  osascript -e "display notification \"Modo $MODO. Propuestas para: ${(j:, :)nuevas}\" with title \"Dreaming nocturno\" sound name \"default\"" 2>/dev/null
fi
echo "=== $(date '+%H:%M:%S') fin"
