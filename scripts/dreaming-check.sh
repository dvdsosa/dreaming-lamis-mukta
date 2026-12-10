#!/bin/zsh
# dreaming-check.sh — ¿ha cambiado algo desde el último "dreaming" de un proyecto?
#
# Uso:
#   dreaming-check.sh <carpeta-del-proyecto>            # informe de cambios
#   dreaming-check.sh <carpeta-del-proyecto> --sessions # "ruta byte-inicial" de cada sesión nueva o cambiada
#   dreaming-check.sh <carpeta-del-proyecto> --save     # guarda el estado actual (tras un dreaming)
#
# Qué compara (huellas SHA-256 y lista de sesiones):
#   1. memoria  : contenido de ~/.claude/projects/<proyecto>/memory/*.md
#   2. sesiones : una línea por transcripción (*.jsonl) con nombre, tamaño y fecha,
#                 para saber EXACTAMENTE qué sesiones son nuevas o han crecido
#   3. proyecto : ruta, tamaño y fecha de modificación de cada archivo del proyecto
#                 (no lee el contenido: un cambio de archivo cambia su tamaño o su fecha)
# Las sesiones modificadas hace menos de ACTIVE_MIN minutos se consideran activas y se
# dejan para la siguiente vez (no tiene sentido consolidar una conversación a medias).
# Estado en ~/.claude/dreaming/<proyecto>.state y <proyecto>.sessions (fuera de memory/).
set -e
ACTIVE_MIN=${ACTIVE_MIN:-60}
proj=${1:A}
[[ -d $proj ]] || { echo "No existe: $1"; exit 1 }
# Claude Code nombra la carpeta con la ruta en NFC y cada carácter no alfanumérico → '-'
key=$(python3 -c 'import sys,re,unicodedata;print(re.sub(r"[^A-Za-z0-9]","-",unicodedata.normalize("NFC",sys.argv[1])))' "$proj")
cc=~/.claude/projects/$key
[[ -d $cc ]] || { echo "Sin carpeta de Claude Code para $proj ($cc)"; exit 1 }
state=~/.claude/dreaming/$key.state
sesfile=~/.claude/dreaming/$key.sessions

h_mem=$(cat /dev/null $cc/memory/*.md(N) | shasum -a 256 | cut -c1-16)
[[ $2 == --sessions ]] || h_pro=$(cd $proj && find . -type f ! -name .DS_Store -print0 | sort -z | xargs -0 stat -f '%N %z %m' | shasum -a 256 | cut -c1-16)
now=$(date +%s)
cur=$(for f in $cc/*.jsonl(N); do stat -f '%N %z %m' $f; done)

# Sesiones nuevas o cambiadas desde el último --save, excluyendo las activas
changed=()
offsets=()
active=()
while read -r f z m; do
  [[ -z $f ]] && continue
  if [[ -f $sesfile ]] && grep -qxF "$f $z $m" $sesfile; then continue; fi
  if (( now - m < ACTIVE_MIN*60 )); then active+=($f); continue; fi
  changed+=($f)
  prev=0; [[ -f $sesfile ]] && prev=$(grep -F "$f " $sesfile | head -1 | awk '{print $2}')
  offsets+=(${prev:-0})
done <<< "$cur"

# --sessions: "ruta byte-desde-el-que-leer" (lo anterior ya se consolidó)
if [[ $2 == --sessions ]]; then for i in {1..${#changed}}; do (( ${#changed} )) && echo "${changed[$i]} ${offsets[$i]}"; done; exit 0; fi

if [[ $2 == --save ]]; then
  printf 'fecha="%s"\nmemoria=%s\nproyecto=%s\n' "$(date '+%Y-%m-%d %H:%M')" $h_mem $h_pro > $state
  # Las sesiones activas no se dan por consolidadas: se conserva su línea anterior (si la había)
  tmp=$(mktemp)
  while read -r f z m; do
    [[ -z $f ]] && continue
    if (( now - m < ACTIVE_MIN*60 )); then
      [[ -f $sesfile ]] && { grep -F "$f " $sesfile | head -1 >> $tmp || true }
    else echo "$f $z $m" >> $tmp; fi
  done <<< "$cur"
  mv $tmp $sesfile
  echo "Estado guardado ($(date '+%Y-%m-%d %H:%M')): $(grep -c . $sesfile) sesiones registradas."; exit 0
fi

[[ -f $state ]] || { echo "Nunca se ha hecho dreaming en este proyecto: conviene hacerlo."; exit 2 }
source $state
echo "Último dreaming: $fecha"
cambios=0
[[ $h_mem != $memoria ]]  && { echo "· La memoria ha cambiado"; cambios=$((cambios+1)) }
[[ $h_pro != $proyecto ]] && { echo "· Han cambiado archivos del proyecto"; cambios=$((cambios+1)) }
if (( ${#changed} )); then
  echo "· Sesiones nuevas o cambiadas para el dreaming (${#changed}):"; printf '    %s\n' ${changed:t}
  cambios=$((cambios+1))
fi
(( ${#active} )) && { echo "· Sesiones activas (se dejan para la próxima vez):"; printf '    %s\n' ${active:t} }
dias=$(( (now - $(date -j -f '%Y-%m-%d %H:%M' "$fecha" +%s)) / 86400 ))
echo "Días desde el último dreaming: $dias"
if (( ${#changed} )); then echo "→ Hay sesiones que consolidar: hacer dreaming SOLO de esas ${#changed}."; exit 10
elif (( cambios > 0 || dias >= 30 )); then echo "→ Sin sesiones nuevas; cambios menores. Puede esperar."; exit 0
else echo "→ Nada ha cambiado: no hace falta dreaming."; exit 0; fi
