/// GMWindow demo: a desktop pet. The window becomes a borderless, transparent, always-on-top square in the corner of
/// the work area; only the pet takes clicks (click-through outside it). Drag it with the left button; it walks along
/// the bottom of the screen by itself. Right-click it (or Esc) to go back.
saved = { x: window_get_x(), y: window_get_y(), w: window_get_width(), h: window_get_height() };
win_w = 360;
win_h = 300;
t = 0;
colour = make_colour_rgb(110, 200, 255);
walk = true;
walk_target = -1;
walk_wait = 120;
status = "";

// Per-pixel transparency where the platform has it; else a colour key (Windows); else just borderless
mode = WindowExtTransparency.None;
var _r = window_ext_set_transparent(WindowExtTransparency.PerPixel, 0);
if (_r == WindowExtError.Ok) mode = WindowExtTransparency.PerPixel;
else
{
    status = "PerPixel: " + gw_result(_r);
    _r = window_ext_set_transparent(WindowExtTransparency.ColorKey, c_fuchsia);
    if (_r == WindowExtError.Ok) mode = WindowExtTransparency.ColorKey;
    else window_ext_set_borderless(true);
}
window_ext_set_topmost(true);
window_ext_set_click_through(WindowExtClickThrough.OutsideRects);

// bottom-right of the work area of the monitor the game is on
var _list = window_ext_get_monitors();
var _mi = max(0, window_ext_get_window_monitor() ?? 0);
work = { x: 0, y: 0, w: display_get_width(), h: display_get_height() };
if (is_struct(_list) && _list.count > 0)
{
    var _m = _list.monitors[min(_mi, _list.count - 1)];
    work = { x: _m.work_x, y: _m.work_y, w: _m.work_width, h: _m.work_height };
}
window_set_size(win_w, win_h);
win_x = work.x + work.w - win_w - 40;
win_y = work.y + work.h - win_h;
window_set_position(win_x, win_y);
settle = 0.6;   // GameMaker's Linux runner centres the window some frames after window_set_size: place it again (Step)
display_set_gui_size(win_w, win_h);
if (surface_exists(application_surface)) surface_resize(application_surface, win_w, win_h);   // same shape as the window: no bars, no squashing
pet = { x: win_w / 2, y: win_h - 90, r: 62 };
