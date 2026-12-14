/// Window and monitors page
var _top = custom_bar ? bar_h : 0;
if (gw_ui_header("Window and monitors", "Monitor bounds are desktop coordinates (primary top-left = 0,0). Esc releases the cursor."))
{
    room_goto(rm_gw_menu);
    exit;
}
// the custom title bar (GUI = window pixels here: the demo keeps the GUI at 1366x768)
if (custom_bar)
{
    var _gw = display_get_gui_width();
    var _sx = _gw / max(1, window_get_width());
    draw_set_colour(make_colour_rgb(30, 60, 110));
    draw_rectangle(0, 0, _gw, bar_h * _sx, false);
    gw_ui_text(14, 10, "GMWindow - custom title bar (drag me, double-click to maximise, drag the edges to resize)", c_white);
    var _bx = _gw - 3 * 46 * _sx;
    if (gw_ui_button(_bx, 4, 42 * _sx, 32, "_")) say("minimize", window_ext_minimize());
    if (gw_ui_button(_bx + 46 * _sx, 4, 42 * _sx, 32, window_ext_get_state() == WindowExtState.Maximized ? "o" : "[]"))
        say("maximize/restore", window_ext_get_state() == WindowExtState.Maximized ? window_ext_restore() : window_ext_maximize());
    if (gw_ui_button(_bx + 92 * _sx, 4, 42 * _sx, 32, "x")) set_custom_bar(false);
}

// monitors map
var _mx = 24, _my = 70 + _top, _mw = 620, _mh = 230;
gw_ui_panel(_mx, _my, _mw, _mh);
if (is_struct(monitors) && monitors.count > 0)
{
    var _x0 = infinity, _y0 = infinity, _x1 = -infinity, _y1 = -infinity;
    for (var _i = 0; _i < monitors.count; _i++)
    {
        var _m = monitors.monitors[_i];
        _x0 = min(_x0, _m.x); _y0 = min(_y0, _m.y); _x1 = max(_x1, _m.x + _m.width); _y1 = max(_y1, _m.y + _m.height);
    }
    var _s = min((_mw - 20) / (_x1 - _x0), (_mh - 20) / (_y1 - _y0));
    var _cur = window_ext_get_window_monitor();
    for (var _i = 0; _i < monitors.count; _i++)
    {
        var _m = monitors.monitors[_i];
        var _rx = _mx + 10 + (_m.x - _x0) * _s, _ry = _my + 10 + (_m.y - _y0) * _s;
        draw_set_colour(_i == _cur ? GW_UI_HOVER : GW_UI_BUTTON);
        draw_rectangle(_rx, _ry, _rx + _m.width * _s - 2, _ry + _m.height * _s - 2, false);
        draw_set_colour(GW_UI_DIM);
        draw_rectangle(_rx + (_m.work_x - _m.x) * _s, _ry + (_m.work_y - _m.y) * _s, _rx + (_m.work_x - _m.x + _m.work_width) * _s - 2, _ry + (_m.work_y - _m.y + _m.work_height) * _s - 2, true);
        gw_ui_text(_rx + 6, _ry + 4, string(_i) + (_m.is_primary ? " (primary)" : ""), GW_UI_TEXT);
    }
    // the window
    draw_set_colour(GW_UI_ACCENT);
    var _wx = _mx + 10 + (window_get_x() - _x0) * _s, _wy = _my + 10 + (window_get_y() - _y0) * _s;
    draw_rectangle(_wx, _wy, _wx + window_get_width() * _s, _wy + window_get_height() * _s, true);
    var _ty = _my + _mh + 8;
    for (var _i = 0; _i < monitors.count; _i++)
    {
        var _m = monitors.monitors[_i];
        gw_ui_text(_mx, _ty, string(_i) + ": " + _m.name + "  " + string(_m.width) + "x" + string(_m.height) + " at " + string(_m.x) + "," + string(_m.y) +
            "  work " + string(_m.work_width) + "x" + string(_m.work_height) + "  scale " + string(_m.scale) + "  " + string(_m.refresh_rate) + " Hz", GW_UI_DIM);
        if (gw_ui_button(_mx + 560, _ty - 4, 60, 24, "Move")) say("move_to_monitor " + string(_i), window_ext_move_to_monitor(_i));
        _ty += 26;
    }
}
else gw_ui_text(_mx + 10, _my + 10, "window_ext_get_monitors: " + gw_result(is_struct(monitors) ? monitors.error : undefined), GW_UI_BAD);

