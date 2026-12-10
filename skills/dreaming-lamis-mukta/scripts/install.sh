#!/bin/zsh
# install.sh — install (or update) nightly dreaming on macOS, Linux or WSL.
#
# Usage: install.sh --mode review|intermediate|automatic [--hour N] [--wsl-task|--no-wsl-task]
#        install.sh --uninstall
#   --mode (required the first time; run again with another mode to change it):
#     review        → everything is proposed; nothing changes without your approval
#     intermediate  → applies only new memories based on what you said or decided;
#                     corrections, deletions and Claude's recommendations wait for review
#     automatic     → applies every change
#   Whenever changes are applied, a verified backup is made first and
#   dreaming-undo.sh can restore it.
#   Copies the scripts to ~/.claude/dreaming/ and schedules them every day at hour N
#   (default 3:00), catching up on a missed night:
#     macOS → launchd job com.<user>.dreaming-nightly (runs on wake and at login too)
#     Linux → systemd user timer dreaming-nightly.timer (Persistent=true: a missed run
#             happens at the next start-up); lingering is enabled so it runs without a login
#     WSL   → the same systemd timer; WSL is off when nothing uses it, so --wsl-task also
#             adds a Windows Task Scheduler task that starts WSL at hour N (or as soon as
#             Windows is on after a missed start) and runs the job. The choice is remembered.
#   Installing does NOT start a dreaming run now: the first one is at the scheduled time.
set -e
here=${0:A:h}
D=~/.claude/dreaming
hour=
mode=
wsl_task=
label=com.${USER}.dreaming-nightly                       # macOS launchd
plist=~/Library/LaunchAgents/$label.plist
unit=dreaming-nightly                                    # Linux systemd user units
udir=${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user
wtask='Claude Code dreaming (WSL)'                       # Windows Task Scheduler (WSL)

os=linux
[[ $(uname) == Darwin ]] && os=macos
if [[ $os == linux ]] && { [[ -n $WSL_DISTRO_NAME ]] || grep -qi microsoft /proc/sys/kernel/osrelease 2>/dev/null }; then os=wsl; fi
winps() { powershell.exe -NoProfile -NonInteractive -Command "$1" }

uninstall() {
  case $os in
    macos)
      launchctl bootout gui/$(id -u)/$label 2>/dev/null || true
      rm -f $plist; echo "Job $label uninstalled.";;
    *)
      systemctl --user disable --now $unit.timer 2>/dev/null || true
      rm -f $udir/$unit.timer $udir/$unit.service
      systemctl --user daemon-reload 2>/dev/null || true
      echo "Timer $unit.timer uninstalled."
      if [[ $os == wsl ]]; then
        winps "Unregister-ScheduledTask -TaskName '$wtask' -Confirm:\$false -ErrorAction SilentlyContinue" >/dev/null 2>&1 || true
        echo "Windows task «$wtask» removed (if it existed)."
      fi;;
  esac
  echo "State and proposals remain in $D."
}

while (( $# )); do
  case $1 in
    --hour) hour=$2; shift 2;;
    --mode) mode=$2; shift 2;;
    --wsl-task) wsl_task=yes; shift;;
    --no-wsl-task) wsl_task=no; shift;;
    --uninstall) uninstall; exit 0;;
    *) echo "Unknown option: $1"; exit 1;;
  esac
done
# Anything not given keeps its previous value
if [[ -f $D/config ]]; then
  [[ -z $mode ]] && mode=$(sed -n 's/^MODE=//p' $D/config)
  [[ -z $hour ]] && hour=$(sed -n 's/^DREAM_HOUR=//p' $D/config)
  [[ -z $wsl_task ]] && wsl_task=$(sed -n 's/^WSL_TASK=//p' $D/config)
fi
hour=${hour:-3}
wsl_task=${wsl_task:-no}
case $mode in
  review|intermediate|automatic) ;;
  *) echo "Missing --mode: choose review, intermediate or automatic (see the header of install.sh)."; exit 1;;
