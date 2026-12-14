// GMWindow: state shared by the API layer (GMWindow_native.cpp) and the platform backends (gw_win.cpp, gw_mac.mm,
// gw_linux.cpp). Each backend implements the functions of namespace gw::plat.
#pragma once

#include "native/GMWindowInternal_native.h"

#include <atomic>
#include <cstdint>
#include <map>
#include <mutex>
#include <string>
#include <vector>

#define GMWINDOW_VERSION "1.0.0"

namespace gw
{
using gm::wire::GMFunction;
using Err = gm_enums::WindowExtError;

struct Rect
{
    double x = 0, y = 0, w = 0, h = 0;
    bool contains(double px, double py) const { return px >= x && py >= y && px < x + w && py < y + h; }
};

struct Hotkey
{
    int id = 0, key = 0, mods = 0;
    GMFunction cb;
};

struct MenuItem
{
    int id = 0;
    std::string text;
    int flags = 0;
};

// Everything the GML calls set up. Guarded by m: backends read it from their own threads (tray / hotkeys / timers).
struct State
{
    std::recursive_mutex m;
    std::vector<Rect> hit, drag, excl;
    std::atomic<bool> rects_dirty{false};
    std::atomic<int> click_mode{0};
    int resize_border = 0;
    GMFunction on_state, on_tray, on_drop;
    std::map<int, Hotkey> hotkeys;
    int next_hotkey = 1;
    std::vector<MenuItem> menu;
    std::string tray_tip;
    bool cursor_confined = false;
    Rect cursor_rect;
    int sleep_mode = 0;
    std::atomic<bool> shutting_down{false};
};
State& st();

// Last error (thread-safe). Every API call starts with ok() and ends with whatever fail() set.
std::int32_t ok();
std::int32_t fail(Err code, const std::string& msg);
inline std::int32_t fail(Err code) { return fail(code, ""); }
std::int32_t last_code();
std::string last_message();

// Hit tests in window-relative units, under st().m
bool in_hit_rect(double x, double y);
bool in_drag_rect(double x, double y);  // in a drag rect and in no exclude rect

// Events: copy the callback under the lock, call it outside (GMFunction::call only queues it for the game thread)
void emit_state(const gm_structs::WindowExtStateEvent& ev);
void emit_tray(int kind, int item);
void emit_hotkey(int id);
void emit_drop(const std::vector<std::string>& files, double x, double y);

// GameMaker colour (0x00BBGGRR) -> components 0..255
inline int col_r(std::int32_t c) { return c & 0xFF; }
inline int col_g(std::int32_t c) { return (c >> 8) & 0xFF; }
inline int col_b(std::int32_t c) { return (c >> 16) & 0xFF; }

// Paths from the OS -> forward slashes
inline std::string slashes(std::string s)
{
    for (auto& ch : s)
        if (ch == '\\') ch = '/';
    return s;
}

namespace plat
{
const char* name();  // "windows", "macos", "linux-x11", "linux-xwayland"
bool supported(int feature);

// The window. ensure() finds it when needed and returns false (with NoWindow set) when there is none.
bool ensure();
std::int32_t set_handle(double handle);  // 0 = find it again by itself
double get_handle();

std::int32_t set_borderless(bool enable);
bool get_borderless();
std::int32_t set_topmost(bool enable);
bool get_topmost();
std::int32_t set_opacity(double alpha);
double get_opacity();
std::int32_t set_transparent(int mode, std::int32_t colour);
int get_transparent();
std::int32_t set_click_through(int mode);  // the mode is already in st().click_mode
std::int32_t set_taskbar_visible(bool visible);
std::int32_t set_dark_mode(bool enable);
std::int32_t set_title_bar_color(std::int32_t colour, std::int32_t text_colour);
std::int32_t set_corner_style(int style);

std::int32_t set_resize_border(int pixels);  // already in st().resize_border
void rects_changed();                        // hit / drag rects changed
std::int32_t begin_drag();
std::int32_t begin_resize(int edge);

std::int32_t minimize();
std::int32_t maximize();
std::int32_t restore();
int get_state();
std::int32_t set_visible(bool visible);
std::int32_t focus();
bool has_focus();
std::int32_t state_events(bool enable);

std::int32_t monitors(std::vector<gm_structs::WindowExtMonitor>& out);
int window_monitor();
std::int32_t move_to_monitor(int index);

std::int32_t set_progress(int state, double value);
std::int32_t request_attention(int kind);

std::int32_t tray_create();   // tooltip / menu / callback are in st()
std::int32_t tray_destroy();
bool tray_exists();
std::int32_t tray_update();   // tooltip changed
std::int32_t tray_set_icon(const std::uint8_t* rgba, int width, int height, bool as_template);
std::int32_t tray_menu_changed();

std::int32_t hotkey_register(int id, int key, int mods);
std::int32_t hotkey_unregister(int id);

std::int32_t drop_enable(bool enable);

std::int32_t prevent_sleep(int mode);
std::int32_t cursor_confine(const Rect& r);  // r.w / r.h <= 0: the whole game area
std::int32_t cursor_release();

void shutdown();
}  // namespace plat
}  // namespace gw
