// GMWindow demo: a tiny immediate-mode UI (buttons, panels, text) shared by every page, and names for the enums.

#macro GW_UI_BG        make_colour_rgb(24, 27, 33)
#macro GW_UI_PANEL     make_colour_rgb(36, 40, 49)
#macro GW_UI_BUTTON    make_colour_rgb(52, 58, 72)
#macro GW_UI_HOVER     make_colour_rgb(72, 96, 140)
#macro GW_UI_ON        make_colour_rgb(60, 120, 90)
#macro GW_UI_DISABLED  make_colour_rgb(44, 46, 52)
#macro GW_UI_TEXT      make_colour_rgb(226, 230, 238)
#macro GW_UI_DIM       make_colour_rgb(140, 148, 162)
#macro GW_UI_OK        make_colour_rgb(110, 210, 140)
#macro GW_UI_BAD       make_colour_rgb(240, 110, 100)
#macro GW_UI_ACCENT    make_colour_rgb(250, 200, 90)

/// @desc The mouse position in GUI space
function gw_ui_mx() { return device_mouse_x_to_gui(0); }
function gw_ui_my() { return device_mouse_y_to_gui(0); }

/// @desc Draws a button and returns true on the frame it is clicked (call from Draw GUI). _on draws it highlighted.
function gw_ui_button(_x, _y, _w, _h, _label, _enabled = true, _on = false)
{
    var _mx = gw_ui_mx(), _my = gw_ui_my();
    var _hover = _enabled && point_in_rectangle(_mx, _my, _x, _y, _x + _w, _y + _h);
    draw_set_colour(_enabled ? (_hover ? GW_UI_HOVER : (_on ? GW_UI_ON : GW_UI_BUTTON)) : GW_UI_DISABLED);
    draw_roundrect_ext(_x, _y, _x + _w, _y + _h, 8, 8, false);
    draw_set_colour(_enabled ? GW_UI_TEXT : GW_UI_DIM);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    draw_text(_x + _w / 2, _y + _h / 2, _label);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    return _hover && mouse_check_button_pressed(mb_left);
}

/// @desc A filled panel
function gw_ui_panel(_x, _y, _w, _h)
{
    draw_set_colour(GW_UI_PANEL);
    draw_roundrect_ext(_x, _y, _x + _w, _y + _h, 10, 10, false);
}

/// @desc Text in a colour (top-left aligned)
function gw_ui_text(_x, _y, _text, _colour = GW_UI_TEXT)
{
    draw_set_colour(_colour);
    draw_text(_x, _y, _text);
}

/// @desc Clears the screen and draws a page header with a Back button; returns true when Back is clicked
function gw_ui_header(_title, _subtitle = "")
{
    draw_set_colour(GW_UI_BG);
    draw_rectangle(0, 0, display_get_gui_width(), display_get_gui_height(), false);
    gw_ui_text(24, 16, _title, GW_UI_ACCENT);
    if (_subtitle != "") gw_ui_text(24, 38, _subtitle, GW_UI_DIM);
    return gw_ui_button(display_get_gui_width() - 124, 14, 100, 36, "Back");
}

/// @desc A log panel: the last lines of an array
function gw_ui_log(_x, _y, _w, _h, _lines)
{
    gw_ui_panel(_x, _y, _w, _h);
    var _n = array_length(_lines);
    var _rows = floor((_h - 16) / 20);
    var _first = max(0, _n - _rows);
    for (var _i = _first; _i < _n; _i++) gw_ui_text(_x + 10, _y + 8 + (_i - _first) * 20, _lines[_i], GW_UI_DIM);
}

/// @desc Appends to a log array, keeping the last 200 lines
function gw_log_push(_lines, _text)
{
    array_push(_lines, _text);
    if (array_length(_lines) > 200) array_delete(_lines, 0, 1);
    show_debug_message("GMWindow demo: " + _text);
}

/// @desc The name of a WindowExtError value
function gw_error_name(_e)
{
    if (is_undefined(_e)) return "undefined";
    if (_e >= 0) return "Ok(" + string(_e) + ")";
    switch (_e)
    {
        case WindowExtError.NoWindow: return "NoWindow";
        case WindowExtError.InvalidArgument: return "InvalidArgument";
        case WindowExtError.Unsupported: return "Unsupported";
        case WindowExtError.InvalidId: return "InvalidId";
        case WindowExtError.AlreadyRegistered: return "AlreadyRegistered";
        case WindowExtError.Failed: return "Failed";
        case WindowExtError.NotCreated: return "NotCreated";
    }
    return "Error " + string(_e);
}

/// @desc "Ok" or the error name with the message, for a result code
function gw_result(_r)
{
    if (is_undefined(_r)) return "undefined (not on this platform)";
    if (_r >= 0) return "Ok";
    return gw_error_name(_r) + ": " + window_ext_last_error();
}

