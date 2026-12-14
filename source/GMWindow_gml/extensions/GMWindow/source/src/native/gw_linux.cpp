// GMWindow Linux backend (X11). GameMaker's Linux runner is an X11 program: on a Wayland desktop it runs through
// XWayland, where GMWindow works on the XWayland window (window state, opacity, borderless, monitors work; global
// hotkeys only fire while an X11 window has focus, and the compositor decides about positions and "always on top").
//
// GMWindow opens its own X connection and runs one thread ("gw_x11") that reads its events: window state / focus /
// configure (selected on the game's window, which X allows for several clients), global hot keys (XGrabKey on the
// root window), dropped files (XDND through a proxy window, so the runner's own event handling is untouched), and a
// 60 Hz tick for click-through rects, window_ext_begin_drag / begin_resize and the screensaver.
//
// Not available on Linux: tray icons (needs StatusNotifierItem over D-Bus), taskbar progress, title-bar colours,
// corner styles, colour keys, drag regions / resize borders (use window_ext_begin_drag / begin_resize).
#include "gw_common.h"

#include <X11/Xatom.h>
#include <X11/Xlib.h>
#include <X11/Xresource.h>
#include <X11/Xutil.h>
#include <X11/extensions/Xfixes.h>
#include <X11/extensions/Xrandr.h>
#include <X11/extensions/shape.h>
#include <X11/keysym.h>
#undef None  // X11/X.h defines it as a macro; it is also the name of enum members (WindowExtTransparency::None)
#include <dlfcn.h>
#include <poll.h>
#include <sys/uio.h>
#include <unistd.h>
#include <xcb/xcb.h>
#include <xcb/xcbext.h>

#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <thread>
#include <type_traits>

using namespace gm_structs;
using namespace gm_enums;

