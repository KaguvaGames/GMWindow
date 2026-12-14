// GMWindow API layer: argument checks, shared state and callbacks. The platform work is in gw_win.cpp / gw_mac.mm /
// gw_linux.cpp (namespace gw::plat). Every function resets the last error first; failures set it with a message.
#include "GMWindow_native.h"

#include <cmath>
#include <cstring>

using namespace gm::wire;
using namespace gm_structs;
using namespace gm_enums;

namespace gw
{
State& st()
{
    static State s;
    return s;
}

namespace
{
std::mutex g_err_m;
std::int32_t g_err_code = 0;
std::string g_err_msg;

const char* err_name(Err e)
{
    switch (e)
    {
        case Err::Ok: return "";
        case Err::NoWindow: return "the game's window was not found";
        case Err::InvalidArgument: return "invalid argument";
        case Err::Unsupported: return "not supported on this platform";
        case Err::InvalidId: return "no such id";
        case Err::AlreadyRegistered: return "already registered";
        case Err::Failed: return "the system call failed";
        case Err::NotCreated: return "the tray icon does not exist (window_ext_tray_create first)";
    }
    return "error";
}

bool is_num(double v) { return std::isfinite(v); }
}  // namespace

std::int32_t ok()
{
    std::lock_guard<std::mutex> lk(g_err_m);
    g_err_code = 0;
    g_err_msg.clear();
    return 0;
}

std::int32_t fail(Err code, const std::string& msg)
{
    std::lock_guard<std::mutex> lk(g_err_m);
    g_err_code = (std::int32_t)code;
    g_err_msg = msg.empty() ? err_name(code) : msg;
    return g_err_code;
}

std::int32_t last_code()
{
    std::lock_guard<std::mutex> lk(g_err_m);
    return g_err_code;
}

std::string last_message()
{
    std::lock_guard<std::mutex> lk(g_err_m);
    return g_err_msg;
}

bool in_hit_rect(double x, double y)
{
    std::lock_guard<std::recursive_mutex> lk(st().m);
    for (const auto& r : st().hit)
        if (r.contains(x, y)) return true;
    return false;
}

bool in_drag_rect(double x, double y)
{
    std::lock_guard<std::recursive_mutex> lk(st().m);
    bool in = false;
    for (const auto& r : st().drag)
        if (r.contains(x, y)) { in = true; break; }
    if (!in) return false;
    for (const auto& r : st().excl)
        if (r.contains(x, y)) return false;
    return true;
}

void emit_state(const WindowExtStateEvent& ev)
{
    if (st().shutting_down) return;
    GMFunction cb;
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        cb = st().on_state;
    }
    if (cb) cb.call(ev);
}

void emit_tray(int kind, int item)
{
    if (st().shutting_down) return;
    GMFunction cb;
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        cb = st().on_tray;
    }
    if (cb) cb.call(WindowExtTrayEvent{kind, item});
}

void emit_hotkey(int id)
{
    if (st().shutting_down) return;
    GMFunction cb;
    WindowExtHotkeyEvent ev{id, 0, 0};
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        auto it = st().hotkeys.find(id);
        if (it == st().hotkeys.end()) return;
        cb = it->second.cb;
        ev.key = it->second.key;
        ev.modifiers = it->second.mods;
    }
    if (cb) cb.call(ev);
}

void emit_drop(const std::vector<std::string>& files, double x, double y)
{
    if (st().shutting_down || files.empty()) return;
    GMFunction cb;
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        cb = st().on_drop;
    }
    if (cb) cb.call(WindowExtDropEvent{files, x, y});
}
}  // namespace gw

using namespace gw;

#define GW_NEED_WINDOW() \
    do { if (!plat::ensure()) return last_code(); } while (0)

// ---------------------------------------------------------------------------------------------------------------------
// Library
// ---------------------------------------------------------------------------------------------------------------------

std::string window_ext_get_version()
{
    ok();
    return std::string("GMWindow " GMWINDOW_VERSION " (") + plat::name() + ")";
}

std::int32_t window_ext_last_error_code() { return last_code(); }

std::string window_ext_last_error() { return last_message(); }

