#!/bin/zsh
# install.sh — instala (o actualiza) el dreaming nocturno en macOS.
#
# Uso: install.sh --mode revisar|intermedio|automatico [--hour N]
#      install.sh --uninstall
#   --mode (obligatorio la primera vez; después se puede cambiar volviendo a ejecutarlo):
#     revisar     → todo se propone; nada cambia sin tu aprobación
#     intermedio  → aplica solo memorias nuevas basadas en lo que dijiste o decidiste;
#                   correcciones, borrados y recomendaciones de Claude esperan tu revisión
#     automatico  → aplica todos los cambios
#   En los modos que aplican cambios, siempre se hace antes una copia y se puede deshacer
#   con dreaming-undo.sh.
#   Copia los scripts a ~/.claude/dreaming/ y crea la tarea de launchd
#   com.<usuario>.dreaming-nightly, que se ejecuta cada día a la hora N (por defecto 3:00)
#   y al iniciar sesión, para recuperar una noche perdida si el Mac estaba apagado.
#   La instalación NO lanza un dreaming en el momento: el primero será a la hora programada.
set -e
here=${0:A:h}
D=~/.claude/dreaming
label=com.${USER}.dreaming-nightly
plist=~/Library/LaunchAgents/$label.plist
hour=3
mode=
while (( $# )); do
  case $1 in
    --hour) hour=$2; shift 2;;
    --mode) mode=$2; shift 2;;
    --uninstall)
      launchctl bootout gui/$(id -u)/$label 2>/dev/null || true
      rm -f $plist; echo "Tarea $label desinstalada. Los estados y propuestas siguen en $D."; exit 0;;
    *) echo "Opción desconocida: $1"; exit 1;;
  esac
done
[[ -z $mode && -f $D/config ]] && mode=$(sed -n 's/^MODO=//p' $D/config)
case $mode in
  revisar|intermedio|automatico) ;;
  *) echo "Falta --mode: elige revisar, intermedio o automatico (ver la cabecera de install.sh)."; exit 1;;
esac
command -v claude >/dev/null || { echo "No encuentro el comando claude (Claude Code) en el PATH."; exit 1 }

mkdir -p $D/propuestas $D/logs $D/work ~/Library/LaunchAgents
for f in dreaming-check.sh dreaming-extract.py dreaming-nightly.sh dreaming-apply.py dreaming-undo.sh; do
  cp $here/$f $D/; chmod +x $D/$f
done
print "MODO=$mode" > $D/config
# Marca de «ya ejecutado»: evita que la carga de la tarea lance un dreaming ahora mismo
[[ -f $D/last-nightly ]] || touch $D/last-nightly

cat > $plist <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key><string>$label</string>
	<key>ProgramArguments</key>
	<array><string>/bin/zsh</string><string>$D/dreaming-nightly.sh</string></array>
	<key>EnvironmentVariables</key>
	<dict><key>DREAM_HOUR</key><string>$hour</string></dict>
	<!-- Cada día a las $hour:00; si el Mac está dormido, al despertar -->
	<key>StartCalendarInterval</key>
	<dict><key>Hour</key><integer>$hour</integer><key>Minute</key><integer>0</integer></dict>
	<!-- Al iniciar sesión: recupera la noche perdida (el script no repite si ya se hizo) -->
	<key>RunAtLoad</key><true/>
	<key>StandardOutPath</key><string>$D/logs/launchd.log</string>
	<key>StandardErrorPath</key><string>$D/logs/launchd.log</string>
	<key>LowPriorityIO</key><true/>
	<key>Nice</key><integer>10</integer>
</dict>
</plist>
EOF
plutil -lint $plist >/dev/null
launchctl bootout gui/$(id -u)/$label 2>/dev/null || true
launchctl bootstrap gui/$(id -u) $plist
echo "Instalado: $label, cada día a las $hour:00, modo «$mode». Scripts en $D, propuestas en $D/propuestas/."
echo "Prueba sin coste: $D/dreaming-nightly.sh --dry-run && tail $D/logs/\$(date +%Y-%m).log"
