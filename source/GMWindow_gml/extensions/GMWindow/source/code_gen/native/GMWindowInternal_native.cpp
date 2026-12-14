// ##### extgen :: Auto-generated file do not edit!! #####

#include "GMWindowInternal_native.h"
#include "GMWindowInternal_exports.h"

using namespace gm_structs;
using namespace gm::wire::codec;

static gm::runtime::DispatchQueue __dispatch_queue;

// Internal function used for fetching dispatched function calls to GML
GMEXPORT double __EXT_NATIVE__GMWindow_invocation_handler(char* __ret_buffer, double __ret_buffer_length)
{
    gm::byteio::BufferWriter __bw{ __ret_buffer, static_cast<size_t>(__ret_buffer_length) };
    return __dispatch_queue.fetch(__bw);
}

static std::queue<gm::wire::GMBuffer> __buffer_queue;

// Internal function used for queueing buffers to native code
GMEXPORT double __EXT_NATIVE__GMWindow_queue_buffer(char* __arg_buffer, double __arg_buffer_length)
{
    gm::wire::GMBuffer __buff{__arg_buffer, static_cast<uint64_t>(__arg_buffer_length)};
    __buffer_queue.push(__buff);

    return 1.0;
}

GMEXPORT char* __EXT_NATIVE__window_ext_get_version()
{
    static std::string __result;
    __result = window_ext_get_version();
    return (char*)__result.c_str();
}

GMEXPORT double __EXT_NATIVE__window_ext_last_error_code()
{
    auto&& __result = window_ext_last_error_code();
    return static_cast<double>(__result);
}

GMEXPORT char* __EXT_NATIVE__window_ext_last_error()
{
    static std::string __result;
    __result = window_ext_last_error();
    return (char*)__result.c_str();
}

