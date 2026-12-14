// GMWindow Windows backend (Win32, DWM, Shell).
//
// Threads:
//  - The game's thread owns the window. GMWindow subclasses its window procedure (SetWindowLongPtr) to draw no frame
//    when borderless (WM_NCCALCSIZE), answer hit tests for drag / resize regions (WM_NCHITTEST), watch state / focus /
//    moves (WM_WINDOWPOSCHANGED, WM_ACTIVATE...), take dropped files (WM_DROPFILES) and run a 10 ms timer (WM_TIMER)
//    for click-through outside rects, window_ext_begin_drag and cursor confinement.
//  - A "gw_ui" thread owns a hidden window for the tray icon (its menu runs there, so the game never stops), global
//    hotkeys (RegisterHotKey), the taskbar button (ITaskbarList3, COM STA) and SetThreadExecutionState. The game's
//    thread runs work there synchronously with SendMessage.
#include "gw_common.h"

#include <windows.h>
#include <dwmapi.h>
#include <shellapi.h>
#include <shobjidl.h>

#include <algorithm>
#include <cmath>
#include <condition_variable>
#include <functional>
#include <thread>

using namespace gm_structs;
using namespace gm_enums;

namespace gw
{
namespace
{
// ---------------------------------------------------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------------------------------------------------

std::wstring widen(const std::string& s)
{
    if (s.empty()) return {};
    int n = MultiByteToWideChar(CP_UTF8, 0, s.data(), (int)s.size(), nullptr, 0);
    std::wstring w((size_t)n, L'\0');
    MultiByteToWideChar(CP_UTF8, 0, s.data(), (int)s.size(), w.data(), n);
    return w;
}

std::string narrow(const wchar_t* w, int len = -1)
{
    if (!w) return {};
    int n = WideCharToMultiByte(CP_UTF8, 0, w, len, nullptr, 0, nullptr, nullptr);
    if (n <= 0) return {};
    std::string s((size_t)n, '\0');
    WideCharToMultiByte(CP_UTF8, 0, w, len, s.data(), n, nullptr, nullptr);
    if (len < 0 && !s.empty() && s.back() == '\0') s.pop_back();
    return s;
}

std::int32_t fail_os(const char* what, DWORD code = GetLastError())
{
    wchar_t* buf = nullptr;
    FormatMessageW(FORMAT_MESSAGE_ALLOCATE_BUFFER | FORMAT_MESSAGE_FROM_SYSTEM | FORMAT_MESSAGE_IGNORE_INSERTS, nullptr, code, 0,
                   (LPWSTR)&buf, 0, nullptr);
    std::string msg = std::string(what) + " failed (" + std::to_string(code) + ")";
    if (buf)
    {
        std::string t = narrow(buf);
        while (!t.empty() && (t.back() == '\n' || t.back() == '\r' || t.back() == ' ')) t.pop_back();
        msg += ": " + t;
        LocalFree(buf);
    }
    return fail(Err::Failed, msg);
}

std::int32_t fail_hr(const char* what, HRESULT hr) { return fail_os(what, (DWORD)hr); }

// ---------------------------------------------------------------------------------------------------------------------
// The game window and what GMWindow changed on it
// ---------------------------------------------------------------------------------------------------------------------

constexpr UINT_PTR TIMER_ID = 0x474D57;  // "GMW"

HWND g_hwnd = nullptr;
HWND g_forced = nullptr;  // from window_ext_set_window_handle
WNDPROC g_orig_proc = nullptr;

bool g_borderless = false;
LONG_PTR g_saved_style = 0;  // style before borderless
double g_opacity = 1.0;
int g_transparent = 0;
COLORREF g_key = 0;
bool g_ct_through = false;   // WS_EX_TRANSPARENT applied now
bool g_taskbar_hidden = false;
bool g_drop = false;
bool g_state_events = false;
bool g_timer = false;

// begin_drag: the window follows the mouse while the left button is held
bool g_dragging = false;
POINT g_drag_offset{};

// state tracking for events
int g_last_state = 0;
bool g_last_focus = false;
RECT g_last_rect{};
int g_last_monitor = -1;
bool g_in_sizemove = false;

bool g_confine_active = false;  // ClipCursor applied now

BOOL CALLBACK find_proc(HWND h, LPARAM lp)
{
    DWORD pid = 0;
    GetWindowThreadProcessId(h, &pid);
    if (pid != GetCurrentProcessId() || GetWindow(h, GW_OWNER) != nullptr) return TRUE;
    wchar_t cls[64] = {};
    GetClassNameW(h, cls, 64);
    auto* best = reinterpret_cast<std::pair<HWND, int>*>(lp);
    int score = 0;
    if (wcscmp(cls, L"YYGameMakerYY") == 0) score += 100;
    if (IsWindowVisible(h)) score += 10;
    if (wcscmp(cls, L"GMWindowUI") == 0) score = -1;
    if (score > best->second)
    {
        best->first = h;
        best->second = score;
    }
    return TRUE;
}

HWND find_window()
{
    std::pair<HWND, int> best{nullptr, 0};
    EnumWindows(find_proc, (LPARAM)&best);
    return best.first;
}

LRESULT CALLBACK sub_proc(HWND h, UINT msg, WPARAM wp, LPARAM lp);

void install_subclass()
{
    if (g_orig_proc || !g_hwnd) return;
    g_orig_proc = (WNDPROC)SetWindowLongPtrW(g_hwnd, GWLP_WNDPROC, (LONG_PTR)sub_proc);
}

void remove_subclass()
{
    if (!g_orig_proc) return;
    if (IsWindow(g_hwnd) && (WNDPROC)GetWindowLongPtrW(g_hwnd, GWLP_WNDPROC) == sub_proc)
        SetWindowLongPtrW(g_hwnd, GWLP_WNDPROC, (LONG_PTR)g_orig_proc);
    // if someone subclassed after us, leave our procedure in place (it forwards to g_orig_proc): never unloaded early
    else if (IsWindow(g_hwnd))
        return;
    g_orig_proc = nullptr;
}

void ensure_timer()
{
    if (g_timer || !g_hwnd) return;
    if (SetTimer(g_hwnd, TIMER_ID, 10, nullptr)) g_timer = true;
}

// client rect in screen coordinates
RECT client_screen()
{
    RECT rc{};
    GetClientRect(g_hwnd, &rc);
    POINT a{rc.left, rc.top}, b{rc.right, rc.bottom};
    ClientToScreen(g_hwnd, &a);
    ClientToScreen(g_hwnd, &b);
    return RECT{a.x, a.y, b.x, b.y};
}

int state_now()
{
    if (!IsWindowVisible(g_hwnd)) return (int)WindowExtState::Hidden;
    if (IsIconic(g_hwnd)) return (int)WindowExtState::Minimized;
    if (IsZoomed(g_hwnd)) return (int)WindowExtState::Maximized;
    // fullscreen: covers its monitor exactly without a caption (GameMaker's window_set_fullscreen, or borderless + full)
    HMONITOR mon = MonitorFromWindow(g_hwnd, MONITOR_DEFAULTTONEAREST);
    MONITORINFO mi{sizeof(mi)};
    RECT wr{};
    if (GetMonitorInfoW(mon, &mi) && GetWindowRect(g_hwnd, &wr))
    {
        LONG_PTR style = GetWindowLongPtrW(g_hwnd, GWL_STYLE);
        if ((g_borderless || !(style & WS_CAPTION)) && EqualRect(&wr, &mi.rcMonitor)) return (int)WindowExtState::Fullscreen;
    }
    return (int)WindowExtState::Normal;
}

// ---------------------------------------------------------------------------------------------------------------------
// Monitors
// ---------------------------------------------------------------------------------------------------------------------

struct MonInfo
{
    HMONITOR h;
    WindowExtMonitor m;
};

using GetDpiForMonitorFn = HRESULT(WINAPI*)(HMONITOR, int, UINT*, UINT*);

std::wstring friendly_name(const wchar_t* gdi_name)
{
    UINT32 np = 0, nm = 0;
    if (GetDisplayConfigBufferSizes(QDC_ONLY_ACTIVE_PATHS, &np, &nm) != ERROR_SUCCESS) return {};
    std::vector<DISPLAYCONFIG_PATH_INFO> paths(np);
    std::vector<DISPLAYCONFIG_MODE_INFO> modes(nm);
    if (QueryDisplayConfig(QDC_ONLY_ACTIVE_PATHS, &np, paths.data(), &nm, modes.data(), nullptr) != ERROR_SUCCESS) return {};
    for (UINT32 i = 0; i < np; i++)
    {
        DISPLAYCONFIG_SOURCE_DEVICE_NAME src{};
        src.header.type = DISPLAYCONFIG_DEVICE_INFO_GET_SOURCE_NAME;
        src.header.size = sizeof(src);
        src.header.adapterId = paths[i].sourceInfo.adapterId;
        src.header.id = paths[i].sourceInfo.id;
        if (DisplayConfigGetDeviceInfo(&src.header) != ERROR_SUCCESS || wcscmp(src.viewGdiDeviceName, gdi_name) != 0) continue;
        DISPLAYCONFIG_TARGET_DEVICE_NAME tgt{};
        tgt.header.type = DISPLAYCONFIG_DEVICE_INFO_GET_TARGET_NAME;
        tgt.header.size = sizeof(tgt);
        tgt.header.adapterId = paths[i].targetInfo.adapterId;
        tgt.header.id = paths[i].targetInfo.id;
        if (DisplayConfigGetDeviceInfo(&tgt.header) == ERROR_SUCCESS && tgt.monitorFriendlyDeviceName[0]) return tgt.monitorFriendlyDeviceName;
    }
    return {};
}

struct MonEnum
{
    std::vector<MonInfo> v;
    bool names = false;
};

BOOL CALLBACK mon_proc(HMONITOR h, HDC, LPRECT, LPARAM lp)
{
    auto* en = reinterpret_cast<MonEnum*>(lp);
    auto* out = &en->v;
    MONITORINFOEXW mi{};
    mi.cbSize = sizeof(mi);
    if (!GetMonitorInfoW(h, &mi)) return TRUE;
    WindowExtMonitor m{};
    m.is_primary = (mi.dwFlags & MONITORINFOF_PRIMARY) != 0;
    m.x = mi.rcMonitor.left;
    m.y = mi.rcMonitor.top;
    m.width = mi.rcMonitor.right - mi.rcMonitor.left;
    m.height = mi.rcMonitor.bottom - mi.rcMonitor.top;
    m.work_x = mi.rcWork.left;
    m.work_y = mi.rcWork.top;
    m.work_width = mi.rcWork.right - mi.rcWork.left;
    m.work_height = mi.rcWork.bottom - mi.rcWork.top;
    UINT dx = 96, dy = 96;
    static GetDpiForMonitorFn get_dpi = []() -> GetDpiForMonitorFn {
        HMODULE shcore = LoadLibraryW(L"shcore.dll");
        return shcore ? (GetDpiForMonitorFn)(void*)GetProcAddress(shcore, "GetDpiForMonitor") : nullptr;
    }();
    if (!get_dpi || FAILED(get_dpi(h, 0 /* MDT_EFFECTIVE_DPI */, &dx, &dy)))
    {
        HDC dc = GetDC(nullptr);
        dx = (UINT)GetDeviceCaps(dc, LOGPIXELSX);
        ReleaseDC(nullptr, dc);
    }
    m.dpi = dx;
    m.scale = dx / 96.0;
    DEVMODEW dm{};
    dm.dmSize = sizeof(dm);
    if (EnumDisplaySettingsW(mi.szDevice, ENUM_CURRENT_SETTINGS, &dm) && dm.dmDisplayFrequency > 1) m.refresh_rate = dm.dmDisplayFrequency;
    std::wstring fn = en->names ? friendly_name(mi.szDevice) : std::wstring();
    m.name = narrow(fn.empty() ? mi.szDevice : fn.c_str());
    out->push_back(MonInfo{h, m});
    return TRUE;
}

std::vector<MonInfo> list_monitors(bool names = true)
{
    MonEnum en;
    en.names = names;
    EnumDisplayMonitors(nullptr, nullptr, mon_proc, (LPARAM)&en);
    std::vector<MonInfo> v = std::move(en.v);
    std::stable_sort(v.begin(), v.end(), [](const MonInfo& a, const MonInfo& b) { return a.m.is_primary && !b.m.is_primary; });
    for (size_t i = 0; i < v.size(); i++) v[i].m.index = (std::int32_t)i;
    return v;
}

int monitor_index_of(HMONITOR h)
{
    auto v = list_monitors(false);
    for (const auto& mi : v)
        if (mi.h == h) return mi.m.index;
    return -1;
}

// ---------------------------------------------------------------------------------------------------------------------
// The UI thread (tray, hotkeys, taskbar, sleep)
// ---------------------------------------------------------------------------------------------------------------------

constexpr UINT WM_GW_RUN = WM_APP + 1;
constexpr UINT WM_GW_TRAY = WM_APP + 2;
constexpr UINT TRAY_UID = 1;

std::thread g_ui_thread;
HWND g_ui = nullptr;
DWORD g_ui_tid = 0;
UINT g_wm_taskbar_created = 0;
UINT g_wm_taskbar_button = 0;
ITaskbarList3* g_taskbar = nullptr;

bool g_tray = false;
HICON g_tray_icon = nullptr;  // ours (from window_ext_tray_set_icon), else the game's icon

void ui_add_tray(bool modify);

LRESULT CALLBACK ui_proc(HWND h, UINT msg, WPARAM wp, LPARAM lp)
{
    if (msg == WM_GW_RUN)
    {
        (*reinterpret_cast<std::function<void()>*>(lp))();
        return 0;
    }
    if (msg == WM_HOTKEY)
    {
        emit_hotkey((int)wp);
        return 0;
    }
    if (msg == WM_GW_TRAY)
    {
        switch (LOWORD(lp))
        {
            case WM_LBUTTONUP: emit_tray((int)WindowExtTrayKind::Click, -1); break;
            case WM_LBUTTONDBLCLK: emit_tray((int)WindowExtTrayKind::DoubleClick, -1); break;
            case WM_RBUTTONUP:
            {
                std::vector<MenuItem> items;
                {
                    std::lock_guard<std::recursive_mutex> lk(st().m);
                    items = st().menu;
                }
                if (items.empty())
                {
                    emit_tray((int)WindowExtTrayKind::RightClick, -1);
                    break;
                }
                HMENU menu = CreatePopupMenu();
                for (size_t i = 0; i < items.size(); i++)
                {
                    const auto& it = items[i];
                    if (it.flags & (int)WindowExtMenuFlag::Separator)
                        AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
                    else
                    {
                        UINT f = MF_STRING;
                        if (it.flags & (int)WindowExtMenuFlag::Checked) f |= MF_CHECKED;
                        if (it.flags & (int)WindowExtMenuFlag::Disabled) f |= MF_GRAYED;
                        AppendMenuW(menu, f, (UINT_PTR)(i + 1), widen(it.text).c_str());
                    }
                }
                POINT pt{};
                GetCursorPos(&pt);
                SetForegroundWindow(h);  // so the menu closes when the user clicks elsewhere
                UINT cmd = (UINT)TrackPopupMenu(menu, TPM_RETURNCMD | TPM_RIGHTBUTTON | TPM_NONOTIFY, pt.x, pt.y, 0, h, nullptr);
                PostMessageW(h, WM_NULL, 0, 0);
                DestroyMenu(menu);
                if (cmd >= 1 && cmd <= items.size()) emit_tray((int)WindowExtTrayKind::MenuItem, items[cmd - 1].id);
                break;
            }
            default: break;
        }
        return 0;
    }
    if (msg == g_wm_taskbar_created && g_wm_taskbar_created != 0)
    {
        if (g_tray) ui_add_tray(false);  // Explorer restarted: the icon must be added again
        return 0;
    }
    return DefWindowProcW(h, msg, wp, lp);
}

void ui_thread_main(std::mutex* m, std::condition_variable* cv, bool* ready)
{
    CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
    WNDCLASSEXW wc{sizeof(wc)};
    wc.lpfnWndProc = ui_proc;
    wc.hInstance = GetModuleHandleW(nullptr);
    wc.lpszClassName = L"GMWindowUI";
    RegisterClassExW(&wc);
    // a hidden top-level window (not message-only: it must get the TaskbarCreated broadcast)
    HWND h = CreateWindowExW(WS_EX_TOOLWINDOW, L"GMWindowUI", L"GMWindow", WS_POPUP, 0, 0, 0, 0, nullptr, nullptr, wc.hInstance, nullptr);
    g_wm_taskbar_created = RegisterWindowMessageW(L"TaskbarCreated");
    ChangeWindowMessageFilterEx(h, g_wm_taskbar_created, MSGFLT_ALLOW, nullptr);
    {
        std::lock_guard<std::mutex> lk(*m);
        g_ui = h;
        g_ui_tid = GetCurrentThreadId();
        *ready = true;
    }
    cv->notify_all();
    MSG msg;
    while (GetMessageW(&msg, nullptr, 0, 0) > 0)
    {
        TranslateMessage(&msg);
        DispatchMessageW(&msg);
    }
    if (g_taskbar)
    {
        g_taskbar->Release();
        g_taskbar = nullptr;
    }
    DestroyWindow(h);
    UnregisterClassW(L"GMWindowUI", wc.hInstance);
    CoUninitialize();
}

bool ui_start()
{
    if (g_ui) return true;
    std::mutex m;
    std::condition_variable cv;
    bool ready = false;
    g_ui_thread = std::thread(ui_thread_main, &m, &cv, &ready);
    std::unique_lock<std::mutex> lk(m);
    cv.wait_for(lk, std::chrono::seconds(5), [&] { return ready; });
    return g_ui != nullptr;
}

// Runs fn on the UI thread and waits for it
bool ui_run(std::function<void()> fn)
{
    if (!ui_start())
    {
        fail(Err::Failed, "the GMWindow UI thread did not start");
        return false;
    }
    if (GetCurrentThreadId() == g_ui_tid)
        fn();
    else
        SendMessageW(g_ui, WM_GW_RUN, 0, (LPARAM)&fn);
    return true;
}

void ui_stop()
{
    if (!g_ui) return;
    PostThreadMessageW(g_ui_tid, WM_QUIT, 0, 0);
    if (g_ui_thread.joinable()) g_ui_thread.join();
    g_ui = nullptr;
    g_ui_tid = 0;
}

ITaskbarList3* ui_taskbar()  // on the UI thread
{
    if (!g_taskbar)
    {
        if (FAILED(CoCreateInstance(CLSID_TaskbarList, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&g_taskbar)))) return nullptr;
        if (FAILED(g_taskbar->HrInit()))
        {
            g_taskbar->Release();
            g_taskbar = nullptr;
        }
    }
    return g_taskbar;
}

HICON game_icon()
{
    HICON ic = nullptr;
    DWORD_PTR res = 0;
    if (g_hwnd && SendMessageTimeoutW(g_hwnd, WM_GETICON, ICON_SMALL2, 0, SMTO_ABORTIFHUNG, 100, &res)) ic = (HICON)res;
    if (g_hwnd && !ic) ic = (HICON)GetClassLongPtrW(g_hwnd, GCLP_HICONSM);
    if (g_hwnd && !ic) ic = (HICON)GetClassLongPtrW(g_hwnd, GCLP_HICON);
    if (!ic)
    {
        wchar_t exe[MAX_PATH];
        GetModuleFileNameW(nullptr, exe, MAX_PATH);
        HICON small_icon = nullptr;
        if (ExtractIconExW(exe, 0, nullptr, &small_icon, 1) > 0 && small_icon) ic = small_icon;
    }
    if (!ic) ic = LoadIconW(nullptr, IDI_APPLICATION);
    return ic;
}

void ui_add_tray(bool modify)  // on the UI thread
{
    NOTIFYICONDATAW nid{};
    nid.cbSize = sizeof(nid);
    nid.hWnd = g_ui;
    nid.uID = TRAY_UID;
    nid.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP | NIF_SHOWTIP;
    nid.uCallbackMessage = WM_GW_TRAY;
    nid.hIcon = g_tray_icon ? g_tray_icon : game_icon();
    std::string tip;
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        tip = st().tray_tip;
    }
    std::wstring wt = widen(tip);
    wcsncpy_s(nid.szTip, wt.c_str(), _TRUNCATE);
    if (Shell_NotifyIconW(modify ? NIM_MODIFY : NIM_ADD, &nid))
    {
        g_tray = true;
        if (!modify) Shell_NotifyIconW(NIM_SETVERSION, &nid);  // uVersion 0: classic mouse messages
    }
    else if (!modify)
        fail_os("Shell_NotifyIcon(NIM_ADD)");
    else
        fail_os("Shell_NotifyIcon(NIM_MODIFY)");
}