bool window_ext_is_supported(std::int32_t feature)
{
    ok();
    if (feature < 0 || feature > (std::int32_t)WindowExtFeature::CornerStyle)
    {
        fail(Err::InvalidArgument, "unknown WindowExtFeature " + std::to_string(feature));
        return false;
    }
    return plat::supported(feature);
}

std::int32_t window_ext_set_window_handle(double handle)
{
    ok();
    if (!is_num(handle) || handle < 0) return fail(Err::InvalidArgument, "handle must be int64(window_handle()) or 0");
    return plat::set_handle(handle);
}

double window_ext_get_window_handle()
{
    ok();
    if (!plat::ensure()) return 0;
    return plat::get_handle();
}

void window_ext_shutdown()
{
    st().shutting_down = true;
    plat::shutdown();
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        st().hit.clear();
        st().drag.clear();
        st().excl.clear();
        st().click_mode = 0;
        st().resize_border = 0;
        st().on_state = nullptr;
        st().on_tray = nullptr;
        st().on_drop = nullptr;
        st().hotkeys.clear();
        st().menu.clear();
        st().tray_tip.clear();
        st().cursor_confined = false;
        st().sleep_mode = 0;
    }
    st().shutting_down = false;
    ok();
}

// ---------------------------------------------------------------------------------------------------------------------
// Style
// ---------------------------------------------------------------------------------------------------------------------

std::int32_t window_ext_set_borderless(bool enable)
{
    ok();
    GW_NEED_WINDOW();
    return plat::set_borderless(enable);
}

bool window_ext_get_borderless()
{
    ok();
    if (!plat::ensure()) return false;
    return plat::get_borderless();
}

std::int32_t window_ext_set_topmost(bool enable)
{
    ok();
    GW_NEED_WINDOW();
    return plat::set_topmost(enable);
}

bool window_ext_get_topmost()
{
    ok();
    if (!plat::ensure()) return false;
    return plat::get_topmost();
}

std::int32_t window_ext_set_opacity(double alpha)
{
    ok();
    if (!is_num(alpha) || alpha < 0 || alpha > 1) return fail(Err::InvalidArgument, "alpha must be 0..1");
    GW_NEED_WINDOW();
    return plat::set_opacity(alpha);
}

double window_ext_get_opacity()
{
    ok();
    if (!plat::ensure()) return 1;
    return plat::get_opacity();
}

std::int32_t window_ext_set_transparent(std::int32_t mode, std::int32_t colour)
{
    ok();
    if (mode < 0 || mode > (std::int32_t)WindowExtTransparency::ColorKey)
        return fail(Err::InvalidArgument, "mode must be a WindowExtTransparency");
    if (mode == (std::int32_t)WindowExtTransparency::ColorKey && (colour < 0 || colour > 0xFFFFFF))
        return fail(Err::InvalidArgument, "colour must be a GameMaker colour (0..0xFFFFFF)");
    GW_NEED_WINDOW();
    return plat::set_transparent(mode, colour);
}

std::int32_t window_ext_get_transparent()
{
    ok();
    if (!plat::ensure()) return 0;
    return plat::get_transparent();
}

std::int32_t window_ext_set_click_through(std::int32_t mode)
{
    ok();
    if (mode < 0 || mode > (std::int32_t)WindowExtClickThrough::OutsideRects)
        return fail(Err::InvalidArgument, "mode must be a WindowExtClickThrough");
    GW_NEED_WINDOW();
    int old = st().click_mode.exchange(mode);
    std::int32_t r = plat::set_click_through(mode);
    if (r != 0) st().click_mode = old;
    return r;
}

std::int32_t window_ext_get_click_through()
{
    ok();
    return st().click_mode;
}

std::int32_t window_ext_hit_rect_add(double x, double y, double width, double height)
{
    ok();
    if (!is_num(x) || !is_num(y) || !is_num(width) || !is_num(height) || width < 0 || height < 0)
        return fail(Err::InvalidArgument, "the rect needs finite numbers and a size >= 0");
    std::int32_t idx;
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        if (st().hit.size() >= 1024) return fail(Err::InvalidArgument, "too many hit rects (1024)");
        st().hit.push_back(Rect{x, y, width, height});
        idx = (std::int32_t)st().hit.size() - 1;
    }
    st().rects_dirty = true;
    plat::rects_changed();
    return idx;
}