namespace gw
{
namespace
{
constexpr unsigned long XNone = 0;  // X's None

std::recursive_mutex g_xm;  // guards every use of g_dpy (Xlib is not thread-safe without XInitThreads)
Display* g_dpy = nullptr;
Window g_root = 0;
Window g_win = 0;
Window g_forced = 0;
Window g_proxy = 0;  // XDND proxy
std::thread g_thread;
std::atomic<bool> g_run{false};
int g_wake[2] = {-1, -1};  // pipe that wakes the event thread

bool g_xwayland = false;  // the X server is XWayland: a Wayland compositor decides about input and positions
bool g_borderless = false;
bool g_transparent = false;
bool g_topmost = false;
double g_opacity = 1.0;
bool g_state_events = false;
bool g_drop = false;
int g_follow = 0;  // 0 none, -1 drag, 1..8 WindowExtEdge
int g_follow_mx = 0, g_follow_my = 0;
XWindowAttributes g_follow_start{};
int g_follow_x = 0, g_follow_y = 0;
int g_sleep = 0;
bool g_shape_set = false;
std::vector<PointerBarrier> g_barriers;
int g_last_state = 0;
bool g_last_focus = false;
int g_last_monitor = -1;
bool g_cfg_pending = false;
bool g_cfg_moved = false, g_cfg_sized = false;
std::chrono::steady_clock::time_point g_cfg_time;
int g_last_x = 0, g_last_y = 0, g_last_w = 0, g_last_h = 0;
bool g_state_pending = false;
std::chrono::steady_clock::time_point g_state_time;

// Window managers change the window's size when its frame comes or goes, and place it anew when it is shown again.
// After such a change the game area is put back where it was, until it stays (or the time is up).
struct Keep
{
    bool on = false;
    int x = 0, y = 0, w = 0, h = 0;  // the game area on screen
    int framed = -1;                 // wait for the frame to be there (1) / gone (0); -1: don't care
    int fw = 0, fh = 0;              // what the frame adds to the width and the height
    int tries = 0, good = 0;
    int sx = 0, sy = 0, sw = 0, sh = 0;  // last place seen, and how many ticks it has been the same
    int still = 0;
    bool unmax = false;  // shown again: GNOME maximises a window that fills over 80% of the screen, undo that
    std::chrono::steady_clock::time_point next, end;
} g_keep;
std::chrono::steady_clock::time_point g_shape_time;

// XDND state
Window g_dnd_source = 0;
int g_dnd_version = 0;
int g_dnd_x = 0, g_dnd_y = 0;

int g_x_error = 0;
XErrorHandler g_prev_handler = nullptr;
int x_error_handler(Display* d, XErrorEvent* e)
{
    // the handler is one per process: errors of the runner's own connection go to the handler that was there before
    if (d != g_dpy) return g_prev_handler ? g_prev_handler(d, e) : 0;
    g_x_error = e->error_code;
    return 0;
}

Atom atom(const char* name) { return XInternAtom(g_dpy, name, False); }

// XWayland has an extension of that name since 23.1; before that its RandR outputs are called XWAYLAND<n>
bool is_xwayland()
{
    int op, ev, err;
    if (XQueryExtension(g_dpy, "XWAYLAND", &op, &ev, &err)) return true;
    bool found = false;
    if (XRRQueryExtension(g_dpy, &ev, &err))
        if (XRRScreenResources* res = XRRGetScreenResourcesCurrent(g_dpy, g_root))
        {
            for (int i = 0; i < res->noutput && !found; i++)
                if (XRROutputInfo* oi = XRRGetOutputInfo(g_dpy, res, res->outputs[i]))
                {
                    found = std::string(oi->name, (size_t)oi->nameLen).rfind("XWAYLAND", 0) == 0;
                    XRRFreeOutputInfo(oi);
                }
            XRRFreeScreenResources(res);
        }
    return found;
}

// ---------------------------------------------------------------------------------------------------------------------
// Properties
// ---------------------------------------------------------------------------------------------------------------------

std::vector<unsigned long> get_prop(Window w, Atom prop, Atom type)
{
    std::vector<unsigned long> out;
    Atom actual;
    int fmt;
    unsigned long n = 0, after = 0;
    unsigned char* data = nullptr;
    if (XGetWindowProperty(g_dpy, w, prop, 0, 1024, False, type, &actual, &fmt, &n, &after, &data) == Success && data)
    {
        if (fmt == 32)
            for (unsigned long i = 0; i < n; i++) out.push_back(reinterpret_cast<unsigned long*>(data)[i]);
        XFree(data);
    }
    return out;
}

bool has_state(Atom a)
{
    for (unsigned long v : get_prop(g_win, atom("_NET_WM_STATE"), XA_ATOM))
        if ((Atom)v == a) return true;
    return false;
}

// _NET_WM_STATE request to the window manager: action 0 remove, 1 add
void wm_state(int action, Atom a, Atom b = 0)
{
    XEvent e{};
    e.xclient.type = ClientMessage;
    e.xclient.window = g_win;
    e.xclient.message_type = atom("_NET_WM_STATE");
    e.xclient.format = 32;
    e.xclient.data.l[0] = action;
    e.xclient.data.l[1] = (long)a;
    e.xclient.data.l[2] = (long)b;
    e.xclient.data.l[3] = 1;  // normal application
    XSendEvent(g_dpy, g_root, False, SubstructureRedirectMask | SubstructureNotifyMask, &e);
    XFlush(g_dpy);
}

void wm_message(Atom type, long l0, long l1 = 0, long l2 = 0, long l3 = 0, long l4 = 0)
{
    XEvent e{};
    e.xclient.type = ClientMessage;
    e.xclient.window = g_win;
    e.xclient.message_type = type;
    e.xclient.format = 32;
    e.xclient.data.l[0] = l0;
    e.xclient.data.l[1] = l1;
    e.xclient.data.l[2] = l2;
    e.xclient.data.l[3] = l3;
    e.xclient.data.l[4] = l4;
    XSendEvent(g_dpy, g_root, False, SubstructureRedirectMask | SubstructureNotifyMask, &e);
    XFlush(g_dpy);
}

// The X server's time. Window managers take an activation without one for an old request and may ignore it (GNOME does
// on Wayland, also for a minimised window).
Time server_time()
{
    const Window w = XCreateSimpleWindow(g_dpy, g_root, -10, -10, 1, 1, 0, 0, 0);
    XSelectInput(g_dpy, w, PropertyChangeMask);
    const unsigned char none = 0;
    XChangeProperty(g_dpy, w, atom("_GMWINDOW_TIME"), XA_CARDINAL, 8, PropModeReplace, &none, 1);
    XSync(g_dpy, False);
    XEvent e;
    const Time t = XCheckTypedWindowEvent(g_dpy, w, PropertyNotify, &e) ? e.xproperty.time : CurrentTime;
    XDestroyWindow(g_dpy, w);
    return t;
}

void activate()
{
    wm_message(atom("_NET_ACTIVE_WINDOW"), 1, (long)server_time());
}

// The frame's thickness: left, right, top, bottom. GNOME leaves the old _NET_FRAME_EXTENTS on a window whose frame it
// took away, so a window that sits directly on the root has none, whatever the property says.
struct Extents { int l = 0, r = 0, t = 0, b = 0; };
Extents frame_extents()
{
    Extents e;
    Window root, parent = 0, *kids = nullptr;
    unsigned n = 0;
    if (!XQueryTree(g_dpy, g_win, &root, &parent, &kids, &n)) return e;
    if (kids) XFree(kids);
    if (!parent || parent == g_root) return e;
    auto p = get_prop(g_win, atom("_NET_FRAME_EXTENTS"), XA_CARDINAL);
    if (p.size() == 4) e = {(int)p[0], (int)p[1], (int)p[2], (int)p[3]};
    return e;
}

// the window's position on screen (its frame's top-left when the WM reparents it) and its client size
void geometry(int& x, int& y, int& w, int& h)
{
    XWindowAttributes a{};
    XGetWindowAttributes(g_dpy, g_win, &a);
    Window child;
    int cx = 0, cy = 0;
    XTranslateCoordinates(g_dpy, g_win, g_root, 0, 0, &cx, &cy, &child);
    const Extents ext = frame_extents();
    x = cx - ext.l;
    y = cy - ext.t;
    w = a.width;
    h = a.height;
}

void mouse_in_window(int& x, int& y, unsigned& mask)
{
    Window r, c;
    int rx, ry;
    XQueryPointer(g_dpy, g_win, &r, &c, &rx, &ry, &x, &y, &mask);
}

int state_now()
{
    XWindowAttributes a{};
    XGetWindowAttributes(g_dpy, g_win, &a);
    auto ws = get_prop(g_win, atom("WM_STATE"), atom("WM_STATE"));
    if (!ws.empty() && ws[0] == IconicState) return (int)WindowExtState::Minimized;
    if (has_state(atom("_NET_WM_STATE_HIDDEN"))) return (int)WindowExtState::Minimized;
    if (a.map_state != IsViewable) return (int)WindowExtState::Hidden;
    if (has_state(atom("_NET_WM_STATE_FULLSCREEN"))) return (int)WindowExtState::Fullscreen;
    if (has_state(atom("_NET_WM_STATE_MAXIMIZED_VERT")) && has_state(atom("_NET_WM_STATE_MAXIMIZED_HORZ")))
        return (int)WindowExtState::Maximized;
    return (int)WindowExtState::Normal;
}

bool focused_now()
{
    auto act = get_prop(g_root, atom("_NET_ACTIVE_WINDOW"), XA_WINDOW);
    if (!act.empty()) return (Window)act[0] == g_win;
    Window f;
    int rev;
    XGetInputFocus(g_dpy, &f, &rev);
    return f == g_win;
}

// ---------------------------------------------------------------------------------------------------------------------
// Monitors (XRandR)
// ---------------------------------------------------------------------------------------------------------------------

double xft_scale()
{
    char* rm = XResourceManagerString(g_dpy);
    if (!rm) return 1.0;
    XrmInitialize();
    XrmDatabase db = XrmGetStringDatabase(rm);
    double s = 1.0;
    char* type = nullptr;
    XrmValue v{};
    if (db && XrmGetResource(db, "Xft.dpi", "Xft.Dpi", &type, &v) && v.addr)
    {
        double dpi = std::atof(v.addr);
        if (dpi > 0) s = dpi / 96.0;
    }
    if (db) XrmDestroyDatabase(db);
    return s;
}

std::vector<WindowExtMonitor> list_monitors()
{
    std::vector<WindowExtMonitor> out;
    XRRScreenResources* res = XRRGetScreenResourcesCurrent(g_dpy, g_root);
    if (!res) return out;
    RROutput primary = XRRGetOutputPrimary(g_dpy, g_root);
    const double scale = xft_scale();
    // the desktop's work area (one rect for all monitors under EWMH): intersect it with each monitor
    auto wa = get_prop(g_root, atom("_NET_WORKAREA"), XA_CARDINAL);
    // GNOME, Cinnamon and others also give one rect per monitor (x, y, w, h each) for every desktop
    auto desk = get_prop(g_root, atom("_NET_CURRENT_DESKTOP"), XA_CARDINAL);
    auto gwa = get_prop(g_root, atom(("_GTK_WORKAREAS_D" + std::to_string(desk.empty() ? 0ul : desk[0])).c_str()), XA_CARDINAL);
    for (int i = 0; i < res->noutput; i++)
    {
        XRROutputInfo* oi = XRRGetOutputInfo(g_dpy, res, res->outputs[i]);
        if (!oi) continue;
        if (oi->connection == RR_Connected && oi->crtc)
        {
            XRRCrtcInfo* ci = XRRGetCrtcInfo(g_dpy, res, oi->crtc);
            if (ci && ci->width > 0)
            {
                WindowExtMonitor m{};
                m.name = std::string(oi->name, (size_t)oi->nameLen);
                m.is_primary = res->outputs[i] == primary;
                m.x = ci->x;
                m.y = ci->y;
                m.width = ci->width;
                m.height = ci->height;
                m.work_x = m.x;
                m.work_y = m.y;
                m.work_width = m.width;
                m.work_height = m.height;
                bool own = false;
                for (size_t k = 0; k + 3 < gwa.size() && !own; k += 4)
                {
                    const double ax = (double)gwa[k], ay = (double)gwa[k + 1], aw = (double)gwa[k + 2], ah = (double)gwa[k + 3];
                    if (ax < m.x || ay < m.y || ax + aw > m.x + m.width || ay + ah > m.y + m.height) continue;
                    m.work_x = ax;
                    m.work_y = ay;
                    m.work_width = aw;
                    m.work_height = ah;
                    own = true;
                }
                if (!own && wa.size() >= 4)
                {
                    double x0 = std::max<double>(m.x, (double)wa[0]), y0 = std::max<double>(m.y, (double)wa[1]);
                    double x1 = std::min<double>(m.x + m.width, (double)wa[0] + (double)wa[2]);
                    double y1 = std::min<double>(m.y + m.height, (double)wa[1] + (double)wa[3]);
                    if (x1 > x0 && y1 > y0)
                    {
                        m.work_x = x0;
                        m.work_y = y0;
                        m.work_width = x1 - x0;
                        m.work_height = y1 - y0;
                    }
                }
                m.scale = scale;
                m.dpi = 96.0 * scale;
                for (int k = 0; k < res->nmode; k++)
                {
                    const XRRModeInfo& mi = res->modes[k];
                    if (mi.id == ci->mode && mi.hTotal && mi.vTotal)
                    {
                        double v = (double)mi.vTotal;
                        if (mi.modeFlags & RR_DoubleScan) v *= 2;
                        if (mi.modeFlags & RR_Interlace) v /= 2;
                        m.refresh_rate = std::round((double)mi.dotClock / ((double)mi.hTotal * v) * 100.0) / 100.0;
                    }
                }
                out.push_back(m);
            }
            if (ci) XRRFreeCrtcInfo(ci);
        }
        XRRFreeOutputInfo(oi);
    }
    XRRFreeScreenResources(res);
    if (out.empty())  // no RandR outputs (Xvfb, some VMs): the whole screen
    {
        WindowExtMonitor m{};
        m.name = "screen";
        m.is_primary = true;
        m.width = m.work_width = DisplayWidth(g_dpy, DefaultScreen(g_dpy));
        m.height = m.work_height = DisplayHeight(g_dpy, DefaultScreen(g_dpy));
        m.scale = scale;
        m.dpi = 96.0 * scale;
        out.push_back(m);
    }
    std::stable_sort(out.begin(), out.end(), [](const WindowExtMonitor& a, const WindowExtMonitor& b) { return a.is_primary && !b.is_primary; });
    for (size_t i = 0; i < out.size(); i++) out[i].index = (std::int32_t)i;
    return out;
}

int monitor_of_window()
{
    int x, y, w, h;
    geometry(x, y, w, h);
    auto mons = list_monitors();
    int best = -1;
    double best_area = 0;
    for (const auto& m : mons)
    {
        double ix = std::max(0.0, std::min<double>(x + w, m.x + m.width) - std::max<double>(x, m.x));
        double iy = std::max(0.0, std::min<double>(y + h, m.y + m.height) - std::max<double>(y, m.y));
        if (ix * iy > best_area)
        {
            best_area = ix * iy;
            best = m.index;
        }
    }
    return best;
}

// ---------------------------------------------------------------------------------------------------------------------
// Input shape (click-through) and pointer barriers (cursor confinement)
// ---------------------------------------------------------------------------------------------------------------------

// The game's window and the window manager's frame around it (its ancestors up to the root). The frame must let clicks
// through too, or it takes the ones that fall through the game.
void apply_input_shape()
{
    const int mode = st().click_mode;
    const bool off = mode == (int)WindowExtClickThrough::Off;
    if (off && !g_shape_set) return;
    g_shape_time = std::chrono::steady_clock::now();
    Window w = g_win;
    for (int depth = 0; depth < 6 && w && w != g_root; depth++)
    {
        if (off) XShapeCombineMask(g_dpy, w, ShapeInput, 0, 0, XNone, ShapeSet);
        else
        {
            std::vector<XRectangle> rects;
            if (mode == (int)WindowExtClickThrough::OutsideRects)
            {
                int ox = 0, oy = 0;
                Window child;
                if (w != g_win) XTranslateCoordinates(g_dpy, g_win, w, 0, 0, &ox, &oy, &child);
                std::lock_guard<std::recursive_mutex> lk(st().m);
                for (const auto& r : st().hit)
                    rects.push_back(XRectangle{(short)(std::floor(r.x) + ox), (short)(std::floor(r.y) + oy), (unsigned short)std::ceil(r.w), (unsigned short)std::ceil(r.h)});
            }
            XShapeCombineRectangles(g_dpy, w, ShapeInput, 0, 0, rects.data(), (int)rects.size(), ShapeSet, Unsorted);
        }
        Window root, parent = 0, *kids = nullptr;
        unsigned n = 0;
        if (!XQueryTree(g_dpy, w, &root, &parent, &kids, &n)) break;
        if (kids) XFree(kids);
        w = parent;
    }
    g_shape_set = !off;
    XFlush(g_dpy);
}

void clear_barriers()
{
    for (auto b : g_barriers) XFixesDestroyPointerBarrier(g_dpy, b);
    g_barriers.clear();
}

bool apply_barriers()
{
    clear_barriers();
    bool want;
    Rect r;
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        want = st().cursor_confined;
        r = st().cursor_rect;
    }
    if (!want) return true;
    Window child;
    int cx = 0, cy = 0;
    XTranslateCoordinates(g_dpy, g_win, g_root, 0, 0, &cx, &cy, &child);
    XWindowAttributes a{};
    XGetWindowAttributes(g_dpy, g_win, &a);
    int x0 = cx, y0 = cy, x1 = cx + a.width, y1 = cy + a.height;
    if (r.w > 0 && r.h > 0)
    {
        x0 = cx + (int)std::floor(r.x);
        y0 = cy + (int)std::floor(r.y);
        x1 = x0 + (int)std::ceil(r.w);
        y1 = y0 + (int)std::ceil(r.h);
    }
    // four barriers, each blocking movement out of the rect
    g_barriers.push_back(XFixesCreatePointerBarrier(g_dpy, g_root, x0, y0, x0, y1, BarrierPositiveX, 0, nullptr));
    g_barriers.push_back(XFixesCreatePointerBarrier(g_dpy, g_root, x1, y0, x1, y1, BarrierNegativeX, 0, nullptr));
    g_barriers.push_back(XFixesCreatePointerBarrier(g_dpy, g_root, x0, y0, x1, y0, BarrierPositiveY, 0, nullptr));
    g_barriers.push_back(XFixesCreatePointerBarrier(g_dpy, g_root, x0, y1, x1, y1, BarrierNegativeY, 0, nullptr));
    // warp the pointer inside if it is outside
    int mx, my;
    unsigned mask;
    mouse_in_window(mx, my, mask);
    int wx = std::min(std::max(mx + cx, x0 + 1), x1 - 2), wy = std::min(std::max(my + cy, y0 + 1), y1 - 2);
    if (wx != mx + cx || wy != my + cy) XWarpPointer(g_dpy, XNone, g_root, 0, 0, 0, 0, wx, wy);
    XFlush(g_dpy);
    return true;
}

// ---------------------------------------------------------------------------------------------------------------------
// Hot keys
// ---------------------------------------------------------------------------------------------------------------------

KeySym vk_to_keysym(int vk)
{
    if (vk >= 'A' && vk <= 'Z') return XK_a + (vk - 'A');
    if (vk >= '0' && vk <= '9') return XK_0 + (vk - '0');
    if (vk >= 0x60 && vk <= 0x69) return XK_KP_0 + (vk - 0x60);
    if (vk >= 0x70 && vk <= 0x87) return XK_F1 + (vk - 0x70);
    switch (vk)
    {
        case 0x08: return XK_BackSpace;
        case 0x09: return XK_Tab;
        case 0x0D: return XK_Return;
        case 0x13: return XK_Pause;
        case 0x1B: return XK_Escape;
        case 0x20: return XK_space;
        case 0x21: return XK_Page_Up;
        case 0x22: return XK_Page_Down;
        case 0x23: return XK_End;
        case 0x24: return XK_Home;
        case 0x25: return XK_Left;
        case 0x26: return XK_Up;
        case 0x27: return XK_Right;
        case 0x28: return XK_Down;
        case 0x2C: return XK_Print;
        case 0x2D: return XK_Insert;
        case 0x2E: return XK_Delete;
        case 0x6A: return XK_KP_Multiply;
        case 0x6B: return XK_KP_Add;
        case 0x6D: return XK_KP_Subtract;
        case 0x6E: return XK_KP_Decimal;
        case 0x6F: return XK_KP_Divide;
        case 0xBA: return XK_semicolon;
        case 0xBB: return XK_equal;
        case 0xBC: return XK_comma;
        case 0xBD: return XK_minus;
        case 0xBE: return XK_period;
        case 0xBF: return XK_slash;
        case 0xC0: return XK_grave;
        case 0xDB: return XK_bracketleft;
        case 0xDC: return XK_backslash;
        case 0xDD: return XK_bracketright;
        case 0xDE: return XK_apostrophe;
        default: return NoSymbol;
    }
}

unsigned mods_to_x(int m)
{
    unsigned r = 0;
    if (m & (int)WindowExtMod::Shift) r |= ShiftMask;
    if (m & (int)WindowExtMod::Ctrl) r |= ControlMask;
    if (m & (int)WindowExtMod::Alt) r |= Mod1Mask;
    if (m & (int)WindowExtMod::Super) r |= Mod4Mask;
    return r;
}

// Caps Lock / Num Lock must not block a hotkey: grab every combination of them
const unsigned kLockCombos[4] = {0, LockMask, Mod2Mask, LockMask | Mod2Mask};

struct XHotkey
{
    KeyCode code;
    unsigned mods;
};
std::map<int, XHotkey> g_x_hotkeys;

// ---------------------------------------------------------------------------------------------------------------------
// XDND (files dropped on the window)
// ---------------------------------------------------------------------------------------------------------------------

std::string uri_decode(const std::string& s)
{
    std::string out;
    for (size_t i = 0; i < s.size(); i++)
    {
        if (s[i] == '%' && i + 2 < s.size())
        {
            out += (char)std::strtol(s.substr(i + 1, 2).c_str(), nullptr, 16);
            i += 2;
        }
        else
            out += s[i];
    }
    return out;
}

void dnd_send(Window to, const char* type, long l1, long l2, long l3, long l4)
{
    XEvent e{};
    e.xclient.type = ClientMessage;
    e.xclient.window = to;
    e.xclient.message_type = atom(type);
    e.xclient.format = 32;
    e.xclient.data.l[0] = (long)g_win;  // we answer for the game's window
    e.xclient.data.l[1] = l1;
    e.xclient.data.l[2] = l2;
    e.xclient.data.l[3] = l3;
    e.xclient.data.l[4] = l4;
    XSendEvent(g_dpy, to, False, NoEventMask, &e);
    XFlush(g_dpy);
}

void dnd_setup(bool enable)
{
    if (enable)
    {
        if (!g_proxy)
        {
            XSetWindowAttributes a{};
            g_proxy = XCreateWindow(g_dpy, g_root, -10, -10, 1, 1, 0, 0, InputOnly, CopyFromParent, 0, &a);
            XSelectInput(g_dpy, g_proxy, PropertyChangeMask);
        }
        unsigned long version = 5;
        XChangeProperty(g_dpy, g_proxy, atom("XdndAware"), XA_ATOM, 32, PropModeReplace, (unsigned char*)&version, 1);
        XChangeProperty(g_dpy, g_proxy, atom("XdndProxy"), XA_WINDOW, 32, PropModeReplace, (unsigned char*)&g_proxy, 1);
        XChangeProperty(g_dpy, g_win, atom("XdndAware"), XA_ATOM, 32, PropModeReplace, (unsigned char*)&version, 1);
        XChangeProperty(g_dpy, g_win, atom("XdndProxy"), XA_WINDOW, 32, PropModeReplace, (unsigned char*)&g_proxy, 1);
    }
    else
    {
        XDeleteProperty(g_dpy, g_win, atom("XdndProxy"));
        XDeleteProperty(g_dpy, g_win, atom("XdndAware"));
    }
    XFlush(g_dpy);
}

void dnd_client_message(const XClientMessageEvent& e)
{
    const Atom t = e.message_type;
    if (t == atom("XdndEnter"))
    {
        g_dnd_source = (Window)e.data.l[0];
        g_dnd_version = (int)(e.data.l[1] >> 24);
    }
    else if (t == atom("XdndPosition"))
    {
        g_dnd_source = (Window)e.data.l[0];
        g_dnd_x = (int)((e.data.l[2] >> 16) & 0xFFFF);
        g_dnd_y = (int)(e.data.l[2] & 0xFFFF);
        // accept everywhere on the window (bit 0), copy action
        dnd_send(g_dnd_source, "XdndStatus", g_drop ? 1 : 0, 0, 0, g_drop ? (long)atom("XdndActionCopy") : 0);
    }
    else if (t == atom("XdndLeave"))
        g_dnd_source = 0;
    else if (t == atom("XdndDrop"))
    {
        g_dnd_source = (Window)e.data.l[0];
        if (!g_drop)
        {
            dnd_send(g_dnd_source, "XdndFinished", 0, 0, 0, 0);
            return;
        }
        Time time = g_dnd_version >= 1 ? (Time)e.data.l[2] : CurrentTime;
        XConvertSelection(g_dpy, atom("XdndSelection"), atom("text/uri-list"), atom("GMWINDOW_DND"), g_proxy, time);
        XFlush(g_dpy);
    }
}

void dnd_selection(const XSelectionEvent& e)
{
    if (e.property == XNone)
    {
        dnd_send(g_dnd_source, "XdndFinished", 0, 0, 0, 0);
        return;
    }
    Atom actual;
    int fmt;
    unsigned long n = 0, after = 0;
    unsigned char* data = nullptr;
    std::string text;
    if (XGetWindowProperty(g_dpy, g_proxy, e.property, 0, 1 << 20, True, AnyPropertyType, &actual, &fmt, &n, &after, &data) == Success && data)
    {
        text.assign(reinterpret_cast<char*>(data), n);
        XFree(data);
    }
    std::vector<std::string> files;
    size_t pos = 0;
    while (pos < text.size())
    {
        size_t end = text.find('\n', pos);
        if (end == std::string::npos) end = text.size();
        std::string line = text.substr(pos, end - pos);
        pos = end + 1;
        while (!line.empty() && (line.back() == '\r' || line.back() == ' ')) line.pop_back();
        if (line.empty() || line[0] == '#') continue;
        if (line.rfind("file://", 0) == 0)
        {
            std::string rest = line.substr(7);
            size_t slash = rest.find('/');  // skip a host name ("file://host/path")
            if (slash != std::string::npos) files.push_back(uri_decode(rest.substr(slash)));
        }
    }
    Window child;
    int wx = 0, wy = 0;
    XTranslateCoordinates(g_dpy, g_root, g_win, g_dnd_x, g_dnd_y, &wx, &wy, &child);
    dnd_send(g_dnd_source, "XdndFinished", files.empty() ? 0 : 1, files.empty() ? 0 : (long)atom("XdndActionCopy"), 0, 0);
    emit_drop(files, wx, wy);
}

// ---------------------------------------------------------------------------------------------------------------------
// Keeping awake. GNOME, KDE, Xfce... run their own idle timers and don't look at the X screensaver, so the desktop's
// inhibit services are asked first (D-Bus, libdbus-1 loaded at run time); the X screensaver is the fallback for a
// plain window manager (libXss, also loaded at run time).
// ---------------------------------------------------------------------------------------------------------------------

using XScreenSaverSuspendFn = void (*)(Display*, Bool);
XScreenSaverSuspendFn xss_suspend()
{
    static XScreenSaverSuspendFn fn = []() -> XScreenSaverSuspendFn {
        void* h = dlopen("libXss.so.1", RTLD_LAZY | RTLD_LOCAL);
        return h ? (XScreenSaverSuspendFn)dlsym(h, "XScreenSaverSuspend") : nullptr;
    }();
    return fn;
}

// the few libdbus-1 functions used here (a stable C ABI)
struct DBus
{
    void* (*bus_get_private)(int, void*) = nullptr;
    void (*set_exit)(void*, unsigned) = nullptr;
    void (*conn_close)(void*) = nullptr;
    void (*conn_unref)(void*) = nullptr;
    void (*conn_flush)(void*) = nullptr;
    unsigned (*conn_send)(void*, void*, std::uint32_t*) = nullptr;
    void* (*new_call)(const char*, const char*, const char*, const char*) = nullptr;
    unsigned (*append)(void*, int, ...) = nullptr;
    unsigned (*get_args)(void*, void*, int, ...) = nullptr;
    void (*msg_unref)(void*) = nullptr;
    void* (*send_wait)(void*, void*, int, void*) = nullptr;
    bool ok = false;
};
DBus& dbus()
{
    static DBus d = [] {
        DBus r;
        void* h = dlopen("libdbus-1.so.3", RTLD_LAZY | RTLD_LOCAL);
        if (!h) return r;
        r.ok = true;
        auto load = [&](auto& f, const char* n) {
            f = reinterpret_cast<std::decay_t<decltype(f)>>(dlsym(h, n));
            if (!f) r.ok = false;
        };
        load(r.bus_get_private, "dbus_bus_get_private");
        load(r.set_exit, "dbus_connection_set_exit_on_disconnect");
        load(r.conn_close, "dbus_connection_close");
        load(r.conn_unref, "dbus_connection_unref");
        load(r.conn_flush, "dbus_connection_flush");
        load(r.conn_send, "dbus_connection_send");
        load(r.new_call, "dbus_message_new_method_call");
        load(r.append, "dbus_message_append_args");
        load(r.get_args, "dbus_message_get_args");
        load(r.msg_unref, "dbus_message_unref");
        load(r.send_wait, "dbus_connection_send_with_reply_and_block");
        return r;
    }();
    return d;
}
constexpr int kDbusEnd = 0, kDbusString = 's', kDbusU32 = 'u';
void* g_bus = nullptr;  // the session bus; the services drop our inhibitor when it closes (also if the game crashes)

// one call that answers with a cookie; false when the service is not there (or takes more than 1.5 s)
bool dbus_inhibit(const char* service, const char* path, const char* iface, bool gnome, std::uint32_t flags)
{
    DBus& d = dbus();
    void* m = d.new_call(service, path, iface, "Inhibit");
    if (!m) return false;
    const char* app = "GameMaker game";
    const char* why = "The game keeps the computer awake";
    const std::uint32_t xid = 0;
    if (gnome) d.append(m, kDbusString, &app, kDbusU32, &xid, kDbusString, &why, kDbusU32, &flags, kDbusEnd);
    else d.append(m, kDbusString, &app, kDbusString, &why, kDbusEnd);
    void* reply = d.send_wait(g_bus, m, 1500, nullptr);
    d.msg_unref(m);
    if (!reply) return false;
    std::uint32_t cookie = 0;
    const bool got = d.get_args(reply, nullptr, kDbusU32, &cookie, kDbusEnd) != 0;
    d.msg_unref(reply);
    return got;
}

void dbus_release()
{
    if (!g_bus) return;
    dbus().conn_close(g_bus);
    dbus().conn_unref(g_bus);
    g_bus = nullptr;
}

// mode 1: no sleep; mode 2: no sleep and the display stays on. Returns true when the desktop took it.
bool dbus_hold(int mode)
{
    DBus& d = dbus();
    if (!d.ok) return false;
    dbus_release();
    g_bus = d.bus_get_private(0 /* session bus */, nullptr);
    if (!g_bus) return false;
    d.set_exit(g_bus, 0);  // libdbus would call exit() when the bus goes away
    // GNOME, Cinnamon, MATE: flags 4 = no suspend, 8 = no idle (screen off, lock)
    bool held = dbus_inhibit("org.gnome.SessionManager", "/org/gnome/SessionManager", "org.gnome.SessionManager", true, mode == 2 ? 12u : 4u);
    if (!held)
    {
        // KDE, Xfce, LXQt...
        held = dbus_inhibit("org.freedesktop.PowerManagement", "/org/freedesktop/PowerManagement/Inhibit", "org.freedesktop.PowerManagement.Inhibit", false, 0);
        if (mode == 2)
            held = dbus_inhibit("org.freedesktop.ScreenSaver", "/org/freedesktop/ScreenSaver", "org.freedesktop.ScreenSaver", false, 0);
    }
    if (!held) dbus_release();
    return held;
}

// ---------------------------------------------------------------------------------------------------------------------
// The event thread
// ---------------------------------------------------------------------------------------------------------------------

void send_state(int kind)
{
    WindowExtStateEvent ev{};
    ev.kind = kind;
    ev.state = state_now();
    ev.previous = g_last_state;
    ev.focused = focused_now();
    int x, y, w, h;
    geometry(x, y, w, h);
    ev.x = x;
    ev.y = y;
    ev.width = w;
    ev.height = h;
    ev.monitor = monitor_of_window();
    emit_state(ev);
}

void check_state()
{
    if (!g_state_events) return;
    const int s = state_now();
    if (s != g_last_state) send_state((int)WindowExtStateKind::StateChanged);
    g_last_state = s;
    const bool f = focused_now();
    if (f != g_last_focus) send_state(f ? (int)WindowExtStateKind::FocusGained : (int)WindowExtStateKind::FocusLost);
    g_last_focus = f;
}

void game_area(int& x, int& y, int& w, int& h)
{
    XWindowAttributes a{};
    XGetWindowAttributes(g_dpy, g_win, &a);
    Window child;
    x = y = 0;
    XTranslateCoordinates(g_dpy, g_win, g_root, 0, 0, &x, &y, &child);
    w = a.width;
    h = a.height;
}

void keep_start(int framed)
{
    if (!g_keep.on) game_area(g_keep.x, g_keep.y, g_keep.w, g_keep.h);  // a second change in a row keeps the first place
    g_keep.on = true;
    g_keep.framed = framed;
    g_keep.unmax = false;
    g_keep.tries = g_keep.good = g_keep.still = 0;
    const Extents ext = frame_extents();
    g_keep.fw = ext.l + ext.r;
    g_keep.fh = ext.t + ext.b;
    const auto now = std::chrono::steady_clock::now();
    g_keep.next = now + std::chrono::milliseconds(60);
    g_keep.end = now + std::chrono::milliseconds(5000);  // a busy machine takes seconds to swap a frame
}

void keep_tick()
{
    const auto now = std::chrono::steady_clock::now();
    if (!g_keep.on || now < g_keep.next) return;
    if (now > g_keep.end || g_keep.tries >= 8)
    {
        g_keep.on = false;
        return;
    }
    g_keep.next = now + std::chrono::milliseconds(60);
    const int state = state_now();
    if (g_keep.unmax && state == (int)WindowExtState::Maximized && ++g_keep.still >= 3)
    {
        g_keep.still = 0;
        g_keep.tries++;
        wm_state(0, atom("_NET_WM_STATE_MAXIMIZED_VERT"), atom("_NET_WM_STATE_MAXIMIZED_HORZ"));
    }
    if (state != (int)WindowExtState::Normal) return;
    const Extents ext = frame_extents();
    const bool framed = ext.l || ext.r || ext.t || ext.b;
    if (g_keep.framed >= 0 && framed != (g_keep.framed == 1)) return;  // the window manager is not there yet
    int x, y, w, h;
    game_area(x, y, w, h);
    if (x == g_keep.x && y == g_keep.y && w == g_keep.w && h == g_keep.h)
    {
        if (++g_keep.good >= 4) g_keep.on = false;  // it stayed
        return;
    }
    // A frame coming or going changes the size by exactly the frame's size and shifts the window by about as much;
    // anything else is the game's own window_set_size / window_set_position right after the call, which wins.
    constexpr int kFrame = 80;
    if (framed)
    {
        g_keep.fw = ext.l + ext.r;
        g_keep.fh = ext.t + ext.b;
    }
    const int dw = std::abs(w - g_keep.w), dh = std::abs(h - g_keep.h);
    if (g_keep.framed >= 0 && ((dw && dw != g_keep.fw) || (dh && dh != g_keep.fh) || std::abs(x - g_keep.x) > kFrame || std::abs(y - g_keep.y) > kFrame))
    {
        g_keep.on = false;
        return;
    }
    g_keep.good = 0;
    // A slow desktop may still have the game's own resize in its queue: a correction sent now would undo it. Wait until
    // the window has stopped changing.
    const bool same = x == g_keep.sx && y == g_keep.sy && w == g_keep.sw && h == g_keep.sh;
    g_keep.sx = x;
    g_keep.sy = y;
    g_keep.sw = w;
    g_keep.sh = h;
    g_keep.still = same ? g_keep.still + 1 : 0;
    if (g_keep.still < 6) return;
    g_keep.still = 0;
    g_keep.tries++;
    XMoveResizeWindow(g_dpy, g_win, g_keep.x - ext.l, g_keep.y - ext.t, (unsigned)g_keep.w, (unsigned)g_keep.h);
    XFlush(g_dpy);
}

void tick()
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    if (!g_win) return;
    keep_tick();
    // a new frame starts without our input region: put it on again now and then
    const bool reshape = g_shape_set && std::chrono::steady_clock::now() - g_shape_time > std::chrono::milliseconds(250);
    if ((st().rects_dirty.exchange(false) && st().click_mode == (int)WindowExtClickThrough::OutsideRects) || reshape) apply_input_shape();
    // states settle first: a window manager unmaps and maps the window while it changes the frame
    const bool reframing = g_keep.on && (g_keep.framed >= 0 || g_keep.unmax) && state_now() != (int)WindowExtState::Normal;
    if (g_state_pending && !reframing && std::chrono::steady_clock::now() - g_state_time > std::chrono::milliseconds(80))
    {
        g_state_pending = false;
        check_state();
    }
    if (g_follow != 0)
    {
        Window r, c;
        int rx, ry, wx, wy;
        unsigned mask = 0;
        XQueryPointer(g_dpy, g_root, &r, &c, &rx, &ry, &wx, &wy, &mask);
        if (!(mask & Button1Mask))
            g_follow = 0;
        else
        {
            const int dx = rx - g_follow_mx, dy = ry - g_follow_my;
            if (g_follow == -1)
                XMoveWindow(g_dpy, g_win, g_follow_x + dx, g_follow_y + dy);
            else
            {
                const int e = g_follow;
                const bool l = e == 1 || e == 5 || e == 7, rr = e == 2 || e == 6 || e == 8;
                const bool t = e == 3 || e == 5 || e == 6, b = e == 4 || e == 7 || e == 8;
                int x = g_follow_x, y = g_follow_y, w = g_follow_start.width, h = g_follow_start.height;
                if (rr) w = std::max(64, w + dx);
                if (b) h = std::max(64, h + dy);
                if (l)
                {
                    int nw = std::max(64, w - dx);
                    x += w - nw;
                    w = nw;
                }
                if (t)
                {
                    int nh = std::max(64, h - dy);
                    y += h - nh;
                    h = nh;
                }
                XMoveResizeWindow(g_dpy, g_win, x, y, (unsigned)w, (unsigned)h);
            }
            XFlush(g_dpy);
        }
    }
    // configure events come in bursts while the user drags: report the move / resize once it settles
    if (g_cfg_pending && std::chrono::steady_clock::now() - g_cfg_time > std::chrono::milliseconds(150))
    {
        g_cfg_pending = false;
        if (g_state_events)
        {
            if (g_cfg_moved) send_state((int)WindowExtStateKind::Moved);
            if (g_cfg_sized) send_state((int)WindowExtStateKind::Resized);
            const int mon = monitor_of_window();
            if (mon >= 0 && mon != g_last_monitor && g_last_monitor >= 0) send_state((int)WindowExtStateKind::MonitorChanged);
            if (mon >= 0) g_last_monitor = mon;
        }
        g_cfg_moved = g_cfg_sized = false;
        if (!g_barriers.empty()) apply_barriers();
    }
    static int saver = 0;
    if (g_sleep == 2 && !g_bus && !xss_suspend() && ++saver > 60 * 30)
    {
        saver = 0;
        XResetScreenSaver(g_dpy);
        XFlush(g_dpy);
    }
}