// ---------------------------------------------------------------------------------------------------------------------
// Style application
// ---------------------------------------------------------------------------------------------------------------------

void apply_layered()
{
    if (!g_hwnd) return;
    const int ct = st().click_mode;
    const bool need_layer = g_opacity < 1.0 || g_transparent == (int)WindowExtTransparency::ColorKey || ct != 0;
    LONG_PTR ex = GetWindowLongPtrW(g_hwnd, GWL_EXSTYLE);
    LONG_PTR nex = ex;
    if (need_layer)
        nex |= WS_EX_LAYERED;
    else
        nex &= ~(LONG_PTR)WS_EX_LAYERED;
    if (g_ct_through)
        nex |= WS_EX_TRANSPARENT;
    else
        nex &= ~(LONG_PTR)WS_EX_TRANSPARENT;
    if (nex != ex) SetWindowLongPtrW(g_hwnd, GWL_EXSTYLE, nex);
    if (need_layer)
    {
        DWORD flags = LWA_ALPHA;
        if (g_transparent == (int)WindowExtTransparency::ColorKey) flags |= LWA_COLORKEY;
        SetLayeredWindowAttributes(g_hwnd, g_key, (BYTE)std::lround(g_opacity * 255.0), flags);
    }
}

// DWM composes the window with the alpha GameMaker presents. Only blur-behind with an empty region: extending the
// frame into the client area (DwmExtendFrameIntoClientArea -1) would make DWM draw its own frame (white, with the
// caption buttons) under the game on Windows 10. Needs GameMaker's BitBlt swap chain
// (option_windows_d3dswapeffectdiscard): DWM shows a flip-model swap chain as opaque.
void apply_dwm_transparency(bool on)
{
    DWM_BLURBEHIND bb{};
    bb.dwFlags = DWM_BB_ENABLE | DWM_BB_BLURREGION;
    bb.fEnable = on ? TRUE : FALSE;
    HRGN rgn = on ? CreateRectRgn(0, 0, -1, -1) : nullptr;  // an empty region: alpha without blur
    bb.hRgnBlur = rgn;
    DwmEnableBlurBehindWindow(g_hwnd, &bb);
    if (rgn) DeleteObject(rgn);
}

