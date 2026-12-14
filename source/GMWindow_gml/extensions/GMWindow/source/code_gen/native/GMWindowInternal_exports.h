// ##### extgen :: Auto-generated file do not edit!! #####

#pragma once
#include "core/GMExtUtils.h"

// Internal function used for fetching dispatched function calls to GML
GMEXPORT double __EXT_NATIVE__GMWindow_invocation_handler(char* __ret_buffer, double __ret_buffer_length);

// Internal function used for queueing buffers to native code
GMEXPORT double __EXT_NATIVE__GMWindow_queue_buffer(char* __arg_buffer, double __arg_buffer_length);

GMEXPORT char* __EXT_NATIVE__window_ext_get_version();
GMEXPORT double __EXT_NATIVE__window_ext_last_error_code();
GMEXPORT char* __EXT_NATIVE__window_ext_last_error();
GMEXPORT double __EXT_NATIVE__window_ext_is_supported(double feature);
GMEXPORT double __EXT_NATIVE__window_ext_set_window_handle(double handle);
GMEXPORT double __EXT_NATIVE__window_ext_get_window_handle();
GMEXPORT double __EXT_NATIVE__window_ext_shutdown();
GMEXPORT double __EXT_NATIVE__window_ext_set_borderless(double enable);
GMEXPORT double __EXT_NATIVE__window_ext_get_borderless();
GMEXPORT double __EXT_NATIVE__window_ext_set_topmost(double enable);
GMEXPORT double __EXT_NATIVE__window_ext_get_topmost();
GMEXPORT double __EXT_NATIVE__window_ext_set_opacity(double alpha);
GMEXPORT double __EXT_NATIVE__window_ext_get_opacity();
GMEXPORT double __EXT_NATIVE__window_ext_set_transparent(double mode, double colour);
GMEXPORT double __EXT_NATIVE__window_ext_get_transparent();
GMEXPORT double __EXT_NATIVE__window_ext_set_click_through(double mode);
GMEXPORT double __EXT_NATIVE__window_ext_get_click_through();
GMEXPORT double __EXT_NATIVE__window_ext_hit_rect_add(double x, double y, double width, double height);
GMEXPORT double __EXT_NATIVE__window_ext_hit_rect_clear();
GMEXPORT double __EXT_NATIVE__window_ext_set_taskbar_visible(double visible);
GMEXPORT double __EXT_NATIVE__window_ext_set_dark_mode(double enable);
GMEXPORT double __EXT_NATIVE__window_ext_set_title_bar_color(double colour, double text_colour);
GMEXPORT double __EXT_NATIVE__window_ext_set_corner_style(double style);
GMEXPORT double __EXT_NATIVE__window_ext_drag_rect_add(double x, double y, double width, double height);
GMEXPORT double __EXT_NATIVE__window_ext_drag_exclude_add(double x, double y, double width, double height);
GMEXPORT double __EXT_NATIVE__window_ext_drag_rect_clear();
GMEXPORT double __EXT_NATIVE__window_ext_set_resize_border(double pixels);
GMEXPORT double __EXT_NATIVE__window_ext_begin_drag();
GMEXPORT double __EXT_NATIVE__window_ext_begin_resize(double edge);
GMEXPORT double __EXT_NATIVE__window_ext_minimize();
GMEXPORT double __EXT_NATIVE__window_ext_maximize();
GMEXPORT double __EXT_NATIVE__window_ext_restore();
GMEXPORT double __EXT_NATIVE__window_ext_get_state();
GMEXPORT double __EXT_NATIVE__window_ext_set_visible(double visible);
GMEXPORT double __EXT_NATIVE__window_ext_focus();
GMEXPORT double __EXT_NATIVE__window_ext_has_focus();
GMEXPORT double __EXT_NATIVE__window_ext_set_on_state(char* __arg_buffer, double __arg_buffer_length);
GMEXPORT double __EXT_NATIVE__window_ext_clear_on_state();
GMEXPORT double __EXT_NATIVE__window_ext_get_monitors(char* __ret_buffer, double __ret_buffer_length);
GMEXPORT double __EXT_NATIVE__window_ext_get_monitor_count();
GMEXPORT double __EXT_NATIVE__window_ext_get_window_monitor();
GMEXPORT double __EXT_NATIVE__window_ext_move_to_monitor(double index);
GMEXPORT double __EXT_NATIVE__window_ext_set_progress(double state, double value);
GMEXPORT double __EXT_NATIVE__window_ext_request_attention(double kind);
GMEXPORT double __EXT_NATIVE__window_ext_tray_create(char* __arg_buffer, double __arg_buffer_length);
GMEXPORT double __EXT_NATIVE__window_ext_tray_destroy();
GMEXPORT double __EXT_NATIVE__window_ext_tray_exists();
GMEXPORT double __EXT_NATIVE__window_ext_tray_set_tooltip(char* tooltip);
GMEXPORT double __EXT_NATIVE__window_ext_tray_set_icon(char* __arg_buffer, double __arg_buffer_length);
GMEXPORT double __EXT_NATIVE__window_ext_tray_menu_add(double id, char* text, double flags);
GMEXPORT double __EXT_NATIVE__window_ext_tray_menu_set(double id, char* text, double flags);
GMEXPORT double __EXT_NATIVE__window_ext_tray_menu_clear();
GMEXPORT double __EXT_NATIVE__window_ext_hotkey_register(char* __arg_buffer, double __arg_buffer_length);
GMEXPORT double __EXT_NATIVE__window_ext_hotkey_unregister(double id);
GMEXPORT double __EXT_NATIVE__window_ext_hotkey_unregister_all();
GMEXPORT double __EXT_NATIVE__window_ext_drop_enable(char* __arg_buffer, double __arg_buffer_length);
GMEXPORT double __EXT_NATIVE__window_ext_drop_disable();
GMEXPORT double __EXT_NATIVE__window_ext_prevent_sleep(double mode);
GMEXPORT double __EXT_NATIVE__window_ext_cursor_confine(double x, double y, double width, double height);
GMEXPORT double __EXT_NATIVE__window_ext_cursor_release();
GMEXPORT double __EXT_NATIVE__window_ext_cursor_is_confined();