void state_changed()
{
    if (g_state_pending) return;
    g_state_pending = true;
    g_state_time = std::chrono::steady_clock::now();
}

void handle_event(XEvent& e)
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    switch (e.type)
    {
        case KeyPress:
            if (e.xkey.window == g_root)
            {
                const unsigned m = e.xkey.state & ~(LockMask | Mod2Mask);
                int found = 0;
                for (const auto& kv : g_x_hotkeys)
                    if (kv.second.code == e.xkey.keycode && kv.second.mods == (m & (ShiftMask | ControlMask | Mod1Mask | Mod4Mask)))
                        found = kv.first;
                if (found) emit_hotkey(found);
            }
            break;
        case PropertyNotify:
            if (e.xproperty.window == g_win &&
                (e.xproperty.atom == atom("_NET_WM_STATE") || e.xproperty.atom == atom("WM_STATE")))
                state_changed();
            else if (e.xproperty.window == g_root && e.xproperty.atom == atom("_NET_ACTIVE_WINDOW"))
                state_changed();
            break;
        case FocusIn:
        case FocusOut:
        case MapNotify:
        case UnmapNotify: state_changed(); break;
        case ConfigureNotify:
            if (e.xconfigure.window == g_win)
            {
                int x, y, w, h;
                geometry(x, y, w, h);
                if (x != g_last_x || y != g_last_y) g_cfg_moved = true;
                if (w != g_last_w || h != g_last_h) g_cfg_sized = true;
                g_last_x = x;
                g_last_y = y;
                g_last_w = w;
                g_last_h = h;
                g_cfg_pending = true;
                g_cfg_time = std::chrono::steady_clock::now();
            }
            break;
        case ClientMessage:
            // through a proxy the message still names the window it is meant for
            if (g_proxy && (e.xclient.window == g_proxy || e.xclient.window == g_win)) dnd_client_message(e.xclient);
            break;
        case SelectionNotify:
            if (e.xselection.requestor == g_proxy) dnd_selection(e.xselection);
            break;
        default: break;
    }
}