// buttons
var _x = 24, _y = 400 + _top, _w = 150, _h = 32, _g = 6;
gw_ui_text(_x, _y - 24, "State: " + gw_state_name(window_ext_get_state()) + "   focus: " + string(window_ext_has_focus()) + "   monitor: " + string(window_ext_get_window_monitor()), GW_UI_TEXT);
if (gw_ui_button(_x, _y, _w, _h, "Minimize 2 s"))
{
    say("minimize", window_ext_minimize());
    call_later(2, time_source_units_seconds, function() { gw_log_push(global.gw_mon_page.log, "restore: " + gw_result(window_ext_restore())); });
}
if (gw_ui_button(_x + (_w + _g), _y, _w, _h, "Maximize")) say("maximize", window_ext_maximize());
if (gw_ui_button(_x + 2 * (_w + _g), _y, _w, _h, "Restore")) say("restore", window_ext_restore());
if (gw_ui_button(_x + 3 * (_w + _g), _y, _w, _h, "Hide 2 s"))
{
    say("set_visible false", window_ext_set_visible(false));
    call_later(2, time_source_units_seconds, function() { gw_log_push(global.gw_mon_page.log, "set_visible true: " + gw_result(window_ext_set_visible(true))); window_ext_focus(); });
}
_y += _h + _g;
if (gw_ui_button(_x, _y, _w, _h, "Focus in 3 s"))
    call_later(3, time_source_units_seconds, function() { gw_log_push(global.gw_mon_page.log, "focus: " + gw_result(window_ext_focus())); });
if (gw_ui_button(_x + (_w + _g), _y, _w, _h, "Always on top", true, topmost)) { topmost = !topmost; say("set_topmost " + string(topmost), window_ext_set_topmost(topmost)); }
if (gw_ui_button(_x + 2 * (_w + _g), _y, _w, _h, "Opacity " + string(round(opacity * 100)) + "%"))
{
    opacity = opacity > 0.6 ? opacity - 0.25 : 1;
    say("set_opacity " + string(opacity), window_ext_set_opacity(opacity));
}
if (gw_ui_button(_x + 3 * (_w + _g), _y, _w, _h, "Custom title bar", true, custom_bar)) set_custom_bar(!custom_bar);
_y += _h + _g;
if (gw_ui_button(_x, _y, _w, _h, "Dark title bar", true, dark)) { dark = !dark; say("set_dark_mode " + string(dark), window_ext_set_dark_mode(dark)); }
var _cols = [-1, make_colour_rgb(40, 90, 160), make_colour_rgb(160, 50, 60), make_colour_rgb(30, 120, 70)];
if (gw_ui_button(_x + (_w + _g), _y, _w, _h, "Title colour"))
{
    title_i = (title_i + 1) mod array_length(_cols);
    say("set_title_bar_color " + string(_cols[title_i]), window_ext_set_title_bar_color(_cols[title_i], _cols[title_i] < 0 ? -1 : c_white));
}
var _cn = ["Default", "Square", "Round", "RoundSmall"];
if (gw_ui_button(_x + 2 * (_w + _g), _y, _w, _h, "Corners: " + _cn[corner_i]))
{
    corner_i = (corner_i + 1) mod 4;
    say("set_corner_style " + _cn[corner_i], window_ext_set_corner_style(corner_i));
}
_y += _h + _g;
if (gw_ui_button(_x, _y, _w, _h, "Confine cursor")) say("cursor_confine (whole window)", window_ext_cursor_confine(0, 0, 0, 0));
if (gw_ui_button(_x + (_w + _g), _y, _w, _h, "Confine to box")) say("cursor_confine (box)", window_ext_cursor_confine(200, 200, 400, 300));
if (gw_ui_button(_x + 2 * (_w + _g), _y, _w, _h, "Release cursor")) say("cursor_release", window_ext_cursor_release());
if (window_ext_cursor_is_confined())
{
    draw_set_colour(GW_UI_ACCENT);
    draw_rectangle(200, 200, 600, 500, true);
}

gw_ui_log(660, 70 + _top, 682, 670 - _top, global.gw_mon_page.log);
