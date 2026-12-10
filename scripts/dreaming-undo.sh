#!/bin/zsh
# dreaming-undo.sh — deshace los cambios que el dreaming aplicó automáticamente.
#
# Uso: dreaming-undo.sh <dir-copia>
#   <dir-copia> es la carpeta que indica la propuesta («Copia de la memoria anterior»),
#   con la forma ~/.claude/dreaming/backups/<clave>/<fecha-hora>/.
#   Restaura esa copia en ~/.claude/projects/<clave>/memory/. Antes guarda el estado actual
#   en <dir-copia>.antes-de-deshacer, por si te arrepientes de deshacer. Si la copia tiene
#   MANIFEST.sha256, se verifica antes y, si algo no cuadra, no se restaura nada.
set -e
copia=${1:A}
[[ -d $copia ]] || { echo "No existe la copia: $1"; exit 1 }
key=${copia:h:t}
mem=~/.claude/projects/$key/memory
[[ -d ~/.claude/projects/$key ]] || { echo "No encuentro el proyecto $key"; exit 1 }
# Verificar la copia con su manifiesto (si lo tiene) antes de tocar nada
if [[ -f $copia/MANIFEST.sha256 ]]; then
  (cd $copia && shasum -a 256 -c --quiet MANIFEST.sha256) || { echo "La copia no coincide con su manifiesto: no se restaura nada."; exit 1 }
  echo "Copia verificada con su manifiesto SHA-256."
fi
seg=$copia.antes-de-deshacer
rm -rf $seg; mkdir -p $seg
[[ -d $mem ]] && cp -R $mem/. $seg/
rm -rf $mem; mkdir -p $mem
cp -R $copia/. $mem/
rm -f $mem/MANIFEST.sha256
echo "Memoria de $key restaurada desde $copia."
echo "El estado anterior a deshacer está en $seg"