void thread_main()
{
    const int fd = ConnectionNumber(g_dpy);
    while (g_run)
    {
        {
            std::lock_guard<std::recursive_mutex> lk(g_xm);
            while (XPending(g_dpy))
            {
                XEvent e;
                XNextEvent(g_dpy, &e);
                handle_event(e);
            }
        }
        tick();
        pollfd p[2] = {{fd, POLLIN, 0}, {g_wake[0], POLLIN, 0}};
        poll(p, 2, 16);
        if (p[1].revents & POLLIN)
        {
            char buf[16];
            (void)!read(g_wake[0], buf, sizeof(buf));
        }
    }
}

bool connect()
{
    if (g_dpy) return true;
    XInitThreads();
    g_dpy = XOpenDisplay(nullptr);
    if (!g_dpy)
    {
        fail(Err::Unsupported, "no X11 display (DISPLAY is not set)");
        return false;
    }
    g_root = DefaultRootWindow(g_dpy);
    g_prev_handler = XSetErrorHandler(x_error_handler);
    g_xwayland = is_xwayland();
    XSelectInput(g_dpy, g_root, PropertyChangeMask);
    if (pipe(g_wake) != 0) g_wake[0] = g_wake[1] = -1;
    g_run = true;
    g_thread = std::thread(thread_main);
    return true;
}

