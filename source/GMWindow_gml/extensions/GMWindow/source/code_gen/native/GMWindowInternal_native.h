// ##### extgen :: Auto-generated file do not edit!! #####

#pragma once
#include <cstdint>
#include <string_view>
#include <vector>
#include <array>
#include <optional>
#include "core/GMExtWire.h"

namespace gm_consts
{
}


namespace gm_enums
{
    enum class WindowExtError : std::int32_t
    {
        Ok = 0,
        NoWindow = -1,
        InvalidArgument = -2,
        Unsupported = -3,
        InvalidId = -4,
        AlreadyRegistered = -5,
        Failed = -6,
        NotCreated = -7
    };

    enum class WindowExtFeature : std::int32_t
    {
        Borderless = 0,
        TransparentPerPixel = 1,
        TransparentColorKey = 2,
        ClickThrough = 3,
        Topmost = 4,
        Opacity = 5,
        DragRegions = 6,
        BeginDrag = 7,
        StateEvents = 8,
        Monitors = 9,
        Progress = 10,
        Attention = 11,
        Tray = 12,
        Hotkeys = 13,
        FileDrop = 14,
        PreventSleep = 15,
        DarkMode = 16,
        TitleBarColor = 17,
        CursorConfine = 18,
        TaskbarVisibility = 19,
        CornerStyle = 20
    };

    enum class WindowExtState : std::int32_t
    {
        Normal = 0,
        Minimized = 1,
        Maximized = 2,
        Fullscreen = 3,
        Hidden = 4
    };

    enum class WindowExtTransparency : std::int32_t
    {
        None = 0,
        PerPixel = 1,
        ColorKey = 2
    };

    enum class WindowExtClickThrough : std::int32_t
    {
        Off = 0,
        Whole = 1,
        OutsideRects = 2
    };

    enum class WindowExtEdge : std::int32_t
    {
        Left = 1,
        Right = 2,
        Top = 3,
        Bottom = 4,
        TopLeft = 5,
        TopRight = 6,
        BottomLeft = 7,
        BottomRight = 8
    };

    enum class WindowExtProgress : std::int32_t
    {
        None = 0,
        Normal = 1,
        Paused = 2,
        Error = 3,
        Indeterminate = 4
    };

    enum class WindowExtAttention : std::int32_t
    {
        Stop = 0,
        Informational = 1,
        Critical = 2
    };

    enum class WindowExtSleep : std::int32_t
    {
        Allow = 0,
        System = 1,
        Display = 2
    };

    enum class WindowExtCorners : std::int32_t
    {
        Default = 0,
        Square = 1,
        Round = 2,
        RoundSmall = 3
    };

    enum class WindowExtMod : std::int32_t
    {
        None = 0,
        Shift = 1,
        Ctrl = 2,
        Alt = 4,
        Super = 8
    };

    enum class WindowExtStateKind : std::int32_t
    {
        StateChanged = 0,
        FocusGained = 1,
        FocusLost = 2,
        Moved = 3,
        Resized = 4,
        MonitorChanged = 5
    };

    enum class WindowExtTrayKind : std::int32_t
    {
        Click = 0,
        DoubleClick = 1,
        RightClick = 2,
        MenuItem = 3
    };

    enum class WindowExtMenuFlag : std::int32_t
    {
        None = 0,
        Separator = 1,
        Checked = 2,
        Disabled = 4
    };

}


namespace gm_structs
{
    struct WindowExtMonitor;
    struct WindowExtStateEvent;
    struct WindowExtTrayEvent;
    struct WindowExtHotkeyEvent;
    struct WindowExtDropEvent;
    struct WindowExtMonitorList;

    struct WindowExtMonitor
    {
        std::int32_t index;
        std::string name;
        bool is_primary;
        double x;
        double y;
        double width;
        double height;
        double work_x;
        double work_y;
        double work_width;
        double work_height;
        double scale;
        double dpi;
        double refresh_rate;
    };

    struct WindowExtStateEvent
    {
        std::int32_t kind;
        std::int32_t state;
        std::int32_t previous;
        bool focused;
        double x;
        double y;
        double width;
        double height;
        std::int32_t monitor;
    };

    struct WindowExtTrayEvent
    {
        std::int32_t kind;
        std::int32_t item;
    };