void frame_changed()
{
    SetWindowPos(g_hwnd, nullptr, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED);
}

// Re-clips the cursor (focus, moves): ClipCursor is global and Windows clears it on focus changes
void apply_confine()
{
    bool want;
    Rect r;
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        want = st().cursor_confined;
        r = st().cursor_rect;
    }
    if (want && g_hwnd && GetForegroundWindow() == g_hwnd && !IsIconic(g_hwnd))
    {
        RECT c = client_screen();
        RECT clip = c;
        if (r.w > 0 && r.h > 0)
        {
            clip.left = c.left + (LONG)std::floor(r.x);
            clip.top = c.top + (LONG)std::floor(r.y);
            clip.right = clip.left + (LONG)std::ceil(r.w);
            clip.bottom = clip.top + (LONG)std::ceil(r.h);
        }
        ClipCursor(&clip);
        g_confine_active = true;
    }
    else if (g_confine_active)
    {
        ClipCursor(nullptr);
        g_confine_active = false;
    }
}

void check_state(bool moved_or_sized)
{
    if (!g_state_events) return;
    WindowExtStateEvent ev{};
    const int s = state_now();
    const bool f = GetForegroundWindow() == g_hwnd;
    RECT wr{};
    GetWindowRect(g_hwnd, &wr);
    RECT cr{};
    GetClientRect(g_hwnd, &cr);
    ev.x = wr.left;
    ev.y = wr.top;
    ev.width = cr.right - cr.left;
    ev.height = cr.bottom - cr.top;
    ev.focused = f;
    ev.previous = g_last_state;
    ev.state = s;
    const int mon = monitor_index_of(MonitorFromWindow(g_hwnd, MONITOR_DEFAULTTONEAREST));
    ev.monitor = mon;
    auto send = [&](WindowExtStateKind k) {
        ev.kind = (int)k;
        emit_state(ev);
        ev.previous = s;
    };
    if (s != g_last_state) send(WindowExtStateKind::StateChanged);
    if (f != g_last_focus) send(f ? WindowExtStateKind::FocusGained : WindowExtStateKind::FocusLost);
    if (moved_or_sized && !g_in_sizemove && s != (int)WindowExtState::Minimized)
    {
        const bool moved = wr.left != g_last_rect.left || wr.top != g_last_rect.top;
        const bool sized = (wr.right - wr.left) != (g_last_rect.right - g_last_rect.left) || (wr.bottom - wr.top) != (g_last_rect.bottom - g_last_rect.top);
        if (moved) send(WindowExtStateKind::Moved);
        if (sized) send(WindowExtStateKind::Resized);
        g_last_rect = wr;
    }
    if (mon != g_last_monitor && mon >= 0 && s != (int)WindowExtState::Minimized)
    {
        if (g_last_monitor >= 0) send(WindowExtStateKind::MonitorChanged);
        g_last_monitor = mon;
    }
    g_last_state = s;
    g_last_focus = f;
}