void wake()
{
    if (g_wake[1] >= 0) (void)!write(g_wake[1], "x", 1);
}

// The process that owns a window, asked from the X server itself (X-Resource 1.2, QueryClientIds). GameMaker's Linux
// runner sets no _NET_WM_PID (and no WM_CLASS), so its window can't be told apart by properties. Written against libxcb,
// which libX11 always brings, so there is no libXRes to install.
long xres_pid(xcb_connection_t* c, Window w)
{
    static xcb_extension_t ext = {"X-Resource", 0};
    const xcb_query_extension_reply_t* e = xcb_get_extension_data(c, &ext);
    if (!e || !e->present) return 0;
    struct { std::uint8_t major, minor; std::uint16_t length; std::uint32_t count, client, mask; } req{};
    req.count = 1;
    req.client = (std::uint32_t)w;
    req.mask = 2;  // the local process id
    iovec parts[4]{};  // libxcb uses the two before the first for its own header
    parts[2].iov_base = &req;
    parts[2].iov_len = sizeof(req);
    xcb_protocol_request_t proto{};
    proto.count = 1;
    proto.ext = &ext;
    proto.opcode = 4;
    const unsigned seq = xcb_send_request(c, XCB_REQUEST_CHECKED, parts + 2, &proto);
    xcb_generic_error_t* err = nullptr;
    auto* r = static_cast<std::uint32_t*>(xcb_wait_for_reply(c, seq, &err));
    std::free(err);
    if (!r) return 0;
    // reply: [1] extra length in words, [2] number of ids; from word 8 on: client, mask, length in bytes, value
    long pid = 0;
    const std::uint32_t words = r[1];
    if (r[2] >= 1 && words >= 4 && (r[8 + 1] & 2) && r[8 + 2] >= 4) pid = (long)r[8 + 3];
    std::free(r);
    return pid;
}

