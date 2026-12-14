refresh++;
if (refresh mod 120 == 0) monitors = window_ext_get_monitors();
if (keyboard_check_pressed(vk_escape) && window_ext_cursor_is_confined()) say("cursor_release (Esc)", window_ext_cursor_release());
// keep the drag rect as wide as the window after a resize
if (custom_bar && refresh mod 15 == 0)
{
    window_ext_drag_rect_clear();
    var _ww = window_get_width();
    window_ext_drag_rect_add(0, 0, _ww, bar_h);
    window_ext_drag_exclude_add(_ww - 3 * 46, 0, 3 * 46, bar_h);
}