void window_ext_hit_rect_clear()
{
    ok();
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        st().hit.clear();
    }
    st().rects_dirty = true;
    plat::rects_changed();
}

std::int32_t window_ext_set_taskbar_visible(bool visible)
{
    ok();
    GW_NEED_WINDOW();
    return plat::set_taskbar_visible(visible);
}

std::int32_t window_ext_set_dark_mode(bool enable)
{
    ok();
    GW_NEED_WINDOW();
    return plat::set_dark_mode(enable);
}

std::int32_t window_ext_set_title_bar_color(std::int32_t colour, std::int32_t text_colour)
{
    ok();
    if (colour < -1 || colour > 0xFFFFFF || text_colour < -1 || text_colour > 0xFFFFFF)
        return fail(Err::InvalidArgument, "colours must be GameMaker colours or -1");
    GW_NEED_WINDOW();
    return plat::set_title_bar_color(colour, text_colour);
}

std::int32_t window_ext_set_corner_style(std::int32_t style)
{
    ok();
    if (style < 0 || style > (std::int32_t)WindowExtCorners::RoundSmall)
        return fail(Err::InvalidArgument, "style must be a WindowExtCorners");
    GW_NEED_WINDOW();
    return plat::set_corner_style(style);
}

// ---------------------------------------------------------------------------------------------------------------------
// Moving and resizing
// ---------------------------------------------------------------------------------------------------------------------

static std::int32_t add_rect(std::vector<Rect>& list, double x, double y, double w, double h)
{
    if (!is_num(x) || !is_num(y) || !is_num(w) || !is_num(h) || w < 0 || h < 0)
        return fail(Err::InvalidArgument, "the rect needs finite numbers and a size >= 0");
    std::int32_t idx;
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        if (list.size() >= 1024) return fail(Err::InvalidArgument, "too many rects (1024)");
        list.push_back(Rect{x, y, w, h});
        idx = (std::int32_t)list.size() - 1;
    }
    st().rects_dirty = true;
    plat::rects_changed();
    return idx;
}

std::int32_t window_ext_drag_rect_add(double x, double y, double width, double height)
{
    ok();
    if (!plat::supported((int)WindowExtFeature::DragRegions)) return fail(Err::Unsupported, "drag regions are not supported here; use window_ext_begin_drag");
    GW_NEED_WINDOW();
    return add_rect(st().drag, x, y, width, height);
}

std::int32_t window_ext_drag_exclude_add(double x, double y, double width, double height)
{
    ok();
    if (!plat::supported((int)WindowExtFeature::DragRegions)) return fail(Err::Unsupported, "drag regions are not supported here; use window_ext_begin_drag");
    GW_NEED_WINDOW();
    return add_rect(st().excl, x, y, width, height);
}

void window_ext_drag_rect_clear()
{
    ok();
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        st().drag.clear();
        st().excl.clear();
    }
    st().rects_dirty = true;
    plat::rects_changed();
}

std::int32_t window_ext_set_resize_border(std::int32_t pixels)
{
    ok();
    if (pixels < 0 || pixels > 256) return fail(Err::InvalidArgument, "pixels must be 0..256");
    if (pixels > 0 && !plat::supported((int)WindowExtFeature::DragRegions)) return fail(Err::Unsupported, "resize borders are not supported here; use window_ext_begin_resize");
    GW_NEED_WINDOW();
    int old;
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        old = st().resize_border;
        st().resize_border = pixels;
    }
    std::int32_t r = plat::set_resize_border(pixels);
    if (r != 0)
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        st().resize_border = old;
    }
    return r;
}

std::int32_t window_ext_begin_drag()
{
    ok();
    GW_NEED_WINDOW();
    return plat::begin_drag();
}

std::int32_t window_ext_begin_resize(std::int32_t edge)
{
    ok();
    if (edge < (std::int32_t)WindowExtEdge::Left || edge > (std::int32_t)WindowExtEdge::BottomRight)
        return fail(Err::InvalidArgument, "edge must be a WindowExtEdge");
    GW_NEED_WINDOW();
    return plat::begin_resize(edge);
}