Window find_window()
{
    const pid_t pid = getpid();
    Window best = 0;
    xcb_connection_t* c = nullptr;
    for (unsigned long w : get_prop(g_root, atom("_NET_CLIENT_LIST"), XA_WINDOW))
    {
        auto p = get_prop((Window)w, atom("_NET_WM_PID"), XA_CARDINAL);
        long owner = p.empty() ? 0 : (long)p[0];
        if (p.empty())
        {
            if (!c) c = xcb_connect(nullptr, nullptr);
            if (!xcb_connection_has_error(c)) owner = xres_pid(c, (Window)w);
        }
        if (owner == (long)pid) best = (Window)w;
    }
    if (c) xcb_disconnect(c);
    return best;
}

void select_on_window()
{
    XSelectInput(g_dpy, g_win, PropertyChangeMask | StructureNotifyMask | FocusChangeMask);
    int x, y, w, h;
    geometry(x, y, w, h);
    g_last_x = x;
    g_last_y = y;
    g_last_w = w;
    g_last_h = h;
    g_last_state = state_now();
    g_last_focus = focused_now();
    g_last_monitor = monitor_of_window();
    XFlush(g_dpy);
}
}  // namespace

// =====================================================================================================================
// plat
// =====================================================================================================================
namespace plat
{
const char* name()
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    if (!g_dpy && !connect()) return "linux, no X11 display";
    return g_xwayland ? "linux-xwayland" : "linux-x11";
}

// Who draws the title bar, and does it look at _GTK_THEME_VARIANT? Not KWin, and not GNOME since 43, where a program
// called mutter-x11-frames draws it in the system's own light or dark style.
static bool dark_title_bars()
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    if (!g_dpy && !connect()) return false;
    static Display* asked = nullptr;
    static bool answer = true;
    if (asked == g_dpy) return answer;
    asked = g_dpy;
    answer = true;
    auto name_of = [](Window w) {
        char* n = nullptr;
        std::string out;
        if (XFetchName(g_dpy, w, &n) && n) out = n;
        if (n) XFree(n);
        return out;
    };
    Window root, parent, *kids = nullptr;
    unsigned n = 0;
    if (XQueryTree(g_dpy, g_root, &root, &parent, &kids, &n) && kids)
    {
        for (unsigned i = 0; i < n && answer; i++)
            if (name_of(kids[i]) == "mutter-x11-frames") answer = false;
        XFree(kids);
    }
    auto check = get_prop(g_root, atom("_NET_SUPPORTING_WM_CHECK"), XA_WINDOW);
    if (answer && !check.empty())
    {
        Atom type;
        int format;
        unsigned long count, after;
        unsigned char* data = nullptr;
        if (XGetWindowProperty(g_dpy, (Window)check[0], atom("_NET_WM_NAME"), 0, 64, False, AnyPropertyType, &type, &format, &count, &after, &data) == Success && data)
        {
            if (std::strstr((const char*)data, "KWin")) answer = false;
            XFree(data);
        }
    }
    return answer;
}

