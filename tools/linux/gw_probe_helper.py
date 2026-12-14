#!/usr/bin/env python3
# GMWindow autotest probe helper (Linux, X11). Runs on the desktop beside the game and does what a person would: shows
# a green backdrop behind the game, reads screen pixels, clicks, presses the test hotkey, drags the window, drops files
# on it from another program and pushes the mouse against a confined area.
# Protocol: see scripts/scr_gw_demo_checks. The game writes <save>/gmwindow_probe_req.txt, this answers in
# <save>/gmwindow_probe_res.txt.
# Needs python3 with GTK 3 (python3-gi, gir1.2-gtk-3.0) and libXtst.so.6. It moves the real mouse pointer.
# Usage: gw_probe_helper.py [--save <folder>] [--log <file>] [--minutes 10]
import argparse, ctypes, os, subprocess, time
import gi
gi.require_version('Gtk', '3.0')
gi.require_version('Gdk', '3.0')
gi.require_version('GdkX11', '3.0')
from gi.repository import Gtk, Gdk, GdkX11, GLib

ap = argparse.ArgumentParser()
ap.add_argument('--save', default=os.path.expanduser('~/.config/GMWindow'))
ap.add_argument('--log', default='')
ap.add_argument('--minutes', type=float, default=10)
# testing inside a nested Wayland shell (gw_run_xwayland.sh): GTK runs on the nested XWayland display; the mouse, the
# keys and the pixels go through the outer X display, where the nested monitor is a window at this place
ap.add_argument('--outer', default='', help='outer display, e.g. :0')
ap.add_argument('--outer-x', type=int, default=0)
ap.add_argument('--outer-y', type=int, default=0)
A = ap.parse_args()
OX, OY = A.outer_x, A.outer_y
os.makedirs(A.save, exist_ok=True)
REQ, RES = (os.path.join(A.save, 'gmwindow_probe_%s.txt' % n) for n in ('req', 'res'))
for f in (REQ, RES):
    if os.path.exists(f): os.remove(f)

X = ctypes.CDLL('libX11.so.6'); T = ctypes.CDLL('libXtst.so.6')
X.XOpenDisplay.restype = ctypes.c_void_p; X.XOpenDisplay.argtypes = [ctypes.c_char_p]
D = ctypes.c_void_p(X.XOpenDisplay(A.outer.encode() if A.outer else None))
X.XKeysymToKeycode.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
X.XDefaultRootWindow.restype = ctypes.c_ulong; X.XDefaultRootWindow.argtypes = [ctypes.c_void_p]
X.XQueryPointer.argtypes = [ctypes.c_void_p, ctypes.c_ulong] + [ctypes.c_void_p] * 7
X.XFlush.argtypes = [ctypes.c_void_p]
T.XTestFakeMotionEvent.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_ulong]
T.XTestFakeRelativeMotionEvent.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_ulong]
T.XTestFakeButtonEvent.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_int, ctypes.c_ulong]
T.XTestFakeKeyEvent.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_int, ctypes.c_ulong]

def log(t):
    print(time.strftime('%H:%M:%S'), t, flush=True)
    if A.log: open(A.log, 'a').write(time.strftime('%H:%M:%S ') + t + '\n')

def pump(ms):
    end = time.monotonic() + ms / 1000
    while time.monotonic() < end:
        while Gtk.events_pending(): Gtk.main_iteration()
        time.sleep(0.005)

def move(x, y): T.XTestFakeMotionEvent(D, -1, x + OX, y + OY, 0); X.XFlush(D)
def button(down, b=1): T.XTestFakeButtonEvent(D, b, 1 if down else 0, 0); X.XFlush(D)
def key(sym, down): T.XTestFakeKeyEvent(D, X.XKeysymToKeycode(D, sym), 1 if down else 0, 0); X.XFlush(D)
def pointer():
    r, c = ctypes.c_ulong(), ctypes.c_ulong(); v = [ctypes.c_int() for _ in range(4)]; m = ctypes.c_uint()
    X.XQueryPointer(D, X.XDefaultRootWindow(D), ctypes.byref(r), ctypes.byref(c), *[ctypes.byref(i) for i in v], ctypes.byref(m))
    return v[0].value - OX, v[1].value - OY