// ---------------------------------------------------------------------------------------------------------------------
// State
// ---------------------------------------------------------------------------------------------------------------------

std::int32_t window_ext_minimize()
{
    ok();
    GW_NEED_WINDOW();
    return plat::minimize();
}

std::int32_t window_ext_maximize()
{
    ok();
    GW_NEED_WINDOW();
    return plat::maximize();
}

std::int32_t window_ext_restore()
{
    ok();
    GW_NEED_WINDOW();
    return plat::restore();
}

std::int32_t window_ext_get_state()
{
    ok();
    if (!plat::ensure()) return 0;
    return plat::get_state();
}

std::int32_t window_ext_set_visible(bool visible)
{
    ok();
    GW_NEED_WINDOW();
    return plat::set_visible(visible);
}

std::int32_t window_ext_focus()
{
    ok();
    GW_NEED_WINDOW();
    return plat::focus();
}

bool window_ext_has_focus()
{
    ok();
    if (!plat::ensure()) return false;
    return plat::has_focus();
}

std::int32_t window_ext_set_on_state(const GMFunction& callback)
{
    ok();
    if (!callback) return fail(Err::InvalidArgument, "callback must be a function");
    GW_NEED_WINDOW();
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        st().on_state = callback;
    }
    std::int32_t r = plat::state_events(true);
    if (r != 0)
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        st().on_state = nullptr;
    }
    return r;
}

std::int32_t window_ext_clear_on_state()
{
    ok();
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        st().on_state = nullptr;
    }
    if (plat::ensure()) plat::state_events(false);
    return ok();
}

// ---------------------------------------------------------------------------------------------------------------------
// Monitors
// ---------------------------------------------------------------------------------------------------------------------

WindowExtMonitorList window_ext_get_monitors()
{
    ok();
    WindowExtMonitorList list{};
    list.error = plat::monitors(list.monitors);
    list.count = (std::int32_t)list.monitors.size();
    return list;
}

std::int32_t window_ext_get_monitor_count()
{
    ok();
    std::vector<WindowExtMonitor> v;
    if (plat::monitors(v) != 0) return 0;
    return (std::int32_t)v.size();
}

std::int32_t window_ext_get_window_monitor()
{
    ok();
    if (!plat::ensure()) return -1;
    return plat::window_monitor();
}

std::int32_t window_ext_move_to_monitor(std::int32_t index)
{
    ok();
    GW_NEED_WINDOW();
    std::vector<WindowExtMonitor> v;
    std::int32_t r = plat::monitors(v);
    if (r != 0) return r;
    if (index < 0 || index >= (std::int32_t)v.size())
        return fail(Err::InvalidId, "no monitor " + std::to_string(index) + " (there are " + std::to_string(v.size()) + ")");
    return plat::move_to_monitor(index);
}

// ---------------------------------------------------------------------------------------------------------------------
// Taskbar / Dock
// ---------------------------------------------------------------------------------------------------------------------

std::int32_t window_ext_set_progress(std::int32_t state, double value)
{
    ok();
    if (state < 0 || state > (std::int32_t)WindowExtProgress::Indeterminate)
        return fail(Err::InvalidArgument, "state must be a WindowExtProgress");
    if (!is_num(value)) return fail(Err::InvalidArgument, "value must be 0..1");
    if (value < 0) value = 0;
    if (value > 1) value = 1;
    GW_NEED_WINDOW();
    return plat::set_progress(state, value);
}

std::int32_t window_ext_request_attention(std::int32_t kind)
{
    ok();
    if (kind < 0 || kind > (std::int32_t)WindowExtAttention::Critical)
        return fail(Err::InvalidArgument, "kind must be a WindowExtAttention");
    GW_NEED_WINDOW();
    return plat::request_attention(kind);
}

// ---------------------------------------------------------------------------------------------------------------------
// Tray
// ---------------------------------------------------------------------------------------------------------------------