bool supported(int f)
{
    switch ((WindowExtFeature)f)
    {
        case WindowExtFeature::TransparentColorKey:
        case WindowExtFeature::DragRegions:
        case WindowExtFeature::Progress:
        case WindowExtFeature::Tray:
        case WindowExtFeature::TitleBarColor:
        case WindowExtFeature::CornerStyle: return false;
        case WindowExtFeature::DarkMode: return dark_title_bars();
        case WindowExtFeature::Hotkeys:
        case WindowExtFeature::CursorConfine:
        {
            // Under XWayland the compositor owns the keyboard and the mouse: a key grab only works while an X11 window
            // has the focus, and pointer barriers are ignored.
            std::lock_guard<std::recursive_mutex> lk(g_xm);
            return (g_dpy || connect()) && !g_xwayland;
        }
        case WindowExtFeature::TransparentPerPixel:
        {
            // only when the runner made its window with a 32-bit (ARGB) visual
            std::lock_guard<std::recursive_mutex> lk(g_xm);
            if (!g_dpy && !connect()) return false;
            const Window w = g_win ? g_win : find_window();
            if (!w) return false;
            XWindowAttributes a{};
            XGetWindowAttributes(g_dpy, w, &a);
            return a.depth == 32;
        }
        default: return true;
    }
}

bool ensure()
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    if (!connect()) return false;
    if (g_win) return true;
    Window w = g_forced ? g_forced : find_window();
    if (!w)
    {
        fail(Err::NoWindow, "the game's window was not found (no window in _NET_CLIENT_LIST belongs to this process; "
                            "call window_ext_set_window_handle(int64(window_handle())))");
        return false;
    }
    g_win = w;
    select_on_window();
    return true;
}

std::int32_t set_handle(double handle)
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    if (!connect()) return last_code();
    Window w = (Window)(std::uint64_t)handle;
    if (handle != 0)
    {
        g_x_error = 0;
        XWindowAttributes a{};
        if (!XGetWindowAttributes(g_dpy, w, &a) || g_x_error) return fail(Err::NoWindow, "the handle is not an X11 window");
    }
    g_forced = w;
    g_win = 0;
    if (!ensure()) return last_code();
    return ok();
}

double get_handle()
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    return (double)g_win;
}

std::int32_t set_borderless(bool enable)
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    if (enable != g_borderless && state_now() == (int)WindowExtState::Normal) keep_start(enable ? 0 : 1);
    // _MOTIF_WM_HINTS: flags (2 = decorations), functions, decorations, input mode, status
    unsigned long hints[5] = {2, 0, enable ? 0ul : 1ul, 0, 0};
    XChangeProperty(g_dpy, g_win, atom("_MOTIF_WM_HINTS"), atom("_MOTIF_WM_HINTS"), 32, PropModeReplace, (unsigned char*)hints, 5);
    // ask for the same size at once, before anything the game asks for next: its own window_set_size has the last word
    if (g_keep.on) XResizeWindow(g_dpy, g_win, (unsigned)g_keep.w, (unsigned)g_keep.h);
    XSync(g_dpy, False);
    g_borderless = enable;
    return ok();
}

bool get_borderless() { return g_borderless; }

std::int32_t set_topmost(bool enable)
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    wm_state(enable ? 1 : 0, atom("_NET_WM_STATE_ABOVE"));
    g_topmost = enable;
    return ok();
}

bool get_topmost()
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    return has_state(atom("_NET_WM_STATE_ABOVE"));
}

std::int32_t set_opacity(double alpha)
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    if (alpha >= 1.0)
        XDeleteProperty(g_dpy, g_win, atom("_NET_WM_WINDOW_OPACITY"));
    else
    {
        unsigned long v = (unsigned long)std::llround(alpha * 4294967295.0);
        XChangeProperty(g_dpy, g_win, atom("_NET_WM_WINDOW_OPACITY"), XA_CARDINAL, 32, PropModeReplace, (unsigned char*)&v, 1);
    }
    XFlush(g_dpy);
    g_opacity = alpha;
    return ok();
}

double get_opacity() { return g_opacity; }

std::int32_t set_transparent(int mode, std::int32_t)
{
    if (mode == (int)WindowExtTransparency::None)
    {
        g_transparent = false;
        return ok();
    }
    if (mode == (int)WindowExtTransparency::ColorKey) return fail(Err::Unsupported, "colour keys are Windows only");
    if (!supported((int)WindowExtFeature::TransparentPerPixel))
        return fail(Err::Unsupported, "the runner's X11 window has no alpha channel (24-bit visual): per-pixel transparency is not possible");
    const std::int32_t r = set_borderless(true);
    g_transparent = r == 0;
    return r;
}

int get_transparent() { return (int)(g_transparent ? WindowExtTransparency::PerPixel : WindowExtTransparency::None); }

std::int32_t set_click_through(int)
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    int ev, err;
    if (!XShapeQueryExtension(g_dpy, &ev, &err)) return fail(Err::Unsupported, "the X server has no SHAPE extension");
    apply_input_shape();
    return ok();
}

std::int32_t set_taskbar_visible(bool visible)
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    wm_state(visible ? 0 : 1, atom("_NET_WM_STATE_SKIP_TASKBAR"), atom("_NET_WM_STATE_SKIP_PAGER"));
    return ok();
}

std::int32_t set_dark_mode(bool enable)
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    if (!dark_title_bars()) return fail(Err::Unsupported, "this desktop draws every title bar in the system's own light or dark style");
    const char* v = enable ? "dark" : "light";
    XChangeProperty(g_dpy, g_win, atom("_GTK_THEME_VARIANT"), atom("UTF8_STRING"), 8, PropModeReplace, (const unsigned char*)v, (int)std::strlen(v));
    XFlush(g_dpy);
    return ok();
}

std::int32_t set_title_bar_color(std::int32_t, std::int32_t) { return fail(Err::Unsupported, "the window manager draws the title bar"); }
std::int32_t set_corner_style(int) { return fail(Err::Unsupported, "corner styles are Windows 11 only"); }
std::int32_t set_resize_border(int) { return ok(); }
void rects_changed() { wake(); }

static std::int32_t start_follow(int kind)
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    Window r, c;
    int wx, wy;
    unsigned mask;
    XQueryPointer(g_dpy, g_root, &r, &c, &g_follow_mx, &g_follow_my, &wx, &wy, &mask);
    if (g_xwayland)
    {
        // XWayland works out the pointer's place from the window's own place, so following it drifts: the compositor
        // moves the window instead. By WindowExtEdge: left, right, top, bottom, top-left, top-right, bottom-left, bottom-right.
        static const int kDirection[9] = {8, 7, 3, 1, 5, 0, 2, 6, 4};
        wm_message(atom("_NET_WM_MOVERESIZE"), g_follow_mx, g_follow_my, kDirection[kind > 0 ? kind : 0], 1, 1);
        return ok();
    }
    XGetWindowAttributes(g_dpy, g_win, &g_follow_start);
    // XMoveWindow positions the frame's top-left under EWMH window managers (they apply the gravity)
    int x, y, w, h;
    geometry(x, y, w, h);
    g_follow_x = x;
    g_follow_y = y;
    g_follow = kind;
    wake();
    return ok();
}

std::int32_t begin_drag() { return start_follow(-1); }
std::int32_t begin_resize(int edge) { return start_follow(edge); }

std::int32_t minimize()
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    XIconifyWindow(g_dpy, g_win, DefaultScreen(g_dpy));
    XFlush(g_dpy);
    return ok();
}

std::int32_t maximize()
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    g_keep.unmax = false;
    wm_state(1, atom("_NET_WM_STATE_MAXIMIZED_VERT"), atom("_NET_WM_STATE_MAXIMIZED_HORZ"));
    return ok();
}

std::int32_t restore()
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    wm_state(0, atom("_NET_WM_STATE_MAXIMIZED_VERT"), atom("_NET_WM_STATE_MAXIMIZED_HORZ"));
    XMapRaised(g_dpy, g_win);
    activate();
    return ok();
}

int get_state()
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    return state_now();
}