    struct WindowExtHotkeyEvent
    {
        std::int32_t id;
        std::int32_t key;
        std::int32_t modifiers;
    };

    struct WindowExtDropEvent
    {
        std::vector<std::string> files;
        double x;
        double y;
    };

    struct WindowExtMonitorList
    {
        std::int32_t error;
        std::int32_t count;
        std::vector<gm_structs::WindowExtMonitor> monitors;
    };

}

namespace gm::wire::codec
{
    template<>
    inline void writeValue<gm_structs::WindowExtMonitor>(gm::byteio::IByteWriter& _buf, const gm_structs::WindowExtMonitor& obj)
    {
        gm::wire::codec::writeValue(_buf, obj.index);
        gm::wire::codec::writeValue(_buf, obj.name);
        gm::wire::codec::writeValue(_buf, obj.is_primary);
        gm::wire::codec::writeValue(_buf, obj.x);
        gm::wire::codec::writeValue(_buf, obj.y);
        gm::wire::codec::writeValue(_buf, obj.width);
        gm::wire::codec::writeValue(_buf, obj.height);
        gm::wire::codec::writeValue(_buf, obj.work_x);
        gm::wire::codec::writeValue(_buf, obj.work_y);
        gm::wire::codec::writeValue(_buf, obj.work_width);
        gm::wire::codec::writeValue(_buf, obj.work_height);
        gm::wire::codec::writeValue(_buf, obj.scale);
        gm::wire::codec::writeValue(_buf, obj.dpi);
        gm::wire::codec::writeValue(_buf, obj.refresh_rate);
    }

    template<>
    inline gm_structs::WindowExtMonitor readValue<gm_structs::WindowExtMonitor>(gm::byteio::BufferReader& _buf)
    {
        gm_structs::WindowExtMonitor obj;
        obj.index = gm::wire::codec::readValue<std::int32_t>(_buf);
        obj.name = gm::wire::codec::readValue<std::string>(_buf);
        obj.is_primary = gm::wire::codec::readValue<bool>(_buf);
        obj.x = gm::wire::codec::readValue<double>(_buf);
        obj.y = gm::wire::codec::readValue<double>(_buf);
        obj.width = gm::wire::codec::readValue<double>(_buf);
        obj.height = gm::wire::codec::readValue<double>(_buf);
        obj.work_x = gm::wire::codec::readValue<double>(_buf);
        obj.work_y = gm::wire::codec::readValue<double>(_buf);
        obj.work_width = gm::wire::codec::readValue<double>(_buf);
        obj.work_height = gm::wire::codec::readValue<double>(_buf);
        obj.scale = gm::wire::codec::readValue<double>(_buf);
        obj.dpi = gm::wire::codec::readValue<double>(_buf);
        obj.refresh_rate = gm::wire::codec::readValue<double>(_buf);
        return obj;
    }

    template<>
    inline void writeValue<gm_structs::WindowExtStateEvent>(gm::byteio::IByteWriter& _buf, const gm_structs::WindowExtStateEvent& obj)
    {
        gm::wire::codec::writeValue(_buf, obj.kind);
        gm::wire::codec::writeValue(_buf, obj.state);
        gm::wire::codec::writeValue(_buf, obj.previous);
        gm::wire::codec::writeValue(_buf, obj.focused);
        gm::wire::codec::writeValue(_buf, obj.x);
        gm::wire::codec::writeValue(_buf, obj.y);
        gm::wire::codec::writeValue(_buf, obj.width);
        gm::wire::codec::writeValue(_buf, obj.height);
        gm::wire::codec::writeValue(_buf, obj.monitor);
    }

    template<>
    inline gm_structs::WindowExtStateEvent readValue<gm_structs::WindowExtStateEvent>(gm::byteio::BufferReader& _buf)
    {
        gm_structs::WindowExtStateEvent obj;
        obj.kind = gm::wire::codec::readValue<std::int32_t>(_buf);
        obj.state = gm::wire::codec::readValue<std::int32_t>(_buf);
        obj.previous = gm::wire::codec::readValue<std::int32_t>(_buf);
        obj.focused = gm::wire::codec::readValue<bool>(_buf);
        obj.x = gm::wire::codec::readValue<double>(_buf);
        obj.y = gm::wire::codec::readValue<double>(_buf);
        obj.width = gm::wire::codec::readValue<double>(_buf);
        obj.height = gm::wire::codec::readValue<double>(_buf);
        obj.monitor = gm::wire::codec::readValue<std::int32_t>(_buf);
        return obj;
    }