OUT = Gdk.Display.open(A.outer) if A.outer else Gdk.Display.get_default()
root = OUT.get_default_screen().get_root_window()
def grab(x, y, w, h):
    OUT.sync()
    return Gdk.pixbuf_get_from_window(root, x + OX, y + OY, w, h)

css = Gtk.CssProvider()
css.load_from_data(b'#green { background: rgb(0,255,0); } #src { background: rgb(255,220,0); color: black; }')
Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), css, 800)
mon = Gdk.Display.get_default().get_primary_monitor() or Gdk.Display.get_default().get_monitor(0)
wa, sf = mon.get_workarea(), mon.get_scale_factor()

clicks = 0
def on_press(w, e):
    global clicks
    clicks += 1; log('backdrop click %d' % clicks); return True
# not the whole screen: window managers turn a screen-sized window into a full-screen one, which changes the stacking
back = Gtk.Window(title='GMWindow probe backdrop', name='green', decorated=False, skip_taskbar_hint=True, accept_focus=False)
back.set_default_size(int(wa.width * .94), int(wa.height * .94)); back.set_position(Gtk.WindowPosition.NONE)
back.move(wa.x + int(wa.width * .03), wa.y + int(wa.height * .03))
back.add_events(Gdk.EventMask.BUTTON_PRESS_MASK); back.connect('button-press-event', on_press)
back.show_all()

# the "other program": files are dragged from here, and it takes the keyboard focus for the hotkey check
files = []
for n in ('gmw drop one.txt', 'gmw drop ñ 100%.txt'):
    f = os.path.join('/tmp', n); open(f, 'w').write('x'); files.append(f)
src = Gtk.Window(title='GMWindow probe files', name='src', decorated=False, skip_taskbar_hint=True)
src.set_default_size(160, 100); src.add(Gtk.Label(label='files'))
# on the last monitor: the game, on the first one and always on top, may cover every corner there
_d = Gdk.Display.get_default(); last = _d.get_monitor(_d.get_n_monitors() - 1).get_workarea()
src.move(last.x + int(last.width * .03) + 20, last.y + int(last.height * .03) + 20)
src.drag_source_set(Gdk.ModifierType.BUTTON1_MASK, [], Gdk.DragAction.COPY); src.drag_source_add_uri_targets()
src.connect('drag-data-get', lambda w, c, d, i, t: d.set_uris([GLib.filename_to_uri(f, None) for f in files]))
drag_state = {}
src.connect('drag-failed', lambda w, c, r: drag_state.update(failed=int(r)) or True)
src.connect('drag-begin', lambda w, c: drag_state.update(begin=True))
src.connect('drag-end', lambda w, c: drag_state.update(end=True))
inside = []
src.add_events(Gdk.EventMask.POINTER_MOTION_MASK); src.connect('motion-notify-event', lambda w, e: inside.append(1) and False)
src.set_keep_above(True)

def click(x, y):
    move(x, y); pump(80); button(True); pump(400); button(False); pump(300)

