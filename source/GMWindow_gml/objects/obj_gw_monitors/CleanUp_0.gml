window_ext_clear_on_state();
window_ext_cursor_release();
window_ext_drag_rect_clear();
window_ext_set_resize_border(0);
if (custom_bar) window_ext_set_borderless(false);
if (topmost) window_ext_set_topmost(false);
if (opacity < 1) window_ext_set_opacity(1);