GMEXPORT double __EXT_NATIVE__window_ext_is_supported(double feature)
{
    auto&& __result = window_ext_is_supported(static_cast<std::int32_t>(feature));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_set_window_handle(double handle)
{
    auto&& __result = window_ext_set_window_handle(static_cast<double>(handle));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_get_window_handle()
{
    auto&& __result = window_ext_get_window_handle();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_shutdown()
{
    window_ext_shutdown();
    return 0;
}

GMEXPORT double __EXT_NATIVE__window_ext_set_borderless(double enable)
{
    auto&& __result = window_ext_set_borderless(static_cast<bool>(enable));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_get_borderless()
{
    auto&& __result = window_ext_get_borderless();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_set_topmost(double enable)
{
    auto&& __result = window_ext_set_topmost(static_cast<bool>(enable));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_get_topmost()
{
    auto&& __result = window_ext_get_topmost();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_set_opacity(double alpha)
{
    auto&& __result = window_ext_set_opacity(static_cast<double>(alpha));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_get_opacity()
{
    auto&& __result = window_ext_get_opacity();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_set_transparent(double mode, double colour)
{
    auto&& __result = window_ext_set_transparent(static_cast<std::int32_t>(mode), static_cast<std::int32_t>(colour));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_get_transparent()
{
    auto&& __result = window_ext_get_transparent();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_set_click_through(double mode)
{
    auto&& __result = window_ext_set_click_through(static_cast<std::int32_t>(mode));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_get_click_through()
{
    auto&& __result = window_ext_get_click_through();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_hit_rect_add(double x, double y, double width, double height)
{
    auto&& __result = window_ext_hit_rect_add(static_cast<double>(x), static_cast<double>(y), static_cast<double>(width), static_cast<double>(height));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_hit_rect_clear()
{
    window_ext_hit_rect_clear();
    return 0;
}

GMEXPORT double __EXT_NATIVE__window_ext_set_taskbar_visible(double visible)
{
    auto&& __result = window_ext_set_taskbar_visible(static_cast<bool>(visible));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_set_dark_mode(double enable)
{
    auto&& __result = window_ext_set_dark_mode(static_cast<bool>(enable));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_set_title_bar_color(double colour, double text_colour)
{
    auto&& __result = window_ext_set_title_bar_color(static_cast<std::int32_t>(colour), static_cast<std::int32_t>(text_colour));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_set_corner_style(double style)
{
    auto&& __result = window_ext_set_corner_style(static_cast<std::int32_t>(style));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_drag_rect_add(double x, double y, double width, double height)
{
    auto&& __result = window_ext_drag_rect_add(static_cast<double>(x), static_cast<double>(y), static_cast<double>(width), static_cast<double>(height));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_drag_exclude_add(double x, double y, double width, double height)
{
    auto&& __result = window_ext_drag_exclude_add(static_cast<double>(x), static_cast<double>(y), static_cast<double>(width), static_cast<double>(height));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_drag_rect_clear()
{
    window_ext_drag_rect_clear();
    return 0;
}

GMEXPORT double __EXT_NATIVE__window_ext_set_resize_border(double pixels)
{
    auto&& __result = window_ext_set_resize_border(static_cast<std::int32_t>(pixels));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_begin_drag()
{
    auto&& __result = window_ext_begin_drag();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_begin_resize(double edge)
{
    auto&& __result = window_ext_begin_resize(static_cast<std::int32_t>(edge));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_minimize()
{
    auto&& __result = window_ext_minimize();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_maximize()
{
    auto&& __result = window_ext_maximize();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_restore()
{
    auto&& __result = window_ext_restore();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_get_state()
{
    auto&& __result = window_ext_get_state();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_set_visible(double visible)
{
    auto&& __result = window_ext_set_visible(static_cast<bool>(visible));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_focus()
{
    auto&& __result = window_ext_focus();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_has_focus()
{
    auto&& __result = window_ext_has_focus();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_set_on_state(char* __arg_buffer, double __arg_buffer_length)
{
    gm::byteio::BufferReader __br{__arg_buffer, static_cast<size_t>(__arg_buffer_length)};

    // field: callback, type: Function
    gm::wire::GMFunction callback = gm::wire::codec::readFunction(__br, &__dispatch_queue);

    auto&& __result = window_ext_set_on_state(callback);
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_clear_on_state()
{
    auto&& __result = window_ext_clear_on_state();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_get_monitors(char* __ret_buffer, double __ret_buffer_length)
{
    auto&& __result = window_ext_get_monitors();
    gm::byteio::BufferWriter __bw{__ret_buffer, static_cast<size_t>(__ret_buffer_length)};

    // return: __result, type: struct WindowExtMonitorList
    gm::wire::codec::writeValue(__bw, __result);
    return 0;
}

GMEXPORT double __EXT_NATIVE__window_ext_get_monitor_count()
{
    auto&& __result = window_ext_get_monitor_count();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_get_window_monitor()
{
    auto&& __result = window_ext_get_window_monitor();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_move_to_monitor(double index)
{
    auto&& __result = window_ext_move_to_monitor(static_cast<std::int32_t>(index));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_set_progress(double state, double value)
{
    auto&& __result = window_ext_set_progress(static_cast<std::int32_t>(state), static_cast<double>(value));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_request_attention(double kind)
{
    auto&& __result = window_ext_request_attention(static_cast<std::int32_t>(kind));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_tray_create(char* __arg_buffer, double __arg_buffer_length)
{
    gm::byteio::BufferReader __br{__arg_buffer, static_cast<size_t>(__arg_buffer_length)};

    // field: tooltip, type: String
    std::string_view tooltip = gm::wire::codec::readValue<std::string_view>(__br);

    // field: callback, type: Function
    gm::wire::GMFunction callback = gm::wire::codec::readFunction(__br, &__dispatch_queue);

    auto&& __result = window_ext_tray_create(tooltip, callback);
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_tray_destroy()
{
    auto&& __result = window_ext_tray_destroy();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_tray_exists()
{
    auto&& __result = window_ext_tray_exists();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_tray_set_tooltip(char* tooltip)
{
    auto&& __result = window_ext_tray_set_tooltip(tooltip);
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_tray_set_icon(char* __arg_buffer, double __arg_buffer_length)
{
    gm::byteio::BufferReader __br{__arg_buffer, static_cast<size_t>(__arg_buffer_length)};

    // field: buffer, type: Buffer
    gm::wire::GMBuffer buffer = __buffer_queue.front();
    __buffer_queue.pop();

    // field: width, type: Int32
    std::int32_t width = gm::wire::codec::readValue<std::int32_t>(__br);

    // field: height, type: Int32
    std::int32_t height = gm::wire::codec::readValue<std::int32_t>(__br);

    // field: bgra, type: Bool
    bool bgra = gm::wire::codec::readValue<bool>(__br);

    // field: as_template, type: Bool
    bool as_template = gm::wire::codec::readValue<bool>(__br);

    auto&& __result = window_ext_tray_set_icon(buffer, width, height, bgra, as_template);
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_tray_menu_add(double id, char* text, double flags)
{
    auto&& __result = window_ext_tray_menu_add(static_cast<std::int32_t>(id), text, static_cast<std::int32_t>(flags));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_tray_menu_set(double id, char* text, double flags)
{
    auto&& __result = window_ext_tray_menu_set(static_cast<std::int32_t>(id), text, static_cast<std::int32_t>(flags));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_tray_menu_clear()
{
    auto&& __result = window_ext_tray_menu_clear();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_hotkey_register(char* __arg_buffer, double __arg_buffer_length)
{
    gm::byteio::BufferReader __br{__arg_buffer, static_cast<size_t>(__arg_buffer_length)};

    // field: key, type: Int32
    std::int32_t key = gm::wire::codec::readValue<std::int32_t>(__br);

    // field: modifiers, type: Int32
    std::int32_t modifiers = gm::wire::codec::readValue<std::int32_t>(__br);

    // field: callback, type: Function
    gm::wire::GMFunction callback = gm::wire::codec::readFunction(__br, &__dispatch_queue);

    auto&& __result = window_ext_hotkey_register(key, modifiers, callback);
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_hotkey_unregister(double id)
{
    auto&& __result = window_ext_hotkey_unregister(static_cast<std::int32_t>(id));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_hotkey_unregister_all()
{
    auto&& __result = window_ext_hotkey_unregister_all();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_drop_enable(char* __arg_buffer, double __arg_buffer_length)
{
    gm::byteio::BufferReader __br{__arg_buffer, static_cast<size_t>(__arg_buffer_length)};

    // field: callback, type: Function
    gm::wire::GMFunction callback = gm::wire::codec::readFunction(__br, &__dispatch_queue);

    auto&& __result = window_ext_drop_enable(callback);
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_drop_disable()
{
    auto&& __result = window_ext_drop_disable();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_prevent_sleep(double mode)
{
    auto&& __result = window_ext_prevent_sleep(static_cast<std::int32_t>(mode));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_cursor_confine(double x, double y, double width, double height)
{
    auto&& __result = window_ext_cursor_confine(static_cast<double>(x), static_cast<double>(y), static_cast<double>(width), static_cast<double>(height));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_cursor_release()
{
    auto&& __result = window_ext_cursor_release();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__window_ext_cursor_is_confined()
{
    auto&& __result = window_ext_cursor_is_confined();
    return static_cast<double>(__result);
}