void reset_state_tracking()
{
    g_last_state = state_now();
    g_last_focus = GetForegroundWindow() == g_hwnd;
    GetWindowRect(g_hwnd, &g_last_rect);
    g_last_monitor = monitor_index_of(MonitorFromWindow(g_hwnd, MONITOR_DEFAULTTONEAREST));
}

void on_timer()
{
    // click-through outside the hit rects: switch WS_EX_TRANSPARENT as the mouse enters / leaves them
    if (st().click_mode == (int)WindowExtClickThrough::OutsideRects)
    {
        POINT p{};
        GetCursorPos(&p);
        ScreenToClient(g_hwnd, &p);
        const bool over = in_hit_rect(p.x, p.y);
        bool through = !over;
        // a held button keeps the window solid (dragging the pet past its rect)
        if (!through || ((GetAsyncKeyState(VK_LBUTTON) & 0x8000) && !g_ct_through)) through = false;
        if (through != g_ct_through)
        {
            g_ct_through = through;
            apply_layered();
        }
    }
    if (g_dragging)
    {
        if (!(GetAsyncKeyState(VK_LBUTTON) & 0x8000))
            g_dragging = false;
        else
        {
            POINT p{};
            GetCursorPos(&p);
            SetWindowPos(g_hwnd, nullptr, p.x - g_drag_offset.x, p.y - g_drag_offset.y, 0, 0, SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE);
        }
    }
    bool confined;
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        confined = st().cursor_confined;
    }
    if (confined || g_confine_active) apply_confine();
}

