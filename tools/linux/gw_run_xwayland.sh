#!/bin/bash
# Runs the demo's autotest under XWayland: a GNOME Wayland shell nested in a window on the X desktop, with its own D-Bus
# session, settings kept in memory and temporary folders (nothing it does outlives the run). Same compile step as gw_run_linux.sh.
# Usage (on the VM): bash gw_run_xwayland.sh [WxH, default 1800x1000] [number of monitors, default 1] [-NoHelper]
export DISPLAY=:0 XAUTHORITY=/run/user/$(id -u)/gdm/Xauthority XDG_RUNTIME_DIR=/run/user/$(id -u)
D="$(cd "$(dirname "$0")" && pwd)"; S=~/.config/GMWindow; T=$(mktemp -d); SIZE=${1:-1800x1000}; N=${2:-1}
for i in $(seq 240); do { pgrep -x lxrun >/dev/null || [ "$(cut -d. -f1 /proc/loadavg)" -ge 4 ]; } || break; [ "$i" = 1 ] && echo "waiting for another lxrun / a quieter machine"; sleep 5; done
cat > $T/in.sh <<'I'
# without GIO_USE_*, the shell waits up to 25 s for each of GNOME's disk services, which have no session to run in
GIO_USE_VFS=local GIO_USE_VOLUME_MONITOR=unix NO_AT_BRIDGE=1 XWAYLAND_NO_GLAMOR=1 gnome-shell --nested --wayland --wayland-display=gww-wl > $T/shell.log 2>&1 &
SH=$!; IN=
for i in $(seq 120); do IN=$(grep -o "Using public X11 display :[0-9]*" $T/shell.log | grep -o ":[0-9]*"); [ -n "$IN" ] && break; sleep 0.5; done; sleep 5
XW=$(ls -t $XDG_RUNTIME_DIR/.mutter-Xwaylandauth.* 2>/dev/null | head -1)
cat $XAUTHORITY > $T/auth; [ -n "$XW" ] && XAUTHORITY=$T/auth xauth merge $XW 2>/dev/null
# XWayland answers only once the shell has finished loading: about 25 s. Some starts never finish: give up after a minute
for i in $(seq 6); do XR=$(XAUTHORITY=$T/auth DISPLAY=$IN timeout 10 xrandr 2>/dev/null); [ -n "$XR" ] && break; kill -0 $SH 2>/dev/null || break; sleep 1; done
echo "the shell took ${SECONDS} s to load"
# its window: the inner one of the two called gnome-shell (the other is the frame around it)
WID=$(xwininfo -root -tree | awk '/"gnome-shell"/ && match($0,/ [0-9]+x[0-9]+\+/) {split(substr($0,RSTART+1,RLENGTH-2),d,"x"); a=d[1]*d[2]; if (!m || a<m) {m=a; w=$1}} END {print w}')
[ -n "$XR" ] && [ -n "$WID" ] || { kill -9 $SH; wait $SH 2>/dev/null; rm -f $XW; exit 77; }
for i in $(seq 40); do xwininfo -id $WID | grep -q IsViewable && break; sleep 0.5; done; sleep 2
export XAUTHORITY=$T/auth
echo "nested shell on $IN"; echo "$XR" | grep -E "^Screen| connected"
OX=$(xwininfo -id $WID | awk '/Absolute upper-left X/{print $4}'); OY=$(xwininfo -id $WID | awk '/Absolute upper-left Y/{print $4}')
echo "its window $WID at $OX,$OY"; xwininfo -id $WID | grep -E "Width|Height|IsView"
[ "$NOHELPER" = 1 ] || { DISPLAY=$IN GDK_BACKEND=x11 XDG_CONFIG_HOME= python3 $D/gw_probe_helper.py --outer :0 --outer-x $OX --outer-y $OY --minutes 14 > $T/helper.log 2>&1 & H=$!; }
sleep 5   # a fresh GNOME session opens in its overview, which takes the clicks and the focus: leave it
gdbus call --session -d org.gnome.Shell -o /org/gnome/Shell -m org.freedesktop.DBus.Properties.Set org.gnome.Shell OverviewActive '<false>'
sleep 2; cd ~/run/GMWindow && env -u XDG_CONFIG_HOME -u XDG_DATA_HOME DISPLAY=$IN WAYLAND_DISPLAY=gww-wl GMWINDOW_AUTOTEST=1 LD_LIBRARY_PATH="$PWD/assets:/opt/gmrunner-libs" timeout -k 5 600 ./GMWindow > ~/run/GMWindow.xwl.log 2>&1
echo "exit code: $?"
[ -n "$H" ] && kill $H 2>/dev/null
kill $SH; for i in $(seq 20); do kill -0 $SH 2>/dev/null || break; sleep 0.5; done; kill -9 $SH 2>/dev/null; wait $SH 2>/dev/null; rm -f $XW; exit 0
I
rm -f $S/gmwindow_autotest* $S/gmwindow_probe* $S/gmwindow_desktop*
export D T NOHELPER=0; [ "$3" = -NoHelper ] && NOHELPER=1
for try in $(seq 8); do
  rm -rf $T/cfg $T/data $T/cache; mkdir -p $T/cfg $T/data $T/cache
  XDG_CONFIG_HOME=$T/cfg XDG_DATA_HOME=$T/data XDG_CACHE_HOME=$T/cache GSETTINGS_BACKEND=memory MUTTER_DEBUG_DUMMY_MODE_SPECS=$SIZE MUTTER_DEBUG_NUM_DUMMY_MONITORS=$N \
    dbus-run-session -- bash $T/in.sh 2>/dev/null; [ $? = 77 ] || break
  echo "nested shell start $try failed"; sleep 2
done
cat $S/gmwindow_autotest_log.txt; echo "== helper"; cat $T/helper.log 2>/dev/null; cat $S/gmwindow_autotest_crash.txt 2>/dev/null
echo "== shell"; grep -vi "gvfs\|geoclue" $T/shell.log | tail -5
rm -rf $T
