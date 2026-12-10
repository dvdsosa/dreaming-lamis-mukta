#!/bin/zsh
# install.sh — install (or update) nightly dreaming on macOS.
#
# Usage: install.sh --mode review|intermediate|automatic [--hour N]
#        install.sh --uninstall
#   --mode (required the first time; run again with another mode to change it):
#     review        → everything is proposed; nothing changes without your approval
#     intermediate  → applies only new memories based on what you said or decided;
#                     corrections, deletions and Claude's recommendations wait for review
#     automatic     → applies every change
#   Whenever changes are applied, a verified backup is made first and
#   dreaming-undo.sh can restore it.
#   Copies the scripts to ~/.claude/dreaming/ and creates the launchd job
#   com.<user>.dreaming-nightly, which runs every day at hour N (default 3:00) and at
#   login, to catch up on a missed night if the Mac was off.
#   Installing does NOT start a dreaming run now: the first one is at the scheduled time.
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
      rm -f $plist; echo "Job $label uninstalled. State and proposals remain in $D."; exit 0;;
    *) echo "Unknown option: $1"; exit 1;;
  esac
done
[[ -z $mode && -f $D/config ]] && mode=$(sed -n 's/^MODE=//p' $D/config)
case $mode in
  review|intermediate|automatic) ;;
  *) echo "Missing --mode: choose review, intermediate or automatic (see the header of install.sh)."; exit 1;;
esac
[[ $(uname) == Darwin ]] || { echo "The nightly job uses launchd and needs macOS. Manual dreaming works anywhere."; exit 1 }
command -v claude >/dev/null || { echo "Claude Code (the claude command) is not on the PATH."; exit 1 }

mkdir -p $D/proposals $D/logs $D/work ~/Library/LaunchAgents
for f in dreaming-check.sh dreaming-extract.py dreaming-nightly.sh dreaming-apply.py dreaming-undo.sh; do
  cp $here/$f $D/; chmod +x $D/$f
done
print "MODE=$mode" > $D/config
# «Already ran» stamp: stops the job load from starting a dreaming run right now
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
	<!-- Every day at $hour:00; if the Mac is asleep, on wake -->
	<key>StartCalendarInterval</key>
	<dict><key>Hour</key><integer>$hour</integer><key>Minute</key><integer>0</integer></dict>
	<!-- At login: catches up on a missed night (the script never repeats a run) -->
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
echo "Installed: $label, every day at $hour:00, mode «$mode». Scripts in $D, proposals in $D/proposals/."
echo "Free check: $D/dreaming-nightly.sh --dry-run && tail $D/logs/\$(date +%Y-%m).log"