std::int32_t set_visible(bool visible)
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    static int hx, hy, hw, hh;  // the game area when it was hidden
    const int s = state_now();
    if (visible)
    {
        XMapRaised(g_dpy, g_win);
        if (s == (int)WindowExtState::Hidden && hw > 0)
        {
            keep_start(-1);
            g_keep.unmax = true;
            g_keep.x = hx;
            g_keep.y = hy;
            g_keep.w = hw;
            g_keep.h = hh;
        }
        hw = 0;
    }
    else
    {
        hw = 0;
        if (s == (int)WindowExtState::Normal) game_area(hx, hy, hw, hh);
        XWithdrawWindow(g_dpy, g_win, DefaultScreen(g_dpy));
    }
    XFlush(g_dpy);
    return ok();
}

std::int32_t focus()
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    activate();
    return ok();
}

bool has_focus()
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    return focused_now();
}

std::int32_t state_events(bool enable)
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    g_state_events = enable;
    if (enable)
    {
        g_last_state = state_now();
        g_last_focus = focused_now();
        g_last_monitor = monitor_of_window();
    }
    return ok();
}

std::int32_t monitors(std::vector<WindowExtMonitor>& out)
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    if (!connect()) return last_code();
    out = list_monitors();
    if (out.empty()) return fail(Err::Failed, "no monitors");
    return ok();
}

int window_monitor()
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    return monitor_of_window();
}

std::int32_t move_to_monitor(int index)
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    auto mons = list_monitors();
    const auto& m = mons[(size_t)index];
    const bool maxed = state_now() == (int)WindowExtState::Maximized;
    if (maxed) wm_state(0, atom("_NET_WM_STATE_MAXIMIZED_VERT"), atom("_NET_WM_STATE_MAXIMIZED_HORZ"));
    int x, y, w, h;
    geometry(x, y, w, h);
    XMoveWindow(g_dpy, g_win, (int)(m.work_x + (m.work_width - w) / 2), (int)(m.work_y + (m.work_height - h) / 2));
    XFlush(g_dpy);
    if (maxed) wm_state(1, atom("_NET_WM_STATE_MAXIMIZED_VERT"), atom("_NET_WM_STATE_MAXIMIZED_HORZ"));
    return ok();
}

std::int32_t set_progress(int, double) { return fail(Err::Unsupported, "no taskbar progress on Linux"); }

std::int32_t request_attention(int kind)
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    wm_state(kind == 0 ? 0 : 1, atom("_NET_WM_STATE_DEMANDS_ATTENTION"));
    XWMHints* h = XGetWMHints(g_dpy, g_win);
    XWMHints hints{};
    if (h) hints = *h;
    if (kind == (int)WindowExtAttention::Critical)
        hints.flags |= XUrgencyHint;
    else
        hints.flags &= ~XUrgencyHint;
    XSetWMHints(g_dpy, g_win, &hints);
    if (h) XFree(h);
    XFlush(g_dpy);
    return ok();
}

std::int32_t tray_create() { return fail(Err::Unsupported, "no tray icon on Linux yet"); }
std::int32_t tray_destroy() { return fail(Err::NotCreated); }
bool tray_exists() { return false; }
std::int32_t tray_update() { return fail(Err::NotCreated); }
std::int32_t tray_set_icon(const std::uint8_t*, int, int, bool) { return fail(Err::NotCreated); }
std::int32_t tray_menu_changed() { return ok(); }

std::int32_t hotkey_register(int id, int key, int mods)
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    if (!connect()) return last_code();
    KeySym sym = vk_to_keysym(key);
    KeyCode code = sym == NoSymbol ? 0 : XKeysymToKeycode(g_dpy, sym);
    if (!code) return fail(Err::InvalidArgument, "this key has no X11 key code");
    const unsigned m = mods_to_x(mods);
    XSync(g_dpy, False);
    g_x_error = 0;
    for (unsigned lock : kLockCombos) XGrabKey(g_dpy, code, m | lock, g_root, True, GrabModeAsync, GrabModeAsync);
    XSync(g_dpy, False);
    if (g_x_error == BadAccess)
    {
        for (unsigned lock : kLockCombos) XUngrabKey(g_dpy, code, m | lock, g_root);
        XSync(g_dpy, False);
        g_x_error = 0;
        return fail(Err::AlreadyRegistered, "another program already grabbed this key");
    }
    g_x_hotkeys[id] = XHotkey{code, m};
    return ok();
}

std::int32_t hotkey_unregister(int id)
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    auto it = g_x_hotkeys.find(id);
    if (it == g_x_hotkeys.end() || !g_dpy) return ok();
    for (unsigned lock : kLockCombos) XUngrabKey(g_dpy, it->second.code, it->second.mods | lock, g_root);
    XFlush(g_dpy);
    g_x_hotkeys.erase(it);
    return ok();
}

std::int32_t drop_enable(bool enable)
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    g_drop = enable;
    dnd_setup(enable);
    return ok();
}

std::int32_t prevent_sleep(int mode)
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    if (!connect()) return last_code();
    dbus_release();
    if (g_sleep == 2)
        if (auto fn = xss_suspend()) fn(g_dpy, False);
    g_sleep = 0;
    XFlush(g_dpy);
    if (mode == 0) return ok();
    const bool held = dbus_hold(mode);
    if (!held && mode == 1) return fail(Err::Unsupported, "no desktop service to ask (org.gnome.SessionManager or org.freedesktop.PowerManagement on D-Bus)");
    if (mode == 2)
        if (auto fn = xss_suspend()) fn(g_dpy, True);
    XFlush(g_dpy);
    g_sleep = mode;
    return ok();
}

std::int32_t cursor_confine(const Rect&)
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    if (g_xwayland) return fail(Err::Unsupported, "on a Wayland desktop the compositor owns the mouse: a game running through XWayland cannot confine it");
    int ev, err;
    if (!XFixesQueryExtension(g_dpy, &ev, &err)) return fail(Err::Unsupported, "the X server has no XFIXES extension");
    int major = 0, minor = 0;
    XFixesQueryVersion(g_dpy, &major, &minor);
    if (major < 5) return fail(Err::Unsupported, "pointer barriers need XFIXES 5");
    apply_barriers();
    return ok();
}

std::int32_t cursor_release()
{
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    if (g_dpy) clear_barriers();
    if (g_dpy) XFlush(g_dpy);
    return ok();
}

void shutdown()
{
    if (!g_dpy) return;
    {
        std::lock_guard<std::recursive_mutex> lk(g_xm);
        for (auto& kv : g_x_hotkeys)
            for (unsigned lock : kLockCombos) XUngrabKey(g_dpy, kv.second.code, kv.second.mods | lock, g_root);
        g_x_hotkeys.clear();
        clear_barriers();
        dbus_release();
        if (g_sleep == 2)
            if (auto fn = xss_suspend()) fn(g_dpy, False);
        if (g_win)
        {
            g_x_error = 0;
            XWindowAttributes a{};
            if (XGetWindowAttributes(g_dpy, g_win, &a) && !g_x_error)
            {
                if (g_drop) dnd_setup(false);
                if (g_shape_set)
                {
                    st().click_mode = (int)WindowExtClickThrough::Off;
                    apply_input_shape();
                }
                if (g_opacity < 1) XDeleteProperty(g_dpy, g_win, atom("_NET_WM_WINDOW_OPACITY"));
                if (g_borderless) set_borderless(false);
                if (g_topmost) wm_state(0, atom("_NET_WM_STATE_ABOVE"));
                XSelectInput(g_dpy, g_win, NoEventMask);
            }
        }
        if (g_proxy) XDestroyWindow(g_dpy, g_proxy);
        g_proxy = 0;
        XFlush(g_dpy);
    }
    g_run = false;
    wake();
    if (g_thread.joinable()) g_thread.join();
    std::lock_guard<std::recursive_mutex> lk(g_xm);
    XSync(g_dpy, False);
    XSetErrorHandler(g_prev_handler);
    g_prev_handler = nullptr;
    XCloseDisplay(g_dpy);
    g_dpy = nullptr;
    if (g_wake[0] >= 0) close(g_wake[0]);
    if (g_wake[1] >= 0) close(g_wake[1]);
    g_wake[0] = g_wake[1] = -1;
    g_win = 0;
    g_forced = 0;
    g_xwayland = g_transparent = false;
    g_drop = g_borderless = g_topmost = g_state_events = g_shape_set = false;
    g_opacity = 1.0;
    g_follow = 0;
    g_keep.on = g_state_pending = false;
    g_sleep = 0;
}
}  // namespace plat
}  // namespace gw
