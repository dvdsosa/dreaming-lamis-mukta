#!/bin/zsh
# dreaming-check.sh — has anything changed since a project's last "dreaming"?
#
# Usage:
#   dreaming-check.sh <project-folder>             # change report
#   dreaming-check.sh <project-folder> --sessions  # "path start-byte" of each new or changed session
#   dreaming-check.sh <project-folder> --save      # record the current state (after a dreaming run)
#
# What it compares (SHA-256 fingerprints and a session list):
#   1. memory   : contents of ~/.claude/projects/<project>/memory/*.md
#   2. sessions : one line per transcript (*.jsonl) with name, size and date, to know
#                 EXACTLY which sessions are new or have grown, and from which byte
#   3. project  : path, size and modification time of every project file
#                 (contents are not read: a changed file changes its size or date)
# Sessions modified less than ACTIVE_MIN minutes ago count as active and are left for
# next time (there is no point consolidating a conversation halfway through).
# State lives in ~/.claude/dreaming/<key>.state and <key>.sessions (outside memory/).
set -e
# Portable across macOS and Linux: zsh builtins instead of BSD/GNU stat and date
zmodload -F zsh/stat b:zstat
zmodload zsh/datetime
sha256() { if command -v shasum >/dev/null; then shasum -a 256; else sha256sum; fi }
# "path size mtime" of a file (the link itself, not its target)
fline() { local -A st; zstat -L -H st -- $1 && print -r -- "$1 $st[size] $st[mtime]" }
ACTIVE_MIN=${ACTIVE_MIN:-60}
proj=${1:A}
[[ -d $proj ]] || { echo "Not found: $1"; exit 1 }
# Claude Code names the folder after the NFC path with every non-alphanumeric char → '-'
key=$(python3 -c 'import sys,re,unicodedata;print(re.sub(r"[^A-Za-z0-9]","-",unicodedata.normalize("NFC",sys.argv[1])))' "$proj")
cc=~/.claude/projects/$key
[[ -d $cc ]] || { echo "No Claude Code folder for $proj ($cc)"; exit 1 }
state=~/.claude/dreaming/$key.state
sesfile=~/.claude/dreaming/$key.sessions

h_mem=$(cat /dev/null $cc/memory/*.md(N) | sha256 | cut -c1-16)
[[ $2 == --sessions ]] || h_pro=$(cd $proj && find . -type f ! -name .DS_Store -print0 | sort -z | while IFS= read -r -d '' f; do fline $f; done | sha256 | cut -c1-16)
now=$EPOCHSECONDS
cur=$(for f in $cc/*.jsonl(N); do fline $f; done)

# Sessions new or changed since the last --save, excluding active ones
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

# --sessions: "path byte-to-read-from" (everything before it was already consolidated)
if [[ $2 == --sessions ]]; then for i in {1..${#changed}}; do (( ${#changed} )) && echo "${changed[$i]} ${offsets[$i]}"; done; exit 0; fi

if [[ $2 == --save ]]; then
  printf 'date="%s"\nmemory=%s\nproject=%s\n' "$(date '+%Y-%m-%d %H:%M')" $h_mem $h_pro > $state
  # Active sessions are not marked as consolidated: keep their previous line (if any)
  tmp=$(mktemp)
  while read -r f z m; do
    [[ -z $f ]] && continue
    if (( now - m < ACTIVE_MIN*60 )); then
      [[ -f $sesfile ]] && { grep -F "$f " $sesfile | head -1 >> $tmp || true }
    else echo "$f $z $m" >> $tmp; fi
  done <<< "$cur"
  mv $tmp $sesfile
  echo "State saved ($(date '+%Y-%m-%d %H:%M')): $(grep -c . $sesfile) sessions recorded."; exit 0
fi

[[ -f $state ]] || { echo "This project has never been dreamed: worth doing."; exit 2 }
source $state
echo "Last dreaming: $date"
changes=0
[[ $h_mem != $memory ]]  && { echo "· The memory has changed"; changes=$((changes+1)) }
[[ $h_pro != $project ]] && { echo "· Project files have changed"; changes=$((changes+1)) }
if (( ${#changed} )); then
  echo "· New or changed sessions to dream (${#changed}):"; printf '    %s\n' ${changed:t}
  changes=$((changes+1))
fi
(( ${#active} )) && { echo "· Active sessions (left for next time):"; printf '    %s\n' ${active:t} }
strftime -r -s last_ts '%Y-%m-%d %H:%M' "$date"
days=$(( (now - last_ts) / 86400 ))
echo "Days since the last dreaming: $days"
if (( ${#changed} )); then echo "→ Sessions to consolidate: dream ONLY those ${#changed}."; exit 10
elif (( changes > 0 || days >= 30 )); then echo "→ No new sessions; minor changes. It can wait."; exit 0
else echo "→ Nothing has changed: no dreaming needed."; exit 0; fi