esac
[[ $hour == <0-23> ]] || { echo "--hour must be a whole number from 0 to 23."; exit 1 }
hour=$(( 10#$hour ))
command -v claude >/dev/null || { echo "Claude Code (the claude command) is not on the PATH."; exit 1 }
command -v python3 >/dev/null || { echo "Python 3 (python3) is not on the PATH."; exit 1 }
if [[ $os != macos ]]; then
  systemctl --user show-environment >/dev/null 2>&1 || {
    echo "The nightly job needs a systemd user session, and there is none."
    [[ $os == wsl ]] && echo "On WSL, enable systemd: add «[boot]» and «systemd=true» to /etc/wsl.conf, then run «wsl --shutdown» in Windows and open WSL again."
    exit 1 }
fi

mkdir -p $D/proposals $D/logs $D/work
for f in dreaming-check.sh dreaming-extract.py dreaming-nightly.sh dreaming-apply.py dreaming-undo.sh; do
  cp $here/$f $D/; chmod +x $D/$f
done
{ print "MODE=$mode"; print "DREAM_HOUR=$hour"; [[ $os == wsl ]] && print "WSL_TASK=$wsl_task" } > $D/config
# «Already ran» stamp: stops the job load from starting a dreaming run right now
[[ -f $D/last-nightly ]] || touch $D/last-nightly
zsh_bin=$(command -v zsh)

if [[ $os == macos ]]; then
  mkdir -p ~/Library/LaunchAgents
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
else
  mkdir -p $udir
  cat > $udir/$unit.service <<EOF
[Unit]
Description=Nightly dreaming of Claude Code memories

[Service]
Type=oneshot
ExecStart=$zsh_bin $D/dreaming-nightly.sh
Nice=10
IOSchedulingClass=idle
StandardOutput=append:$D/logs/systemd.log
StandardError=append:$D/logs/systemd.log
EOF
  cat > $udir/$unit.timer <<EOF
[Unit]
Description=Nightly dreaming of Claude Code memories, every day at $hour:00

[Timer]
OnCalendar=*-*-* $(printf %02d $hour):00:00
# A run missed while the computer (or WSL) was off happens at the next start-up;
# the script never repeats a run
Persistent=true
OnStartupSec=5min

[Install]
WantedBy=timers.target
EOF
  systemctl --user daemon-reload
  systemctl --user enable --now $unit.timer >/dev/null 2>&1
  systemctl --user restart $unit.timer
  echo "Installed: $unit.timer, every day at $hour:00, mode «$mode». Scripts in $D, proposals in $D/proposals/."
  # Lingering keeps the user's systemd running without an open session, so a run is not
  # killed when the last terminal closes
  if [[ $(loginctl show-user $USER -p Linger --value 2>/dev/null) != yes ]]; then
    loginctl enable-linger $USER 2>/dev/null && echo "Lingering enabled for $USER." \
      || echo "NOTE: could not enable lingering; run «sudo loginctl enable-linger $USER» so a run is not stopped when you close the last terminal."
  fi

  if [[ $os == wsl ]]; then
    if [[ $wsl_task == yes ]]; then
      # conhost --headless: no console window opens at night. DREAM_WAIT=1: if the systemd
      # timer is already running the job, wait for it, which keeps WSL on until it ends.
      targs="--headless wsl.exe -d \"$WSL_DISTRO_NAME\" -u $USER --exec /usr/bin/env DREAM_WAIT=1 $zsh_bin $D/dreaming-nightly.sh"
      winps "
\$a = New-ScheduledTaskAction -Execute 'conhost.exe' -Argument '$targs'
\$t = New-ScheduledTaskTrigger -Daily -At '$(printf %02d $hour):00'
\$s = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Hours 4)
Register-ScheduledTask -TaskName '$wtask' -Description 'Starts WSL and runs the nightly dreaming of Claude Code memories (dreaming-lamis-mukta).' -Action \$a -Trigger \$t -Settings \$s -Force | Out-Null" \
        && echo "Windows task «$wtask» installed: starts WSL ($WSL_DISTRO_NAME) every day at $hour:00, or as soon as Windows is on after a missed start." \
        || { echo "ERROR: could not create the Windows task. The systemd timer is installed and will catch up whenever WSL starts."; exit 1 }
    else
      winps "Unregister-ScheduledTask -TaskName '$wtask' -Confirm:\$false -ErrorAction SilentlyContinue" >/dev/null 2>&1 || true
      echo "NOTE (WSL): WSL is off when nothing uses it, so the run usually happens the next time you open WSL."
      echo "      To start WSL at $hour:00 from Windows, run install.sh again with --wsl-task."
    fi
  fi
fi
echo "Free check: $D/dreaming-nightly.sh --dry-run && tail $D/logs/\$(date +%Y-%m).log"