    template<>
    inline void writeValue<gm_structs::WindowExtTrayEvent>(gm::byteio::IByteWriter& _buf, const gm_structs::WindowExtTrayEvent& obj)
    {
        gm::wire::codec::writeValue(_buf, obj.kind);
        gm::wire::codec::writeValue(_buf, obj.item);
    }

    template<>
    inline gm_structs::WindowExtTrayEvent readValue<gm_structs::WindowExtTrayEvent>(gm::byteio::BufferReader& _buf)
    {
        gm_structs::WindowExtTrayEvent obj;
        obj.kind = gm::wire::codec::readValue<std::int32_t>(_buf);
        obj.item = gm::wire::codec::readValue<std::int32_t>(_buf);
        return obj;
    }

    template<>
    inline void writeValue<gm_structs::WindowExtHotkeyEvent>(gm::byteio::IByteWriter& _buf, const gm_structs::WindowExtHotkeyEvent& obj)
    {
        gm::wire::codec::writeValue(_buf, obj.id);
        gm::wire::codec::writeValue(_buf, obj.key);
        gm::wire::codec::writeValue(_buf, obj.modifiers);
    }

    template<>
    inline gm_structs::WindowExtHotkeyEvent readValue<gm_structs::WindowExtHotkeyEvent>(gm::byteio::BufferReader& _buf)
    {
        gm_structs::WindowExtHotkeyEvent obj;
        obj.id = gm::wire::codec::readValue<std::int32_t>(_buf);
        obj.key = gm::wire::codec::readValue<std::int32_t>(_buf);
        obj.modifiers = gm::wire::codec::readValue<std::int32_t>(_buf);
        return obj;
    }

    template<>
    inline void writeValue<gm_structs::WindowExtDropEvent>(gm::byteio::IByteWriter& _buf, const gm_structs::WindowExtDropEvent& obj)
    {
        gm::wire::codec::writeValue(_buf, obj.files);
        gm::wire::codec::writeValue(_buf, obj.x);
        gm::wire::codec::writeValue(_buf, obj.y);
    }

    template<>
    inline gm_structs::WindowExtDropEvent readValue<gm_structs::WindowExtDropEvent>(gm::byteio::BufferReader& _buf)
    {
        gm_structs::WindowExtDropEvent obj;
        obj.files = gm::wire::codec::readVector<std::string>(_buf);
        obj.x = gm::wire::codec::readValue<double>(_buf);
        obj.y = gm::wire::codec::readValue<double>(_buf);
        return obj;
    }

    template<>
    inline void writeValue<gm_structs::WindowExtMonitorList>(gm::byteio::IByteWriter& _buf, const gm_structs::WindowExtMonitorList& obj)
    {
        gm::wire::codec::writeValue(_buf, obj.error);
        gm::wire::codec::writeValue(_buf, obj.count);
        gm::wire::codec::writeValue(_buf, obj.monitors);
    }

    template<>
    inline gm_structs::WindowExtMonitorList readValue<gm_structs::WindowExtMonitorList>(gm::byteio::BufferReader& _buf)
    {
        gm_structs::WindowExtMonitorList obj;
        obj.error = gm::wire::codec::readValue<std::int32_t>(_buf);
        obj.count = gm::wire::codec::readValue<std::int32_t>(_buf);
        obj.monitors = gm::wire::codec::readVector<gm_structs::WindowExtMonitor>(_buf);
        return obj;
    }

}

namespace gm::wire::details
{
    template<>
    struct gm_struct_traits<gm_structs::WindowExtMonitor>
    {
        static constexpr bool is_gm_struct = true;
        static constexpr std::uint32_t codec_id = 0;
    };

    template<>
    struct gm_struct_traits<gm_structs::WindowExtStateEvent>
    {
        static constexpr bool is_gm_struct = true;
        static constexpr std::uint32_t codec_id = 1;
    };

    template<>
    struct gm_struct_traits<gm_structs::WindowExtTrayEvent>
    {
        static constexpr bool is_gm_struct = true;
        static constexpr std::uint32_t codec_id = 2;
    };