LRESULT hit_test(HWND h, LPARAM lp, LRESULT def)
{
    POINT p{(SHORT)LOWORD(lp), (SHORT)HIWORD(lp)};
    ScreenToClient(h, &p);
    RECT rc{};
    GetClientRect(h, &rc);
    int border;
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        border = st().resize_border;
    }
    if (g_borderless && border > 0 && !IsZoomed(h))
    {
        const bool l = p.x < rc.left + border, r = p.x >= rc.right - border;
        const bool t = p.y < rc.top + border, b = p.y >= rc.bottom - border;
        if (t && l) return HTTOPLEFT;
        if (t && r) return HTTOPRIGHT;
        if (b && l) return HTBOTTOMLEFT;
        if (b && r) return HTBOTTOMRIGHT;
        if (l) return HTLEFT;
        if (r) return HTRIGHT;
        if (t) return HTTOP;
        if (b) return HTBOTTOM;
    }
    if ((def == HTCLIENT || g_borderless) && in_drag_rect(p.x, p.y)) return HTCAPTION;
    return g_borderless ? HTCLIENT : def;
}

LRESULT CALLBACK sub_proc(HWND h, UINT msg, WPARAM wp, LPARAM lp)
{
    WNDPROC orig = g_orig_proc;
    switch (msg)
    {
        case WM_NCCALCSIZE:
            if (g_borderless && wp)
            {
                // no frame: the client area is the whole window. Maximised, Windows puts the frame off-screen: inset it
                if (IsZoomed(h))
                {
                    auto* p = reinterpret_cast<NCCALCSIZE_PARAMS*>(lp);
                    HMONITOR mon = MonitorFromWindow(h, MONITOR_DEFAULTTONEAREST);
                    MONITORINFO mi{sizeof(mi)};
                    if (GetMonitorInfoW(mon, &mi)) p->rgrc[0] = mi.rcWork;
                }
                return 0;
            }
            break;
        case WM_NCHITTEST:
        {
            bool any;
            {
                std::lock_guard<std::recursive_mutex> lk(st().m);
                any = !st().drag.empty() || st().resize_border > 0;
            }
            if (g_borderless || any)
            {
                LRESULT def = g_borderless ? HTCLIENT : CallWindowProcW(orig, h, msg, wp, lp);
                return hit_test(h, lp, def);
            }
            break;
        }
        case WM_NCACTIVATE:
            if (g_borderless) return DefWindowProcW(h, msg, wp, -1);  // don't paint a frame
            break;
        case WM_TIMER:
            if (wp == TIMER_ID)
            {
                on_timer();
                return 0;
            }
            break;
        case WM_DROPFILES:
            if (g_drop)
            {
                HDROP drop = (HDROP)wp;
                UINT n = DragQueryFileW(drop, 0xFFFFFFFF, nullptr, 0);
                std::vector<std::string> files;
                for (UINT i = 0; i < n; i++)
                {
                    UINT len = DragQueryFileW(drop, i, nullptr, 0);
                    std::wstring w((size_t)len + 1, L'\0');
                    DragQueryFileW(drop, i, w.data(), len + 1);
                    w.resize(len);
                    files.push_back(slashes(narrow(w.c_str())));
                }
                POINT pt{};
                DragQueryPoint(drop, &pt);
                DragFinish(drop);
                emit_drop(files, pt.x, pt.y);
                return 0;
            }
            break;
        case WM_ENTERSIZEMOVE: g_in_sizemove = true; break;
        case WM_EXITSIZEMOVE:
        {
            LRESULT r = CallWindowProcW(orig, h, msg, wp, lp);
            g_in_sizemove = false;
            check_state(true);
            apply_confine();
            return r;
        }
        case WM_WINDOWPOSCHANGED:
        case WM_SHOWWINDOW:
        case WM_SIZE:
        case WM_ACTIVATE:
        case WM_DISPLAYCHANGE:
        case WM_DPICHANGED:
        {
            LRESULT r = CallWindowProcW(orig, h, msg, wp, lp);
            if (msg == WM_ACTIVATE || msg == WM_WINDOWPOSCHANGED) apply_confine();
            if (msg == WM_DISPLAYCHANGE) g_last_monitor = -2;  // force a MonitorChanged
            check_state(msg == WM_WINDOWPOSCHANGED);
            return r;
        }
        case WM_NCDESTROY:
        {
            KillTimer(h, TIMER_ID);
            g_timer = false;
            LRESULT r = CallWindowProcW(orig, h, msg, wp, lp);
            SetWindowLongPtrW(h, GWLP_WNDPROC, (LONG_PTR)orig);
            g_orig_proc = nullptr;
            g_hwnd = nullptr;
            return r;
        }
        default: break;
    }
    return CallWindowProcW(orig, h, msg, wp, lp);
}

// GameMaker key code (Windows virtual-key) and WindowExtMod -> RegisterHotKey arguments
UINT mods_to_win(int m)
{
    UINT r = MOD_NOREPEAT;
    if (m & (int)WindowExtMod::Shift) r |= MOD_SHIFT;
    if (m & (int)WindowExtMod::Ctrl) r |= MOD_CONTROL;
    if (m & (int)WindowExtMod::Alt) r |= MOD_ALT;
    if (m & (int)WindowExtMod::Super) r |= MOD_WIN;
    return r;
}

}  // namespace

