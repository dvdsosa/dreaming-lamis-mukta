#!/bin/zsh
# dreaming-undo.sh — undo the changes a dreaming run applied on its own.
#
# Usage: dreaming-undo.sh <backup-dir>
#   <backup-dir> is the folder named in the proposal («Backup of the previous memory»),
#   shaped like ~/.claude/dreaming/backups/<key>/<date_time>/.
#   Restores it into ~/.claude/projects/<key>/memory/. First it saves the current state in
#   <backup-dir>.before-undo, in case you regret the undo. If the backup has a
#   MANIFEST.sha256 it is verified first and, if anything does not match, nothing is restored.
set -e
sha256() { if command -v shasum >/dev/null; then shasum -a 256 "$@"; else sha256sum "$@"; fi }
backup=${1:A}
[[ -d $backup ]] || { echo "Backup not found: $1"; exit 1 }
key=${backup:h:t}
mem=~/.claude/projects/$key/memory
[[ -d ~/.claude/projects/$key ]] || { echo "Project not found: $key"; exit 1 }
if [[ -f $backup/MANIFEST.sha256 ]]; then
  (cd $backup && sha256 -c --quiet MANIFEST.sha256) || { echo "The backup does not match its manifest: nothing restored."; exit 1 }
  echo "Backup verified against its SHA-256 manifest."
fi
safety=$backup.before-undo
rm -rf $safety; mkdir -p $safety
[[ -d $mem ]] && cp -R $mem/. $safety/
rm -rf $mem; mkdir -p $mem
cp -R $backup/. $mem/
rm -f $mem/MANIFEST.sha256
echo "Memory of $key restored from $backup."
echo "The state before the undo is in $safety"