def glide(x0, y0, dx, dy, steps=20):
    for i in range(1, steps + 1): move(x0 + dx * i // steps, y0 + dy * i // steps); pump(30)

def run(line):
    p = line.split(); c = p[0]
    n = [int(float(v)) if v.lstrip('-').replace('.', '', 1).isdigit() else v for v in p[1:]]
    if c == 'ping': return 'ok'
    if c == 'raise': back.set_keep_above(True); back.present(); pump(300); return 'ok'
    if c == 'clicks': pump(100); return 'clicks %d' % clicks
    if c == 'sample': return 'rgb %d %d %d' % tuple(grab(n[0], n[1], 1, 1).get_pixels()[:3])
    if c == 'shot': grab(n[0], max(0, n[1] - 40), n[2], n[3] + 40).savev(os.path.join(A.save, p[5]), 'png', [], []); return 'ok'   # with the title bar above the game
    if c == 'click': click(n[0], n[1]); return 'ok'
    if c == 'hotkey':   # Ctrl+Alt+Shift+F12 while another program has the focus
        src.show_all(); src.present_with_time(Gdk.CURRENT_TIME); pump(200); x, y = src.get_position(); click(x + 80, y + 80); pump(200)
        other = 1 if src.is_active() else 0
        for k in (0xffe3, 0xffe9, 0xffe1, 0xffc9): key(k, True); pump(40)
        for k in (0xffc9, 0xffe1, 0xffe9, 0xffe3): key(k, False); pump(40)
        pump(200); src.hide(); return 'ok otherfocus %d' % other
    if c in ('drag', 'grabedge'):
        move(n[0], n[1]); pump(120); button(True); pump(700); glide(*n[:4]); pump(250); button(False); pump(250); return 'ok'
    if c == 'push':     # relative mouse movement, like a real mouse; answers where the pointer ended
        for i in range(40): T.XTestFakeRelativeMotionEvent(D, n[0] // 40, n[1] // 40, 0); X.XFlush(D); pump(8)
        pump(100); return 'pos %d %d' % pointer()
    if c == 'drop':     # a real GTK drag of two files onto a desktop point
        for wait in (1000, 2000, 3000, 4000):
            # press only when the pointer is really over the files window: behind the game, the press would take the game's title bar
            drag_state.clear(); move(n[0], n[1]); src.show_all(); src.present_with_time(GdkX11.x11_get_server_time(src.get_window())); pump(wait)
            x, y = src.get_position(); x += 80; y += 50; inside.clear(); move(x - 5, y); pump(200); move(x, y); pump(400)
            if not inside: src.hide(); pump(500); continue
            button(True); pump(150); glide(x, y, 30, 15, 6); pump(300)
            if 'begin' in drag_state: break
            button(False); pump(300)
        else:
            src.hide(); return 'err the drag never started (pointer over the files window: %s)' % bool(inside)
        glide(x + 30, y + 15, n[0] - x - 30, n[1] - y - 15, 30); pump(400); button(False)
        for _ in range(40):
            if 'end' in drag_state: break
            pump(100)
        src.hide(); pump(100)
        return 'err drag failed %s' % drag_state.get('failed') if 'failed' in drag_state else ('ok' if 'end' in drag_state else 'err no drag-end')
    if c == 'geom':     # geom <window>: the size the window really has
        o = subprocess.run(['xwininfo', '-id', p[1]], capture_output=True, text=True).stdout
        v = [l.split(':')[1].strip() for l in o.splitlines() if l.strip().startswith(('Width', 'Height'))]
        return 'geom ' + ' '.join(v)
    if c == 'prop':     # prop <window> <property>: what the window manager and other programs see
        o = subprocess.run(['xprop', '-id', p[1], p[2]], capture_output=True, text=True).stdout.strip()
        return 'prop ' + o.replace('\n', ' ')
    if c == 'inhibited':  # GNOME: is this kept from happening now (4 sleep, 8 idle / screen off)
        o = subprocess.run(['gdbus', 'call', '--session', '-d', 'org.gnome.SessionManager', '-o', '/org/gnome/SessionManager', '-m',
                            'org.gnome.SessionManager.IsInhibited', p[1]], capture_output=True, text=True)
        return 'err no GNOME session manager' if o.returncode else ('yes' if 'true' in o.stdout else 'no')
    if c == 'quit': GLib.timeout_add(200, tour); return 'ok'
    return 'err unknown command ' + c

def tour():
    # the checks are over and the demo shows its pages: photograph the whole desktop meanwhile
    back.hide(); src.hide()
    for i in range(9):
        pump(900)
        r = root.get_geometry()
        Gdk.pixbuf_get_from_window(root, 0, 0, r.width, r.height).savev(os.path.join(A.save, 'gmwindow_desktop_%d.png' % i), 'png', ['compression'], ['1'])
    Gtk.main_quit(); return False

end = time.monotonic() + A.minutes * 60
busy = False
def tick():
    global busy
    if busy: return True
    if time.monotonic() > end: Gtk.main_quit(); return False
    if not os.path.exists(REQ): return True
    busy = True
    try:
        lines = open(REQ).read().splitlines(); os.remove(REQ)
        if lines and lines[0].startswith('seq '):
            out = [lines[0]]
            for l in lines[1:]:
                if not l.strip(): continue
                try: a = run(l)
                except Exception as e: a = 'err %s' % e
                log('%s -> %s' % (l, a)); out.append(a)
            open(RES + '.tmp', 'w').write('\n'.join(out) + '\n'); os.replace(RES + '.tmp', RES)
    finally: busy = False
    return True
GLib.timeout_add(50, tick)
log('backdrop up')
Gtk.main()
for f in files: os.path.exists(f) and os.remove(f)
log('helper exit')
