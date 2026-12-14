/// GMWindow demo: monitors, moving between them, window state and its events, a custom title bar on a borderless
/// window (drag region + resize border), dark mode / title colour / corners, opacity, topmost, cursor confinement.
/// The state callback writes to global.gw_mon_page (see obj_gw_tray for why not to this instance).
global.gw_mon_page = { log: [] };
monitors = window_ext_get_monitors();
refresh = 0;
topmost = false;
opacity = 1;
dark = false;
title_i = 0;
corner_i = 0;
custom_bar = false;
bar_h = 40;

var _r = window_ext_set_on_state(function(_e) { gw_log_push(global.gw_mon_page.log, gw_state_event_text(_e)); });
gw_log_push(global.gw_mon_page.log, "set_on_state: " + gw_result(_r));

say = function(_what, _r) { gw_log_push(global.gw_mon_page.log, _what + ": " + gw_result(_r)); };

/// Custom title bar: the window has no frame; the bar drags it (double-click maximises), its buttons stay clickable,
/// and the edges resize it
set_custom_bar = function(_on)
{
    custom_bar = _on;
    say("set_borderless " + string(_on), window_ext_set_borderless(_on));
    window_ext_drag_rect_clear();
    if (_on)
    {
        var _ww = window_get_width();
        say("drag_rect_add", window_ext_drag_rect_add(0, 0, _ww, bar_h));
        window_ext_drag_exclude_add(_ww - 3 * 46, 0, 3 * 46, bar_h);   // the three buttons
        say("set_resize_border 6", window_ext_set_resize_border(6));
    }
    else window_ext_set_resize_border(0);
};
