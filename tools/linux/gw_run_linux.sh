#!/bin/bash
# Runs the demo's autotest on the Ubuntu VM with the probe helper. From the laptop:
#   bash tools/push_linux.sh && bash $GM_LINUX source/GMWindow_gml/GMWindow.yyp GMWindow
#   ssh ubuntuvm 'bash ~/Github/GMWindow/tools/linux/gw_run_linux.sh [-NoHelper]'
# It moves the mouse on that desktop and puts everything back when it ends (nothing is written to the settings).
export DISPLAY=${DISPLAY:-:0} XAUTHORITY=${XAUTHORITY:-/run/user/$(id -u)/gdm/Xauthority} XDG_RUNTIME_DIR=/run/user/$(id -u) DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u)/bus
D="$(cd "$(dirname "$0")" && pwd)"; S=~/.config/GMWindow
# one game at a time on this desktop: wait (up to 20 min) for another session's run to end
for i in $(seq 240); do { pgrep -x lxrun >/dev/null || [ "$(cut -d. -f1 /proc/loadavg)" -ge 4 ]; } || break; [ "$i" = 1 ] && echo "waiting for another lxrun / a quieter machine"; sleep 5; done
rm -f $S/gmwindow_autotest* $S/gmwindow_probe* $S/gmwindow_desktop*; H=""
[ "$1" = -NoHelper ] || { python3 "$D/gw_probe_helper.py" --minutes 8 > /tmp/gww_helper.log 2>&1 </dev/null & H=$!; }
LXRUN_TIMEOUT=${LXRUN_TIMEOUT:-480} lxrun GMWindow GMWINDOW_AUTOTEST=1
[ -n "$H" ] && { kill $H 2>/dev/null; echo "== helper"; cat /tmp/gww_helper.log; }
cat $S/gmwindow_autotest_crash.txt 2>/dev/null; ls $S