// =====================================================================================================================
// plat
// =====================================================================================================================
namespace plat
{
const char* name() { return "windows"; }

bool supported(int f)
{
    switch ((WindowExtFeature)f)
    {
        case WindowExtFeature::TitleBarColor:
        case WindowExtFeature::CornerStyle:
        {
            // Windows 11 (build 22000)
            using RtlGetVersionFn = LONG(WINAPI*)(OSVERSIONINFOW*);
            static DWORD build = []() -> DWORD {
                OSVERSIONINFOW v{sizeof(v)};
                auto fn = (RtlGetVersionFn)(void*)GetProcAddress(GetModuleHandleW(L"ntdll.dll"), "RtlGetVersion");
                if (fn && fn(&v) == 0) return v.dwBuildNumber;
                return 0;
            }();
            return build >= 22000;
        }
        default: return true;
    }
}

bool ensure()
{
    if (g_hwnd && IsWindow(g_hwnd)) return true;
    if (g_hwnd && !IsWindow(g_hwnd))
    {
        g_hwnd = nullptr;
        g_orig_proc = nullptr;
        g_timer = false;
    }
    HWND h = g_forced && IsWindow(g_forced) ? g_forced : find_window();
    if (!h)
    {
        fail(Err::NoWindow);
        return false;
    }
    g_hwnd = h;
    install_subclass();
    ensure_timer();
    reset_state_tracking();
    return true;
}

std::int32_t set_handle(double handle)
{
    HWND h = (HWND)(intptr_t)(std::int64_t)handle;
    if (handle != 0)
    {
        DWORD pid = 0;
        if (!IsWindow(h) || (GetWindowThreadProcessId(h, &pid), pid != GetCurrentProcessId()))
            return fail(Err::NoWindow, "the handle is not a window of this game (pass int64(window_handle()))");
    }
    if (g_hwnd && g_hwnd != h)
    {
        KillTimer(g_hwnd, TIMER_ID);
        g_timer = false;
        remove_subclass();
        g_hwnd = nullptr;
    }
    g_forced = handle != 0 ? h : nullptr;
    if (!ensure()) return last_code();
    return ok();
}

double get_handle() { return (double)(std::int64_t)(intptr_t)g_hwnd; }

std::int32_t set_borderless(bool enable)
{
    if (enable == g_borderless) return ok();
    RECT c = client_screen();
    const bool zoomed = IsZoomed(g_hwnd) != 0;
    if (enable)
    {
        g_saved_style = GetWindowLongPtrW(g_hwnd, GWL_STYLE);
        // keep WS_CAPTION / WS_THICKFRAME (snap, minimise animation, taskbar click): WM_NCCALCSIZE removes the frame
        LONG_PTR s = g_saved_style | WS_THICKFRAME | WS_MINIMIZEBOX | WS_MAXIMIZEBOX | WS_SYSMENU | WS_CAPTION;
        s &= ~(LONG_PTR)WS_POPUP;
        g_borderless = true;
        SetWindowLongPtrW(g_hwnd, GWL_STYLE, s);
        if (zoomed)
            frame_changed();
        else
            SetWindowPos(g_hwnd, nullptr, c.left, c.top, c.right - c.left, c.bottom - c.top, SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED);
    }
    else
    {
        g_borderless = false;
        if (g_transparent == (int)WindowExtTransparency::PerPixel)
        {
            apply_dwm_transparency(false);
            g_transparent = 0;
        }
        LONG_PTR s = g_saved_style ? g_saved_style : GetWindowLongPtrW(g_hwnd, GWL_STYLE);
        SetWindowLongPtrW(g_hwnd, GWL_STYLE, s);
        if (zoomed)
            frame_changed();
        else
        {
            RECT w = c;
            AdjustWindowRectEx(&w, (DWORD)s, FALSE, (DWORD)GetWindowLongPtrW(g_hwnd, GWL_EXSTYLE));
            SetWindowPos(g_hwnd, nullptr, w.left, w.top, w.right - w.left, w.bottom - w.top, SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED);
        }
    }
    return ok();
}

bool get_borderless() { return g_borderless; }

std::int32_t set_topmost(bool enable)
{
    if (!SetWindowPos(g_hwnd, enable ? HWND_TOPMOST : HWND_NOTOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE))
        return fail_os("SetWindowPos");
    return ok();
}

bool get_topmost() { return (GetWindowLongPtrW(g_hwnd, GWL_EXSTYLE) & WS_EX_TOPMOST) != 0; }

std::int32_t set_opacity(double alpha)
{
    g_opacity = alpha;
    apply_layered();
    return ok();
}

double get_opacity() { return g_opacity; }

std::int32_t set_transparent(int mode, std::int32_t colour)
{
    if (mode == (int)WindowExtTransparency::PerPixel)
    {
        if (!g_borderless) set_borderless(true);
        g_transparent = mode;
        apply_layered();
        apply_dwm_transparency(true);
    }
    else if (mode == (int)WindowExtTransparency::ColorKey)
    {
        if (!g_borderless) set_borderless(true);
        if (g_transparent == (int)WindowExtTransparency::PerPixel) apply_dwm_transparency(false);
        g_transparent = mode;
        g_key = (COLORREF)colour;  // GameMaker colours are 0x00BBGGRR, like COLORREF
        apply_layered();
    }
    else
    {
        if (g_transparent == (int)WindowExtTransparency::PerPixel) apply_dwm_transparency(false);
        g_transparent = 0;
        apply_layered();
    }
    return ok();
}

int get_transparent() { return g_transparent; }

std::int32_t set_click_through(int mode)
{
    g_ct_through = mode == (int)WindowExtClickThrough::Whole;
    if (mode == (int)WindowExtClickThrough::OutsideRects)
    {
        POINT p{};
        GetCursorPos(&p);
        ScreenToClient(g_hwnd, &p);
        g_ct_through = !in_hit_rect(p.x, p.y);
    }
    apply_layered();
    return ok();
}

std::int32_t set_taskbar_visible(bool visible)
{
    if (visible == !g_taskbar_hidden) return ok();
    LONG_PTR ex = GetWindowLongPtrW(g_hwnd, GWL_EXSTYLE);
    if (visible)
        ex = (ex & ~(LONG_PTR)WS_EX_TOOLWINDOW) | WS_EX_APPWINDOW;
    else
        ex = (ex & ~(LONG_PTR)WS_EX_APPWINDOW) | WS_EX_TOOLWINDOW;
    SetWindowLongPtrW(g_hwnd, GWL_EXSTYLE, ex);
    g_taskbar_hidden = !visible;
    HWND h = g_hwnd;
    HRESULT hr = E_FAIL;
    if (!ui_run([&] {
            if (auto* tb = ui_taskbar()) hr = visible ? tb->AddTab(h) : tb->DeleteTab(h);
        }))
        return last_code();
    if (FAILED(hr)) return fail_hr("ITaskbarList::AddTab/DeleteTab", hr);
    return ok();
}

std::int32_t set_dark_mode(bool enable)
{
    BOOL v = enable ? TRUE : FALSE;
    HRESULT hr = DwmSetWindowAttribute(g_hwnd, 20 /* DWMWA_USE_IMMERSIVE_DARK_MODE */, &v, sizeof(v));
    if (FAILED(hr)) hr = DwmSetWindowAttribute(g_hwnd, 19 /* before Windows 10 20H1 */, &v, sizeof(v));
    if (FAILED(hr)) return fail(Err::Unsupported, "dark title bars need Windows 10 1809 or later");
    frame_changed();
    return ok();
}

std::int32_t set_title_bar_color(std::int32_t colour, std::int32_t text_colour)
{
    if (!supported((int)WindowExtFeature::TitleBarColor)) return fail(Err::Unsupported, "title bar colours need Windows 11");
    COLORREF c = colour < 0 ? 0xFFFFFFFF /* DWMWA_COLOR_DEFAULT */ : (COLORREF)colour;
    COLORREF t = text_colour < 0 ? 0xFFFFFFFF : (COLORREF)text_colour;
    HRESULT hr = DwmSetWindowAttribute(g_hwnd, 35 /* DWMWA_CAPTION_COLOR */, &c, sizeof(c));
    if (SUCCEEDED(hr)) hr = DwmSetWindowAttribute(g_hwnd, 36 /* DWMWA_TEXT_COLOR */, &t, sizeof(t));
    if (FAILED(hr)) return fail_hr("DwmSetWindowAttribute(DWMWA_CAPTION_COLOR)", hr);
    return ok();
}

std::int32_t set_corner_style(int style)
{
    if (!supported((int)WindowExtFeature::CornerStyle)) return fail(Err::Unsupported, "corner styles need Windows 11");
    DWORD v = (DWORD)style;  // WindowExtCorners matches DWM_WINDOW_CORNER_PREFERENCE
    HRESULT hr = DwmSetWindowAttribute(g_hwnd, 33 /* DWMWA_WINDOW_CORNER_PREFERENCE */, &v, sizeof(v));
    if (FAILED(hr)) return fail_hr("DwmSetWindowAttribute(DWMWA_WINDOW_CORNER_PREFERENCE)", hr);
    return ok();
}

std::int32_t set_resize_border(int) { return ok(); }  // read by WM_NCHITTEST

void rects_changed() {}  // read by WM_NCHITTEST and the timer

std::int32_t begin_drag()
{
    if (IsZoomed(g_hwnd)) return fail(Err::InvalidArgument, "a maximised window cannot be dragged (window_ext_restore first)");
    POINT p{};
    GetCursorPos(&p);
    RECT wr{};
    GetWindowRect(g_hwnd, &wr);
    g_drag_offset = POINT{p.x - wr.left, p.y - wr.top};
    g_dragging = true;
    ensure_timer();
    return ok();
}

std::int32_t begin_resize(int edge)
{
    static const WPARAM ht[] = {0, HTLEFT, HTRIGHT, HTTOP, HTBOTTOM, HTTOPLEFT, HTTOPRIGHT, HTBOTTOMLEFT, HTBOTTOMRIGHT};
    POINT p{};
    GetCursorPos(&p);
    ReleaseCapture();
    // posted: the resize loop starts once this frame's code is done
    if (!PostMessageW(g_hwnd, WM_NCLBUTTONDOWN, ht[edge], MAKELPARAM(p.x, p.y))) return fail_os("PostMessage(WM_NCLBUTTONDOWN)");
    return ok();
}

std::int32_t minimize()
{
    ShowWindow(g_hwnd, SW_MINIMIZE);
    return ok();
}

std::int32_t maximize()
{
    ShowWindow(g_hwnd, SW_MAXIMIZE);
    return ok();
}

std::int32_t restore()
{
    ShowWindow(g_hwnd, IsWindowVisible(g_hwnd) ? SW_RESTORE : SW_SHOW);
    if (IsIconic(g_hwnd) || IsZoomed(g_hwnd)) ShowWindow(g_hwnd, SW_RESTORE);
    return ok();
}

int get_state() { return state_now(); }

std::int32_t set_visible(bool visible)
{
    ShowWindow(g_hwnd, visible ? SW_SHOW : SW_HIDE);
    return ok();
}

std::int32_t focus()
{
    if (IsIconic(g_hwnd)) ShowWindow(g_hwnd, SW_RESTORE);
    // Windows lets a background process take focus only in some cases; this is the documented-safe sequence
    DWORD fg = GetWindowThreadProcessId(GetForegroundWindow(), nullptr);
    DWORD me = GetCurrentThreadId();
    if (fg && fg != me) AttachThreadInput(me, fg, TRUE);
    BringWindowToTop(g_hwnd);
    BOOL ok_fg = SetForegroundWindow(g_hwnd);
    if (fg && fg != me) AttachThreadInput(me, fg, FALSE);
    if (!ok_fg) return fail(Err::Failed, "Windows refused to focus the window (it flashes instead)");
    return ok();
}

bool has_focus() { return GetForegroundWindow() == g_hwnd; }

std::int32_t state_events(bool enable)
{
    g_state_events = enable;
    if (enable) reset_state_tracking();
    return ok();
}

std::int32_t monitors(std::vector<WindowExtMonitor>& out)
{
    out.clear();
    for (auto& m : list_monitors()) out.push_back(m.m);
    if (out.empty()) return fail_os("EnumDisplayMonitors");
    return ok();
}

int window_monitor() { return monitor_index_of(MonitorFromWindow(g_hwnd, MONITOR_DEFAULTTONEAREST)); }

std::int32_t move_to_monitor(int index)
{
    auto v = list_monitors();
    const auto& m = v[(size_t)index].m;
    const bool zoomed = IsZoomed(g_hwnd) != 0;
    if (zoomed) ShowWindow(g_hwnd, SW_RESTORE);
    RECT wr{};
    GetWindowRect(g_hwnd, &wr);
    const int w = wr.right - wr.left, h = wr.bottom - wr.top;
    const int x = (int)(m.work_x + (m.work_width - w) / 2), y = (int)(m.work_y + (m.work_height - h) / 2);
    SetWindowPos(g_hwnd, nullptr, x, y, 0, 0, SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE);
    if (zoomed) ShowWindow(g_hwnd, SW_MAXIMIZE);
    return ok();
}

std::int32_t set_progress(int state, double value)
{
    static const TBPFLAG flags[] = {TBPF_NOPROGRESS, TBPF_NORMAL, TBPF_PAUSED, TBPF_ERROR, TBPF_INDETERMINATE};
    HWND h = g_hwnd;
    HRESULT hr = E_FAIL;
    if (!ui_run([&] {
            auto* tb = ui_taskbar();
            if (!tb) return;
            hr = tb->SetProgressState(h, flags[state]);
            if (SUCCEEDED(hr) && (state == 1 || state == 2 || state == 3))
                hr = tb->SetProgressValue(h, (ULONGLONG)std::llround(value * 10000.0), 10000);
        }))
        return last_code();
    if (FAILED(hr)) return fail_hr("ITaskbarList3::SetProgressState", hr);
    return ok();
}

std::int32_t request_attention(int kind)
{
    FLASHWINFO fi{sizeof(fi)};
    fi.hwnd = g_hwnd;
    if (kind == (int)WindowExtAttention::Stop)
        fi.dwFlags = FLASHW_STOP;
    else if (kind == (int)WindowExtAttention::Informational)
    {
        fi.dwFlags = FLASHW_ALL;
        fi.uCount = 3;
    }
    else
        fi.dwFlags = FLASHW_ALL | FLASHW_TIMERNOFG;
    FlashWindowEx(&fi);
    return ok();
}

std::int32_t tray_create()
{
    ensure();  // the game's icon is the default
    ok();
    if (!ui_run([] { ui_add_tray(false); })) return last_code();
    if (!g_tray && last_code() == 0) return fail(Err::Failed, "the tray icon could not be added");
    return last_code();
}

std::int32_t tray_destroy()
{
    if (!ui_run([] {
            NOTIFYICONDATAW nid{};
            nid.cbSize = sizeof(nid);
            nid.hWnd = g_ui;
            nid.uID = TRAY_UID;
            Shell_NotifyIconW(NIM_DELETE, &nid);
            g_tray = false;
            if (g_tray_icon)
            {
                DestroyIcon(g_tray_icon);
                g_tray_icon = nullptr;
            }
        }))
        return last_code();
    return ok();
}

bool tray_exists() { return g_tray; }

std::int32_t tray_update()
{
    ok();
    if (!ui_run([] { ui_add_tray(true); })) return last_code();
    return last_code();
}

std::int32_t tray_set_icon(const std::uint8_t* rgba, int width, int height, bool)
{
    BITMAPV5HEADER bi{};
    bi.bV5Size = sizeof(bi);
    bi.bV5Width = width;
    bi.bV5Height = -height;  // top-down
    bi.bV5Planes = 1;
    bi.bV5BitCount = 32;
    bi.bV5Compression = BI_BITFIELDS;
    bi.bV5RedMask = 0x00FF0000;
    bi.bV5GreenMask = 0x0000FF00;
    bi.bV5BlueMask = 0x000000FF;
    bi.bV5AlphaMask = 0xFF000000;
    void* bits = nullptr;
    HDC dc = GetDC(nullptr);
    HBITMAP color = CreateDIBSection(dc, (BITMAPINFO*)&bi, DIB_RGB_COLORS, &bits, nullptr, 0);
    ReleaseDC(nullptr, dc);
    if (!color || !bits) return fail_os("CreateDIBSection");
    auto* px = static_cast<std::uint8_t*>(bits);
    for (int i = 0; i < width * height; i++)
    {
        px[i * 4 + 0] = rgba[i * 4 + 2];
        px[i * 4 + 1] = rgba[i * 4 + 1];
        px[i * 4 + 2] = rgba[i * 4 + 0];
        px[i * 4 + 3] = rgba[i * 4 + 3];
    }
    HBITMAP mask = CreateBitmap(width, height, 1, 1, nullptr);
    ICONINFO ii{};
    ii.fIcon = TRUE;
    ii.hbmColor = color;
    ii.hbmMask = mask;
    HICON icon = CreateIconIndirect(&ii);
    DeleteObject(color);
    DeleteObject(mask);
    if (!icon) return fail_os("CreateIconIndirect");
    ok();
    if (!ui_run([icon] {
            HICON old = g_tray_icon;
            g_tray_icon = icon;
            ui_add_tray(true);
            if (old) DestroyIcon(old);
        }))
        return last_code();
    return last_code();
}

std::int32_t tray_menu_changed() { return ok(); }  // the menu is built when it opens

std::int32_t hotkey_register(int id, int key, int mods)
{
    BOOL res = FALSE;
    DWORD err = 0;
    if (!ui_run([&] {
            res = RegisterHotKey(g_ui, id, mods_to_win(mods), (UINT)key);
            if (!res) err = GetLastError();
        }))
        return last_code();
    if (!res)
    {
        if (err == ERROR_HOTKEY_ALREADY_REGISTERED) return fail(Err::AlreadyRegistered, "another program already uses this hotkey");
        return fail_os("RegisterHotKey", err);
    }
    return ok();
}

std::int32_t hotkey_unregister(int id)
{
    if (!g_ui) return ok();
    ui_run([id] { UnregisterHotKey(g_ui, id); });
    return ok();
}

std::int32_t drop_enable(bool enable)
{
    g_drop = enable;
    DragAcceptFiles(g_hwnd, enable ? TRUE : FALSE);
    if (enable)
    {
        // an elevated game still takes drops from a normal Explorer
        ChangeWindowMessageFilterEx(g_hwnd, WM_DROPFILES, MSGFLT_ALLOW, nullptr);
        ChangeWindowMessageFilterEx(g_hwnd, WM_COPYDATA, MSGFLT_ALLOW, nullptr);
        ChangeWindowMessageFilterEx(g_hwnd, 0x0049 /* WM_COPYGLOBALDATA */, MSGFLT_ALLOW, nullptr);
    }
    return ok();
}

std::int32_t prevent_sleep(int mode)
{
    EXECUTION_STATE es = ES_CONTINUOUS;
    if (mode >= 1) es |= ES_SYSTEM_REQUIRED;
    if (mode >= 2) es |= ES_DISPLAY_REQUIRED;
    EXECUTION_STATE prev = 0;
    // the request belongs to the thread that makes it: the UI thread lives as long as GMWindow
    if (mode == 0 && !g_ui) return ok();
    if (!ui_run([&] { prev = SetThreadExecutionState(es); })) return last_code();
    if (prev == 0) return fail_os("SetThreadExecutionState");
    return ok();
}

std::int32_t cursor_confine(const Rect&)
{
    ensure_timer();
    apply_confine();
    return ok();
}

std::int32_t cursor_release()
{
    if (g_confine_active)
    {
        ClipCursor(nullptr);
        g_confine_active = false;
    }
    return ok();
}

void shutdown()
{
    if (g_ui)
    {
        if (g_tray) tray_destroy();
        std::vector<int> ids;
        {
            std::lock_guard<std::recursive_mutex> lk(st().m);
            for (const auto& kv : st().hotkeys) ids.push_back(kv.first);
        }
        for (int id : ids) hotkey_unregister(id);
        if (g_taskbar_hidden && g_hwnd && IsWindow(g_hwnd)) set_taskbar_visible(true);
        if (g_hwnd && IsWindow(g_hwnd)) set_progress(0, 0);
        ui_run([] { SetThreadExecutionState(ES_CONTINUOUS); });
        ui_stop();
    }
    if (g_confine_active)
    {
        ClipCursor(nullptr);
        g_confine_active = false;
    }
    if (g_hwnd && IsWindow(g_hwnd))
    {
        KillTimer(g_hwnd, TIMER_ID);
        g_timer = false;
        if (g_drop) DragAcceptFiles(g_hwnd, FALSE);
        st().click_mode = 0;
        g_ct_through = false;
        if (g_transparent) set_transparent(0, 0);
        g_opacity = 1.0;
        apply_layered();
        if (g_borderless) set_borderless(false);
        remove_subclass();
    }
    g_drop = false;
    g_state_events = false;
    g_dragging = false;
    g_taskbar_hidden = false;
    g_transparent = 0;
    g_opacity = 1.0;
    g_hwnd = nullptr;
    g_forced = nullptr;
}
}  // namespace plat
}  // namespace gw