    template<>
    struct gm_struct_traits<gm_structs::WindowExtHotkeyEvent>
    {
        static constexpr bool is_gm_struct = true;
        static constexpr std::uint32_t codec_id = 3;
    };

    template<>
    struct gm_struct_traits<gm_structs::WindowExtDropEvent>
    {
        static constexpr bool is_gm_struct = true;
        static constexpr std::uint32_t codec_id = 4;
    };

    template<>
    struct gm_struct_traits<gm_structs::WindowExtMonitorList>
    {
        static constexpr bool is_gm_struct = true;
        static constexpr std::uint32_t codec_id = 5;
    };

}

std::string window_ext_get_version();
std::int32_t window_ext_last_error_code();
std::string window_ext_last_error();
bool window_ext_is_supported(std::int32_t feature);
std::int32_t window_ext_set_window_handle(double handle);
double window_ext_get_window_handle();
void window_ext_shutdown();
std::int32_t window_ext_set_borderless(bool enable);
bool window_ext_get_borderless();
std::int32_t window_ext_set_topmost(bool enable);
bool window_ext_get_topmost();
std::int32_t window_ext_set_opacity(double alpha);
double window_ext_get_opacity();
std::int32_t window_ext_set_transparent(std::int32_t mode, std::int32_t colour);
std::int32_t window_ext_get_transparent();
std::int32_t window_ext_set_click_through(std::int32_t mode);
std::int32_t window_ext_get_click_through();
std::int32_t window_ext_hit_rect_add(double x, double y, double width, double height);
void window_ext_hit_rect_clear();
std::int32_t window_ext_set_taskbar_visible(bool visible);
std::int32_t window_ext_set_dark_mode(bool enable);
std::int32_t window_ext_set_title_bar_color(std::int32_t colour, std::int32_t text_colour);
std::int32_t window_ext_set_corner_style(std::int32_t style);
std::int32_t window_ext_drag_rect_add(double x, double y, double width, double height);
std::int32_t window_ext_drag_exclude_add(double x, double y, double width, double height);
void window_ext_drag_rect_clear();
std::int32_t window_ext_set_resize_border(std::int32_t pixels);
std::int32_t window_ext_begin_drag();
std::int32_t window_ext_begin_resize(std::int32_t edge);
std::int32_t window_ext_minimize();
std::int32_t window_ext_maximize();
std::int32_t window_ext_restore();
std::int32_t window_ext_get_state();
std::int32_t window_ext_set_visible(bool visible);
std::int32_t window_ext_focus();
bool window_ext_has_focus();
std::int32_t window_ext_set_on_state(const gm::wire::GMFunction& callback);
std::int32_t window_ext_clear_on_state();
gm_structs::WindowExtMonitorList window_ext_get_monitors();
std::int32_t window_ext_get_monitor_count();
std::int32_t window_ext_get_window_monitor();
std::int32_t window_ext_move_to_monitor(std::int32_t index);
std::int32_t window_ext_set_progress(std::int32_t state, double value);
std::int32_t window_ext_request_attention(std::int32_t kind);
std::int32_t window_ext_tray_create(std::string_view tooltip, const gm::wire::GMFunction& callback);
std::int32_t window_ext_tray_destroy();
bool window_ext_tray_exists();
std::int32_t window_ext_tray_set_tooltip(std::string_view tooltip);
std::int32_t window_ext_tray_set_icon(gm::wire::GMBuffer buffer, std::int32_t width, std::int32_t height, bool bgra, bool as_template);
std::int32_t window_ext_tray_menu_add(std::int32_t id, std::string_view text, std::int32_t flags);
std::int32_t window_ext_tray_menu_set(std::int32_t id, std::string_view text, std::int32_t flags);
std::int32_t window_ext_tray_menu_clear();
std::int32_t window_ext_hotkey_register(std::int32_t key, std::int32_t modifiers, const gm::wire::GMFunction& callback);
std::int32_t window_ext_hotkey_unregister(std::int32_t id);
std::int32_t window_ext_hotkey_unregister_all();
std::int32_t window_ext_drop_enable(const gm::wire::GMFunction& callback);
std::int32_t window_ext_drop_disable();
std::int32_t window_ext_prevent_sleep(std::int32_t mode);
std::int32_t window_ext_cursor_confine(double x, double y, double width, double height);
std::int32_t window_ext_cursor_release();
bool window_ext_cursor_is_confined();