std::int32_t window_ext_tray_create(std::string_view tooltip, const GMFunction& callback)
{
    ok();
    if (!callback) return fail(Err::InvalidArgument, "callback must be a function");
    if (!plat::supported((int)WindowExtFeature::Tray)) return fail(Err::Unsupported, "no tray icon on this platform yet");
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        st().on_tray = callback;
        st().tray_tip = std::string(tooltip);
    }
    if (plat::tray_exists()) return plat::tray_update();
    std::int32_t r = plat::tray_create();
    if (r != 0)
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        st().on_tray = nullptr;
    }
    return r;
}

std::int32_t window_ext_tray_destroy()
{
    ok();
    if (!plat::tray_exists()) return fail(Err::NotCreated);
    std::int32_t r = plat::tray_destroy();
    std::lock_guard<std::recursive_mutex> lk(st().m);
    st().on_tray = nullptr;
    return r;
}

bool window_ext_tray_exists()
{
    ok();
    return plat::tray_exists();
}

std::int32_t window_ext_tray_set_tooltip(std::string_view tooltip)
{
    ok();
    if (!plat::tray_exists()) return fail(Err::NotCreated);
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        st().tray_tip = std::string(tooltip);
    }
    return plat::tray_update();
}

std::int32_t window_ext_tray_set_icon(GMBuffer buffer, std::int32_t width, std::int32_t height, bool bgra, bool as_template)
{
    ok();
    if (!plat::tray_exists()) return fail(Err::NotCreated);
    if (width < 1 || height < 1 || width > 256 || height > 256) return fail(Err::InvalidArgument, "width and height must be 1..256");
    const std::uint64_t need = (std::uint64_t)width * (std::uint64_t)height * 4;
    if (!buffer.data() || buffer.length() < need)
        return fail(Err::InvalidArgument, "the buffer holds " + std::to_string(buffer.length()) + " bytes; width * height * 4 = " + std::to_string(need));
    std::vector<std::uint8_t> rgba((size_t)need);
    std::memcpy(rgba.data(), buffer.data(), (size_t)need);
    if (bgra)
        for (size_t i = 0; i < rgba.size(); i += 4) std::swap(rgba[i], rgba[i + 2]);
    return plat::tray_set_icon(rgba.data(), width, height, as_template);
}

std::int32_t window_ext_tray_menu_add(std::int32_t id, std::string_view text, std::int32_t flags)
{
    ok();
    if (flags < 0 || flags > 7) return fail(Err::InvalidArgument, "flags must be WindowExtMenuFlag bits");
    const bool sep = (flags & (int)WindowExtMenuFlag::Separator) != 0;
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        if (!sep)
        {
            if (id < 0) return fail(Err::InvalidArgument, "id must be >= 0");
            for (const auto& m : st().menu)
                if (!(m.flags & (int)WindowExtMenuFlag::Separator) && m.id == id)
                    return fail(Err::InvalidArgument, "menu id " + std::to_string(id) + " is already used");
        }
        if (st().menu.size() >= 256) return fail(Err::InvalidArgument, "too many menu items (256)");
        st().menu.push_back(MenuItem{sep ? -1 : id, sep ? std::string() : std::string(text), flags});
    }
    if (plat::tray_exists()) return plat::tray_menu_changed();
    return ok();
}

std::int32_t window_ext_tray_menu_set(std::int32_t id, std::string_view text, std::int32_t flags)
{
    ok();
    if (flags < 0 || flags > 7 || (flags & (int)WindowExtMenuFlag::Separator))
        return fail(Err::InvalidArgument, "flags must be Checked / Disabled bits");
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        MenuItem* found = nullptr;
        for (auto& m : st().menu)
            if (!(m.flags & (int)WindowExtMenuFlag::Separator) && m.id == id) found = &m;
        if (!found) return fail(Err::InvalidId, "no menu item " + std::to_string(id));
        found->text = std::string(text);
        found->flags = flags;
    }
    if (plat::tray_exists()) return plat::tray_menu_changed();
    return ok();
}

std::int32_t window_ext_tray_menu_clear()
{
    ok();
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        st().menu.clear();
    }
    if (plat::tray_exists()) return plat::tray_menu_changed();
    return ok();
}

// ---------------------------------------------------------------------------------------------------------------------
// Hotkeys
// ---------------------------------------------------------------------------------------------------------------------

