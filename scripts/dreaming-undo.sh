#!/bin/zsh
# dreaming-undo.sh — deshace los cambios que el dreaming aplicó automáticamente.
#
# Uso: dreaming-undo.sh <dir-copia>
#   <dir-copia> es la carpeta que indica la propuesta («Copia de la memoria anterior»),
#   con la forma ~/.claude/dreaming/backups/<clave>/<fecha-hora>/.
#   Restaura esa copia en ~/.claude/projects/<clave>/memory/. Antes guarda el estado actual
#   en <dir-copia>.antes-de-deshacer, por si te arrepientes de deshacer.
set -e
copia=${1:A}
[[ -d $copia ]] || { echo "No existe la copia: $1"; exit 1 }
key=${copia:h:t}
mem=~/.claude/projects/$key/memory
[[ -d ~/.claude/projects/$key ]] || { echo "No encuentro el proyecto $key"; exit 1 }
seg=$copia.antes-de-deshacer
rm -rf $seg; mkdir -p $seg
[[ -d $mem ]] && cp -R $mem/. $seg/
rm -rf $mem; mkdir -p $mem
cp -R $copia/. $mem/
echo "Memoria de $key restaurada desde $copia."
echo "El estado anterior a deshacer está en $seg"