function gw_state_name(_s)
{
    switch (_s)
    {
        case WindowExtState.Normal: return "Normal";
        case WindowExtState.Minimized: return "Minimized";
        case WindowExtState.Maximized: return "Maximized";
        case WindowExtState.Fullscreen: return "Fullscreen";
        case WindowExtState.Hidden: return "Hidden";
    }
    return string(_s);
}

function gw_state_kind_name(_k)
{
    switch (_k)
    {
        case WindowExtStateKind.StateChanged: return "StateChanged";
        case WindowExtStateKind.FocusGained: return "FocusGained";
        case WindowExtStateKind.FocusLost: return "FocusLost";
        case WindowExtStateKind.Moved: return "Moved";
        case WindowExtStateKind.Resized: return "Resized";
        case WindowExtStateKind.MonitorChanged: return "MonitorChanged";
    }
    return string(_k);
}

function gw_feature_name(_f)
{
    static _names = ["Borderless", "TransparentPerPixel", "TransparentColorKey", "ClickThrough", "Topmost", "Opacity",
                     "DragRegions", "BeginDrag", "StateEvents", "Monitors", "Progress", "Attention", "Tray", "Hotkeys",
                     "FileDrop", "PreventSleep", "DarkMode", "TitleBarColor", "CursorConfine", "TaskbarVisibility", "CornerStyle"];
    return (_f >= 0 && _f < array_length(_names)) ? _names[_f] : string(_f);
}

/// @desc One line for a WindowExtStateEvent
function gw_state_event_text(_e)
{
    return gw_state_kind_name(_e.kind) + "  state " + gw_state_name(_e.state) + " (was " + gw_state_name(_e.previous) + ")  focus " +
           string(_e.focused) + "  " + string(_e.x) + "," + string(_e.y) + "  " + string(_e.width) + "x" + string(_e.height) +
           "  monitor " + string(_e.monitor);
}

/// @desc Draws the demo's procedural pet (a blob with eyes that follow the mouse) centred at _x, _y.
/// Call it between gw_alpha_blend_begin / end on a transparent window so its edges keep their alpha.
function gw_draw_pet(_x, _y, _r, _t, _colour)
{
    var _squash = 1 + 0.06 * sin(_t * 4);
    var _rx = _r * _squash, _ry = _r / _squash;
    // soft shadow
    draw_set_alpha(0.35);
    draw_set_colour(c_black);
    draw_ellipse(_x - _rx * 0.8, _y + _ry * 0.85, _x + _rx * 0.8, _y + _ry * 1.05, false);
    // body
    draw_set_alpha(1);
    draw_set_colour(merge_colour(_colour, c_black, 0.35));
    draw_ellipse(_x - _rx - 3, _y - _ry - 3, _x + _rx + 3, _y + _ry + 3, false);
    draw_set_colour(_colour);
    draw_ellipse(_x - _rx, _y - _ry, _x + _rx, _y + _ry, false);
    draw_set_colour(merge_colour(_colour, c_white, 0.45));
    draw_ellipse(_x - _rx * 0.55, _y - _ry * 0.75, _x - _rx * 0.05, _y - _ry * 0.35, false);
    // eyes look at the mouse (desktop position, so they follow it outside the window too)
    var _mx = display_mouse_get_x() - window_get_x(), _my = display_mouse_get_y() - window_get_y();
    var _blink = (frac(_t * 0.31) > 0.97);
    for (var _s = -1; _s <= 1; _s += 2)
    {
        var _ex = _x + _s * _rx * 0.35, _ey = _y - _ry * 0.1;
        draw_set_colour(c_white);
        if (_blink) draw_rectangle(_ex - _r * 0.16, _ey - 2, _ex + _r * 0.16, _ey + 2, false);
        else
        {
            draw_circle(_ex, _ey, _r * 0.17, false);
            var _a = point_direction(_ex, _ey, _mx, _my);
            var _d = min(_r * 0.08, point_distance(_ex, _ey, _mx, _my) * 0.05);
            draw_set_colour(make_colour_rgb(30, 30, 40));
            draw_circle(_ex + lengthdir_x(_d, _a), _ey + lengthdir_y(_d, _a), _r * 0.08, false);
        }
    }
    // mouth
    draw_set_colour(make_colour_rgb(60, 30, 40));
    draw_ellipse(_x - _r * 0.12, _y + _ry * 0.25, _x + _r * 0.12, _y + _ry * 0.25 + _r * (0.08 + 0.04 * sin(_t * 3)), false);
    draw_set_alpha(1);
}

/// @desc Blend mode for drawing on a transparent window: colour blends normally, alpha accumulates correctly
/// (plain bm_normal would multiply the alpha of what is drawn by itself).
function gw_alpha_blend_begin() { gpu_set_blendmode_ext_sepalpha(bm_src_alpha, bm_inv_src_alpha, bm_one, bm_inv_src_alpha); }
function gw_alpha_blend_end() { gpu_set_blendmode(bm_normal); }