std::int32_t window_ext_hotkey_register(std::int32_t key, std::int32_t modifiers, const GMFunction& callback)
{
    ok();
    if (key < 1 || key > 255) return fail(Err::InvalidArgument, "key must be a GameMaker key code (1..255)");
    if (modifiers < 0 || modifiers > 15) return fail(Err::InvalidArgument, "modifiers must be WindowExtMod flags");
    if (!callback) return fail(Err::InvalidArgument, "callback must be a function");
    if (!plat::supported((int)WindowExtFeature::Hotkeys)) return fail(Err::Unsupported, "no global hotkeys here (on a Wayland desktop only the compositor sees keys pressed in other programs)");
    int id;
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        for (const auto& kv : st().hotkeys)
            if (kv.second.key == key && kv.second.mods == modifiers)
                return fail(Err::AlreadyRegistered, "this game already registered that hotkey (id " + std::to_string(kv.first) + ")");
        id = st().next_hotkey++;
        st().hotkeys[id] = Hotkey{id, key, modifiers, callback};
    }
    std::int32_t r = plat::hotkey_register(id, key, modifiers);
    if (r != 0)
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        st().hotkeys.erase(id);
        return r;
    }
    return id;
}

std::int32_t window_ext_hotkey_unregister(std::int32_t id)
{
    ok();
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        if (st().hotkeys.find(id) == st().hotkeys.end()) return fail(Err::InvalidId, "no hotkey " + std::to_string(id));
    }
    std::int32_t r = plat::hotkey_unregister(id);
    std::lock_guard<std::recursive_mutex> lk(st().m);
    st().hotkeys.erase(id);
    return r;
}

std::int32_t window_ext_hotkey_unregister_all()
{
    ok();
    std::vector<int> ids;
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        for (const auto& kv : st().hotkeys) ids.push_back(kv.first);
    }
    for (int id : ids) plat::hotkey_unregister(id);
    std::lock_guard<std::recursive_mutex> lk(st().m);
    st().hotkeys.clear();
    return ok();
}

// ---------------------------------------------------------------------------------------------------------------------
// Drop
// ---------------------------------------------------------------------------------------------------------------------

std::int32_t window_ext_drop_enable(const GMFunction& callback)
{
    ok();
    if (!callback) return fail(Err::InvalidArgument, "callback must be a function");
    GW_NEED_WINDOW();
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        st().on_drop = callback;
    }
    std::int32_t r = plat::drop_enable(true);
    if (r != 0)
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        st().on_drop = nullptr;
    }
    return r;
}

std::int32_t window_ext_drop_disable()
{
    ok();
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        st().on_drop = nullptr;
    }
    if (!plat::ensure()) return last_code();
    return plat::drop_enable(false);
}

// ---------------------------------------------------------------------------------------------------------------------
// Power and cursor
// ---------------------------------------------------------------------------------------------------------------------

std::int32_t window_ext_prevent_sleep(std::int32_t mode)
{
    ok();
    if (mode < 0 || mode > (std::int32_t)WindowExtSleep::Display) return fail(Err::InvalidArgument, "mode must be a WindowExtSleep");
    std::int32_t r = plat::prevent_sleep(mode);
    if (r == 0)
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        st().sleep_mode = mode;
    }
    return r;
}

std::int32_t window_ext_cursor_confine(double x, double y, double width, double height)
{
    ok();
    if (!is_num(x) || !is_num(y) || !is_num(width) || !is_num(height)) return fail(Err::InvalidArgument, "the rect needs finite numbers");
    GW_NEED_WINDOW();
    Rect r{x, y, width, height};
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        st().cursor_rect = r;
        st().cursor_confined = true;
    }
    std::int32_t res = plat::cursor_confine(r);
    if (res != 0)
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        st().cursor_confined = false;
    }
    return res;
}

std::int32_t window_ext_cursor_release()
{
    ok();
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        st().cursor_confined = false;
    }
    return plat::cursor_release();
}

bool window_ext_cursor_is_confined()
{
    ok();
    std::lock_guard<std::recursive_mutex> lk(st().m);
    return st().cursor_confined;
}
