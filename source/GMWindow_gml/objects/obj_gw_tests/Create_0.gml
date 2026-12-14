/// GMWindow autotest: every function, run step by step (steps that need the OS to settle wait a few frames).
/// With the probe helper (tools/windows/gw_probe_helper.ps1, tools/linux/gw_probe_helper.py) it also checks what a person would see and do:
/// screen pixels through a transparent window, clicks through it, a global hotkey press, tray clicks and its menu,
/// and dragging with window_ext_begin_drag. Without the helper those checks are SKIP.
/// Writes gmwindow_autotest_log.txt in the save area; in autotest mode it then tours the pages and quits.

lines = [];
passes = 0;
fails = 0;
skips = 0;
step_i = 0;
delay = 0;
finished = false;
started = false;
platform = string(os_type) + (os_type == os_windows ? " (windows)" : (os_type == os_macosx ? " (macos)" : (os_type == os_linux ? " (linux)" : "")));
events = [];
hotkey_hits = [];
tray_events = [];
probe_seq = -1;
probe_until = 0;
probe_then = undefined;
helper = false;
pattern = 0;          // 0 the log, 1 transparent + a red square, 2 colour key (fuchsia) + a red square
game_clicks = 0;
drag_armed = false;
resize_armed = false;
drop_ev = undefined;
drop_ans = undefined;
sq = { x: 200, y: 200, w: 240, h: 200 };   // the red square, application-surface pixels
hk_id = -1;
saved_w = window_get_width();
saved_h = window_get_height();
saved_x = 0;
saved_y = 0;
probe_x0 = 0;
minimized_skipped = false;
tray_hidden = false;

log = function(_line)
{
    array_push(lines, _line);
    show_debug_message("GMWINDOW " + _line);
};

check = function(_name, _cond, _detail = "")
{
    if (_cond) { passes++; log("PASS " + _name); }
    else { fails++; log("FAIL " + _name + "  [" + string(_detail) + "] last error: " + window_ext_last_error()); }
};

skip = function(_name, _why) { skips++; log("SKIP " + _name + " (" + _why + ")"); };

/// A call that must return Ok, or Unsupported exactly when is_supported(feature) is false
check_feature = function(_name, _r, _feature)
{
    var _sup = window_ext_is_supported(_feature);
    if (_sup) check(_name, _r == WindowExtError.Ok, gw_error_name(_r));
    else check(_name + " (unsupported here)", _r == WindowExtError.Unsupported, gw_error_name(_r));
};

/// Sends probe commands; _then(lines or undefined) runs when the helper answers or after _ms
probe = function(_commands, _then, _ms = (os_type == os_linux ? 30000 : 8000))
{
    probe_seq = gw_probe_send(_commands);
    probe_until = current_time + _ms;
    probe_then = _then;
};

/// The next step waits until _cond() holds, at most _ms: a busy machine takes its time
wait_for = function(_cond, _ms = 8000) { wait_cond = _cond; wait_until = current_time + _ms; };

centre_x = function() { return gw_probe_x(sq.x + sq.w / 2); };
centre_y = function() { return gw_probe_y(sq.y + sq.h / 2); };
outside_x = function() { return gw_probe_x(sq.x + sq.w + 300); };
outside_y = function() { return gw_probe_y(sq.y + sq.h + 150); };
/// the square in window units (hit rects are window-relative)
sq_win = function()
{
    var _sx = window_get_width() / max(1, surface_get_width(application_surface));
    var _sy = window_get_height() / max(1, surface_get_height(application_surface));
    return { x: sq.x * _sx, y: sq.y * _sy, w: sq.w * _sx, h: sq.h * _sy };
};
is_red = function(_c) { return is_array(_c) && _c[0] > 180 && _c[1] < 90 && _c[2] < 90; };
/// helper command: a screenshot of the window's area as the desktop shows it
shot_cmd = function(_name) { return "shot " + string(window_get_x()) + " " + string(window_get_y()) + " " + string(window_get_width()) + " " + string(window_get_height()) + " " + _name; };
is_green = function(_c) { return is_array(_c) && _c[1] > 180 && _c[0] < 90 && _c[2] < 90; };

wait_cond = undefined;
wait_until = 0;
steps = [];

// ---- library -------------------------------------------------------------------------------------------------------
array_push(steps, function()
{
    var _v = window_ext_get_version();
    check("version", is_string(_v) && string_pos("GMWindow 1.", _v) == 1, _v);
    log("info: " + string(_v) + " on " + platform + ", display " + string(display_get_width()) + "x" + string(display_get_height()) +
        ", window " + string(window_get_width()) + "x" + string(window_get_height()) + " at " + string(window_get_x()) + "," + string(window_get_y()));
    check("last error starts Ok", window_ext_last_error_code() == WindowExtError.Ok, window_ext_last_error_code());
    var _yes = "", _no = "";
    for (var _f = 0; _f <= WindowExtFeature.CornerStyle; _f++)
    {
        if (window_ext_is_supported(_f)) _yes += gw_feature_name(_f) + " "; else _no += gw_feature_name(_f) + " ";
    }
    log("info: supported: " + _yes);
    log("info: not supported: " + _no);
    check("is_supported(99) false", window_ext_is_supported(99) == false);
    check("is_supported(99) InvalidArgument", window_ext_last_error_code() == WindowExtError.InvalidArgument, window_ext_last_error_code());
    check("last error message set", window_ext_last_error() != "");
    window_ext_get_version();
    check("next call resets the error", window_ext_last_error_code() == WindowExtError.Ok && window_ext_last_error() == "");
});

// ---- the window handle -----------------------------------------------------------------------------------------------
array_push(steps, function()
{
    var _h = window_ext_get_window_handle();
    var _gm = int64(window_handle());
    log("info: window_ext_get_window_handle " + string(_h) + ", int64(window_handle()) " + string(_gm));
    check("found the game window", _h != 0, _h);
    check("it is GameMaker's window_handle()", _h == _gm, string(_h) + " vs " + string(_gm));
    check("set_window_handle(12345) NoWindow", window_ext_set_window_handle(12345) == WindowExtError.NoWindow);
    check("set_window_handle(-1) InvalidArgument", window_ext_set_window_handle(-1) == WindowExtError.InvalidArgument);
    check("set_window_handle(window_handle())", window_ext_set_window_handle(_gm) == WindowExtError.Ok, window_ext_last_error());
    check("set_window_handle(0) finds it again", window_ext_set_window_handle(0) == WindowExtError.Ok && window_ext_get_window_handle() == _h);
});

// ---- argument checks -------------------------------------------------------------------------------------------------
array_push(steps, function()
{
    var _IA = WindowExtError.InvalidArgument;
    check("set_opacity(2)", window_ext_set_opacity(2) == _IA);
    check("set_opacity(-0.1)", window_ext_set_opacity(-0.1) == _IA);
    check("set_transparent(9)", window_ext_set_transparent(9, 0) == _IA);
    check("set_transparent(ColorKey, -5)", window_ext_set_transparent(WindowExtTransparency.ColorKey, -5) == _IA);
    check("set_click_through(7)", window_ext_set_click_through(7) == _IA);
    check("hit_rect_add negative size", window_ext_hit_rect_add(0, 0, -1, 5) == _IA);
    check("set_title_bar_color(-2)", window_ext_set_title_bar_color(-2, -1) == _IA);
    check("set_corner_style(9)", window_ext_set_corner_style(9) == _IA);
    check("begin_resize(0)", window_ext_begin_resize(0) == _IA);
    check("begin_resize(9)", window_ext_begin_resize(9) == _IA);
    check("set_progress(9)", window_ext_set_progress(9, 0) == _IA);
    check("request_attention(5)", window_ext_request_attention(5) == _IA);
    check("prevent_sleep(3)", window_ext_prevent_sleep(3) == _IA);
    check("set_resize_border(-1)", window_ext_set_resize_border(-1) == _IA);
    check("move_to_monitor(99) InvalidId", window_ext_move_to_monitor(99) == WindowExtError.InvalidId);
    check("move_to_monitor(-1) InvalidId", window_ext_move_to_monitor(-1) == WindowExtError.InvalidId);
    var _cb = function(_e) {};
    check("hotkey_register key 0", window_ext_hotkey_register(0, 0, _cb) == _IA);
    check("hotkey_register modifiers 99", window_ext_hotkey_register(ord("A"), 99, _cb) == _IA);
    check("hotkey_unregister(999) InvalidId", window_ext_hotkey_unregister(999) == WindowExtError.InvalidId);
    check("tray_destroy before create NotCreated", window_ext_tray_destroy() == WindowExtError.NotCreated);
    check("tray_set_tooltip before create NotCreated", window_ext_tray_set_tooltip("x") == WindowExtError.NotCreated);
    check("tray_menu_set unknown InvalidId", window_ext_tray_menu_set(77, "x", 0) == WindowExtError.InvalidId);
    check("tray_menu_add flags 99", window_ext_tray_menu_add(1, "x", 99) == _IA);
    check("tray_menu_add id -1", window_ext_tray_menu_add(-1, "x", 0) == _IA);
});

// ---- monitors --------------------------------------------------------------------------------------------------------
array_push(steps, function()
{
    var _l = window_ext_get_monitors();
    check("get_monitors struct", is_struct(_l) && _l.error == WindowExtError.Ok, is_struct(_l) ? _l.error : _l);
    if (!is_struct(_l)) return;
    check("at least one monitor", _l.count >= 1 && array_length(_l.monitors) == _l.count, _l.count);
    check("get_monitor_count matches", window_ext_get_monitor_count() == _l.count);
    check("primary first", _l.count > 0 && _l.monitors[0].is_primary);
    var _ok = true, _why = "";
    var _prim = 0;
    for (var _i = 0; _i < _l.count; _i++)
    {
        var _m = _l.monitors[_i];
        log("info: monitor " + string(_i) + " '" + _m.name + "' " + string(_m.width) + "x" + string(_m.height) + " at " + string(_m.x) + "," + string(_m.y) +
            " work " + string(_m.work_width) + "x" + string(_m.work_height) + " at " + string(_m.work_x) + "," + string(_m.work_y) +
            " scale " + string(_m.scale) + " dpi " + string(_m.dpi) + " " + string(_m.refresh_rate) + " Hz" + (_m.is_primary ? " primary" : ""));
        if (_m.index != _i) { _ok = false; _why += "index "; }
        if (_m.width <= 0 || _m.height <= 0) { _ok = false; _why += "size "; }
        if (_m.work_width <= 0 || _m.work_width > _m.width + 0.5 || _m.work_height > _m.height + 0.5) { _ok = false; _why += "work size "; }
        if (_m.work_x < _m.x - 0.5 || _m.work_y < _m.y - 0.5 || _m.work_x + _m.work_width > _m.x + _m.width + 0.5 || _m.work_y + _m.work_height > _m.y + _m.height + 0.5) { _ok = false; _why += "work outside "; }
        if (_m.scale < 0.5 || abs(_m.dpi - 96 * _m.scale) > 0.5) { _ok = false; _why += "scale/dpi "; }
        if (_m.refresh_rate < 0 || _m.refresh_rate > 1000) { _ok = false; _why += "refresh "; }
        if (_m.is_primary) _prim++;
    }
    check("monitor fields sane", _ok, _why);
    check("exactly one primary", _prim == 1, _prim);
    check("primary at 0,0", _l.monitors[0].x == 0 && _l.monitors[0].y == 0, string(_l.monitors[0].x) + "," + string(_l.monitors[0].y));
    var _wm = window_ext_get_window_monitor();
    check("window monitor in range", _wm >= 0 && _wm < _l.count, _wm);
    check("move_to_monitor(0)", window_ext_move_to_monitor(0) == WindowExtError.Ok, window_ext_last_error());
    delay = 20;
});
array_push(steps, function()
{
    check("window now on monitor 0", window_ext_get_window_monitor() == 0, window_ext_get_window_monitor());
});

// ---- state events, opacity, topmost ----------------------------------------------------------------------------------
array_push(steps, function()
{
    var _r = window_ext_set_on_state(function(_e) { array_push(events, _e); log("event: " + gw_state_event_text(_e)); });
    check_feature("set_on_state", _r, WindowExtFeature.StateEvents);
    check("get_state Normal", window_ext_get_state() == WindowExtState.Normal, gw_state_name(window_ext_get_state()));
    check_feature("set_opacity(0.5)", window_ext_set_opacity(0.5), WindowExtFeature.Opacity);
    check("get_opacity 0.5", abs(window_ext_get_opacity() - 0.5) < 0.01, window_ext_get_opacity());
    check("set_opacity(1)", window_ext_set_opacity(1) == WindowExtError.Ok);
    check("get_opacity 1", abs(window_ext_get_opacity() - 1) < 0.01, window_ext_get_opacity());
    check_feature("set_topmost(true)", window_ext_set_topmost(true), WindowExtFeature.Topmost);
    delay = 10;
});
array_push(steps, function()
{
    check("get_topmost true", window_ext_get_topmost() == true);
    check("set_topmost(false)", window_ext_set_topmost(false) == WindowExtError.Ok);
    delay = 10;
});
array_push(steps, function()
{
    check("get_topmost false", window_ext_get_topmost() == false);
    saved_w = window_get_width();
    saved_h = window_get_height();
    saved_x = window_get_x();
    saved_y = window_get_y();
    check_feature("set_borderless(true)", window_ext_set_borderless(true), WindowExtFeature.Borderless);
    delay = 60;
    wait_for(function() { return abs(window_get_width() - saved_w) <= 1 && abs(window_get_height() - saved_h) <= 1; });
});
array_push(steps, function()
{
    check("get_borderless true", window_ext_get_borderless() == true);
    check("borderless keeps the game area size", abs(window_get_width() - saved_w) <= 1 && abs(window_get_height() - saved_h) <= 1,
          string(window_get_width()) + "x" + string(window_get_height()) + " vs " + string(saved_w) + "x" + string(saved_h));
    screen_save("gmwindow_autotest_borderless.png");
    if (os_type == os_linux)
        check("borderless keeps the game area's place", abs(window_get_x() - saved_x) <= 2 && abs(window_get_y() - saved_y) <= 2, string([window_get_x(), window_get_y(), saved_x, saved_y]));
    check("set_borderless(false)", window_ext_set_borderless(false) == WindowExtError.Ok);
    delay = 60;
    wait_for(function() { return abs(window_get_width() - saved_w) <= 1 && abs(window_get_height() - saved_h) <= 1 && window_ext_get_state() == WindowExtState.Normal; });
});
array_push(steps, function()
{
    if (os_type == os_linux)
    {
        var _min = false;
        for (var _i = 0; _i < array_length(events); _i++) if (events[_i].state != WindowExtState.Normal) _min = true;
        check("no false minimised / hidden event while the frame changes", !_min);
    }
    check("get_borderless false", window_ext_get_borderless() == false);
    check("frame back, same game area size", abs(window_get_width() - saved_w) <= 1 && abs(window_get_height() - saved_h) <= 1,
          string(window_get_width()) + "x" + string(window_get_height()));
    events = [];
    check("maximize", window_ext_maximize() == WindowExtError.Ok);
    delay = 60;
    wait_for(function() { return window_ext_get_state() == WindowExtState.Maximized; });
});
array_push(steps, function()
{
    check("get_state Maximized", window_ext_get_state() == WindowExtState.Maximized, gw_state_name(window_ext_get_state()));
    var _seen = false;
    for (var _i = 0; _i < array_length(events); _i++) if (events[_i].kind == WindowExtStateKind.StateChanged && events[_i].state == WindowExtState.Maximized) _seen = true;
    check("StateChanged -> Maximized event", _seen, string(array_length(events)) + " events");
    events = [];
    check("restore", window_ext_restore() == WindowExtError.Ok);
    delay = 60;
    wait_for(function() { return window_ext_get_state() == WindowExtState.Normal; });
});
array_push(steps, function()
{
    check("get_state Normal after restore", window_ext_get_state() == WindowExtState.Normal, gw_state_name(window_ext_get_state()));
    var _seen = false;
    for (var _i = 0; _i < array_length(events); _i++) if (events[_i].kind == WindowExtStateKind.StateChanged && events[_i].state == WindowExtState.Normal && events[_i].previous == WindowExtState.Maximized) _seen = true;
    check("StateChanged Maximized -> Normal event", _seen, string(array_length(events)) + " events");
    events = [];
    if (os_type == os_macosx)
    {
        // GameMaker's Mac runner draws no frames while its window is minimised, so the game could not restore itself
        skip("minimize / restore round trip", "the Mac runner stops while minimised");
        minimized_skipped = true;
        return;
    }
    check("minimize", window_ext_minimize() == WindowExtError.Ok);
    delay = 60;
    wait_for(function() { return window_ext_get_state() == WindowExtState.Minimized; });
});
array_push(steps, function()
{
    if (minimized_skipped) return;
    check("get_state Minimized", window_ext_get_state() == WindowExtState.Minimized, gw_state_name(window_ext_get_state()));
    var _seen = false;
    for (var _i = 0; _i < array_length(events); _i++) if (events[_i].kind == WindowExtStateKind.StateChanged && events[_i].state == WindowExtState.Minimized) _seen = true;
    check("StateChanged -> Minimized event", _seen, string(array_length(events)) + " events");
    check("restore from minimised", window_ext_restore() == WindowExtError.Ok);
    delay = 60;
    wait_for(function() { return window_ext_get_state() == WindowExtState.Normal; });
});
array_push(steps, function()
{
    check("get_state Normal again", window_ext_get_state() == WindowExtState.Normal, gw_state_name(window_ext_get_state()));
    saved_x = window_get_x();
    saved_y = window_get_y();
    check("set_visible(false)", window_ext_set_visible(false) == WindowExtError.Ok);
    delay = 20;
    wait_for(function() { return window_ext_get_state() == WindowExtState.Hidden; });
});
array_push(steps, function()
{
    check("get_state Hidden", window_ext_get_state() == WindowExtState.Hidden, gw_state_name(window_ext_get_state()));
    check("set_visible(true)", window_ext_set_visible(true) == WindowExtError.Ok);
    delay = os_type == os_linux ? 60 : 20;
    wait_for(function() { return window_ext_get_state() == WindowExtState.Normal && (os_type != os_linux || (abs(window_get_x() - saved_x) <= 2 && abs(window_get_y() - saved_y) <= 2)); });
});
array_push(steps, function()
{
    check("visible again", window_ext_get_state() == WindowExtState.Normal, gw_state_name(window_ext_get_state()));
    if (os_type == os_linux)
        check("shown again in the same place", abs(window_get_x() - saved_x) <= 2 && abs(window_get_y() - saved_y) <= 2, string([window_get_x(), window_get_y(), saved_x, saved_y]));
    var _f = window_ext_focus();
    log("info: focus() " + gw_result(_f) + ", has_focus " + string(window_ext_has_focus()));
    check("focus returns Ok or Failed", _f == WindowExtError.Ok || _f == WindowExtError.Failed, gw_error_name(_f));
    events = [];
    window_set_position(window_get_x() + 40, window_get_y() + 20);
    delay = 30;
});
array_push(steps, function()
{
    var _seen = false;
    for (var _i = 0; _i < array_length(events); _i++) if (events[_i].kind == WindowExtStateKind.Moved) _seen = true;
    check("Moved event after window_set_position", _seen, string(array_length(events)) + " events");
    check("clear_on_state", window_ext_clear_on_state() == WindowExtError.Ok);
    window_ext_move_to_monitor(0);
    delay = 20;
});

// ---- rects, click-through, styles ------------------------------------------------------------------------------------
array_push(steps, function()
{
    check("hit_rect_add index 0", window_ext_hit_rect_add(0, 0, 10, 10) == 0);
    check("hit_rect_add index 1", window_ext_hit_rect_add(10, 10, 10, 10) == 1);
    window_ext_hit_rect_clear();
    check("hit_rect_add after clear index 0", window_ext_hit_rect_add(0, 0, 10, 10) == 0);
    window_ext_hit_rect_clear();
    var _d = window_ext_drag_rect_add(0, 0, 100, 30);
    if (window_ext_is_supported(WindowExtFeature.DragRegions))
    {
        check("drag_rect_add index 0", _d == 0, _d);
        check("drag_exclude_add index 0", window_ext_drag_exclude_add(80, 0, 20, 30) == 0);
        check("set_resize_border(6)", window_ext_set_resize_border(6) == WindowExtError.Ok);
        check("set_resize_border(0)", window_ext_set_resize_border(0) == WindowExtError.Ok);
    }
    else check("drag_rect_add Unsupported", _d == WindowExtError.Unsupported, _d);
    window_ext_drag_rect_clear();
    check_feature("set_click_through(Whole)", window_ext_set_click_through(WindowExtClickThrough.Whole), WindowExtFeature.ClickThrough);
    check("get_click_through Whole", window_ext_get_click_through() == WindowExtClickThrough.Whole);
    check("set_click_through(OutsideRects)", window_ext_set_click_through(WindowExtClickThrough.OutsideRects) == WindowExtError.Ok);
    check("set_click_through(Off)", window_ext_set_click_through(WindowExtClickThrough.Off) == WindowExtError.Ok);
    check("get_click_through Off", window_ext_get_click_through() == WindowExtClickThrough.Off);
    check_feature("set_dark_mode(true)", window_ext_set_dark_mode(true), WindowExtFeature.DarkMode);
    check_feature("set_dark_mode(false)", window_ext_set_dark_mode(false), WindowExtFeature.DarkMode);
    check_feature("set_title_bar_color", window_ext_set_title_bar_color(make_colour_rgb(40, 90, 160), c_white), WindowExtFeature.TitleBarColor);
    check_feature("set_title_bar_color(-1)", window_ext_set_title_bar_color(-1, -1), WindowExtFeature.TitleBarColor);
    check_feature("set_corner_style(Round)", window_ext_set_corner_style(WindowExtCorners.Round), WindowExtFeature.CornerStyle);
    check_feature("set_corner_style(Default)", window_ext_set_corner_style(WindowExtCorners.Default), WindowExtFeature.CornerStyle);
    check_feature("set_progress(Normal, 0.5)", window_ext_set_progress(WindowExtProgress.Normal, 0.5), WindowExtFeature.Progress);
    check_feature("set_progress(Paused)", window_ext_set_progress(WindowExtProgress.Paused, 0.7), WindowExtFeature.Progress);
    check_feature("set_progress(Error)", window_ext_set_progress(WindowExtProgress.Error, 0.9), WindowExtFeature.Progress);
    check_feature("set_progress(Indeterminate)", window_ext_set_progress(WindowExtProgress.Indeterminate, 0), WindowExtFeature.Progress);
    check_feature("set_progress(None)", window_ext_set_progress(WindowExtProgress.None, 0), WindowExtFeature.Progress);
    check_feature("request_attention(Informational)", window_ext_request_attention(WindowExtAttention.Informational), WindowExtFeature.Attention);
    check_feature("request_attention(Stop)", window_ext_request_attention(WindowExtAttention.Stop), WindowExtFeature.Attention);
    check_feature("prevent_sleep(Display)", window_ext_prevent_sleep(WindowExtSleep.Display), WindowExtFeature.PreventSleep);
    var _ps = window_ext_prevent_sleep(WindowExtSleep.System);
    if (os_type == os_linux && _ps == WindowExtError.Unsupported && string_pos("no desktop service", window_ext_last_error()) > 0)
        skip("prevent_sleep(System)", "Unsupported: " + window_ext_last_error());
    else check_feature("prevent_sleep(System)", _ps, WindowExtFeature.PreventSleep);
    check_feature("prevent_sleep(Allow)", window_ext_prevent_sleep(WindowExtSleep.Allow), WindowExtFeature.PreventSleep);
    check_feature("cursor_confine", window_ext_cursor_confine(0, 0, 0, 0), WindowExtFeature.CursorConfine);
    check("cursor_is_confined", window_ext_cursor_is_confined() == window_ext_is_supported(WindowExtFeature.CursorConfine));
    check("cursor_release", window_ext_cursor_release() == WindowExtError.Ok);
    check("cursor_is_confined false", window_ext_cursor_is_confined() == false);
    check_feature("set_taskbar_visible(false)", window_ext_set_taskbar_visible(false), WindowExtFeature.TaskbarVisibility);
    delay = 10;
});
array_push(steps, function()
{
    check_feature("set_taskbar_visible(true)", window_ext_set_taskbar_visible(true), WindowExtFeature.TaskbarVisibility);
    var _d = window_ext_drop_enable(function(_e) {});
    check_feature("drop_enable", _d, WindowExtFeature.FileDrop);
    check("drop_disable", window_ext_drop_disable() == WindowExtError.Ok);
    window_ext_focus();
    delay = 20;
});

// ---- the probe helper ------------------------------------------------------------------------------------------------
array_push(steps, function()
{
    probe(["ping"], function(_r)
    {
        helper = is_array(_r) && array_length(_r) > 0 && _r[0] == "ok";
        log("info: probe helper " + (helper ? "answered" : "not running (pixel / click / tray / hotkey checks are skipped)"));
    }, 4000);
});

// ---- hotkeys ---------------------------------------------------------------------------------------------------------
array_push(steps, function()
{
    var _mods = WindowExtMod.Ctrl | WindowExtMod.Alt | WindowExtMod.Shift;
    hk_id = window_ext_hotkey_register(vk_f12, _mods, function(_e) { array_push(hotkey_hits, _e); log("event: hotkey " + string(_e.id) + " key " + string(_e.key) + " mods " + string(_e.modifiers)); });
    if (!window_ext_is_supported(WindowExtFeature.Hotkeys)) { check("hotkey_register Unsupported", hk_id == WindowExtError.Unsupported, hk_id); return; }
    check("hotkey_register Ctrl+Alt+Shift+F12", hk_id > 0, gw_error_name(hk_id));
    check("same hotkey again AlreadyRegistered", window_ext_hotkey_register(vk_f12, _mods, function(_e) {}) == WindowExtError.AlreadyRegistered);
    var _id2 = window_ext_hotkey_register(vk_f11, _mods, function(_e) {});
    check("second hotkey", _id2 > 0 && _id2 != hk_id, _id2);
    check("hotkey_unregister second", window_ext_hotkey_unregister(_id2) == WindowExtError.Ok);
    check("hotkey_unregister again InvalidId", window_ext_hotkey_unregister(_id2) == WindowExtError.InvalidId);
    if (helper) probe(["hotkey"], function(_r) { log("info: hotkey " + string(_r)); delay = 30; });
});
array_push(steps, function()
{
    if (hk_id <= 0) return;
    if (helper)
    {
        check("hotkey callback once", array_length(hotkey_hits) == 1, array_length(hotkey_hits));
        if (array_length(hotkey_hits) > 0)
            check("hotkey event fields", hotkey_hits[0].id == hk_id && hotkey_hits[0].key == vk_f12 && hotkey_hits[0].modifiers == (WindowExtMod.Ctrl | WindowExtMod.Alt | WindowExtMod.Shift));
    }
    else skip("hotkey press", "no probe helper");
    check("hotkey_unregister_all", window_ext_hotkey_unregister_all() == WindowExtError.Ok);
    check("unregistered: InvalidId", window_ext_hotkey_unregister(hk_id) == WindowExtError.InvalidId);
});

// ---- tray --------------------------------------------------------------------------------------------------------------
array_push(steps, function()
{
    var _on = function(_e) { array_push(tray_events, _e); log("event: tray kind " + string(_e.kind) + " item " + string(_e.item)); };
    var _r = window_ext_tray_create("GMWindow autotest", _on);
    if (!window_ext_is_supported(WindowExtFeature.Tray)) { check("tray_create Unsupported", _r == WindowExtError.Unsupported, _r); return; }
    check("tray_create", _r == WindowExtError.Ok, gw_error_name(_r));
    check("tray_exists", window_ext_tray_exists());
    check("tray_create again updates", window_ext_tray_create("GMWindow autotest 2", _on) == WindowExtError.Ok);
    check("tray_set_tooltip", window_ext_tray_set_tooltip("GMWindow autotest tooltip") == WindowExtError.Ok);
    check("menu_clear", window_ext_tray_menu_clear() == WindowExtError.Ok);
    check("menu_add 1", window_ext_tray_menu_add(1, "First", WindowExtMenuFlag.None) == WindowExtError.Ok);
    check("menu_add separator", window_ext_tray_menu_add(0, "", WindowExtMenuFlag.Separator) == WindowExtError.Ok);
    check("menu_add 2 checked", window_ext_tray_menu_add(2, "Second", WindowExtMenuFlag.Checked) == WindowExtError.Ok);
    check("menu_add 3 disabled", window_ext_tray_menu_add(3, "Third", WindowExtMenuFlag.Disabled) == WindowExtError.Ok);
    check("menu_add duplicate id", window_ext_tray_menu_add(2, "Again", 0) == WindowExtError.InvalidArgument);
    check("menu_set 2", window_ext_tray_menu_set(2, "Second (changed)", WindowExtMenuFlag.None) == WindowExtError.Ok);
    var _b = buffer_create(32 * 32 * 4, buffer_fixed, 1);
    for (var _i = 0; _i < 32 * 32; _i++) buffer_write(_b, buffer_u32, (_i mod 32 < 16) ? 0xFF2080FF : 0xFFFFFFFF);
    check("tray_set_icon 32x32", window_ext_tray_set_icon(_b, 32, 32, false, false) == WindowExtError.Ok);
    check("tray_set_icon too small a buffer", window_ext_tray_set_icon(_b, 64, 64, false, false) == WindowExtError.InvalidArgument);
    check("tray_set_icon size 0", window_ext_tray_set_icon(_b, 0, 32, false, false) == WindowExtError.InvalidArgument);
    buffer_delete(_b);
    tray_events = [];
    delay = 30;
    if (helper) probe(["trayclick"], function(_r)
    {
        log("info: trayclick " + string(_r));
        // the shell may keep a new icon in its hidden overflow area: nothing to click, not a GMWindow failure
        tray_hidden = is_array(_r) && array_length(_r) > 0 && string_pos("err tray icon not visible", _r[0]) == 1;
        delay = 40;
    });
});
array_push(steps, function()
{
    if (!window_ext_tray_exists()) return;
    if (helper && tray_hidden) skip("tray clicks and menu", "the shell shows no position for the icon (hidden overflow area)");
    else if (helper)
    {
        var _click = false;
        for (var _i = 0; _i < array_length(tray_events); _i++) if (tray_events[_i].kind == WindowExtTrayKind.Click) _click = true;
        check("tray left click -> Click event", _click, string(array_length(tray_events)) + " events");
        tray_events = [];
        probe(["traymenu"], function(_r) { log("info: traymenu " + string(_r)); delay = 40; });
    }
});
array_push(steps, function()
{
    if (!window_ext_tray_exists()) return;
    if (helper && !tray_hidden)
    {
        var _item = -2;
        for (var _i = 0; _i < array_length(tray_events); _i++) if (tray_events[_i].kind == WindowExtTrayKind.MenuItem) _item = tray_events[_i].item;
        check("tray menu: first item chosen -> MenuItem 1", _item == 1, _item);
    }
    else if (!helper) skip("tray clicks and menu", "no probe helper");
    check("tray_destroy", window_ext_tray_destroy() == WindowExtError.Ok);
    check("tray gone", !window_ext_tray_exists());
    check("tray_destroy again NotCreated", window_ext_tray_destroy() == WindowExtError.NotCreated);
    check("menu_clear", window_ext_tray_menu_clear() == WindowExtError.Ok);
    window_ext_focus();
    delay = 20;
});

// ---- transparency, click-through and dragging, seen from outside ------------------------------------------------------
array_push(steps, function()
{
    if (helper) probe(["raise"], function(_r) {});
});
array_push(steps, function()
{
    window_ext_move_to_monitor(0);
    window_ext_set_topmost(true);
    var _r = window_ext_set_transparent(WindowExtTransparency.PerPixel, 0);
    check_feature("set_transparent(PerPixel)", _r, WindowExtFeature.TransparentPerPixel);
    if (_r == WindowExtError.Ok)
    {
        check("get_transparent PerPixel", window_ext_get_transparent() == WindowExtTransparency.PerPixel);
        check("PerPixel turned borderless on", window_ext_get_borderless());
    }
    pattern = 1;
    delay = 40;
});
array_push(steps, function()
{
    screen_save("gmwindow_autotest_transparent.png");
    if (!helper) { skip("pixels through the transparent window", "no probe helper"); return; }
    if (window_ext_get_transparent() != WindowExtTransparency.PerPixel) { skip("pixels through the transparent window", "PerPixel unsupported"); return; }
    probe(["sample " + string(centre_x()) + " " + string(centre_y()), "sample " + string(outside_x()) + " " + string(outside_y()), shot_cmd("gmwindow_autotest_screen_perpixel.png")], function(_r)
    {
        var _in = is_array(_r) && array_length(_r) >= 2 ? gw_probe_rgb(_r[0]) : undefined;
        var _out = is_array(_r) && array_length(_r) >= 2 ? gw_probe_rgb(_r[1]) : undefined;
        check("PerPixel: the red square is on screen", is_red(_in), _in);
        check("PerPixel: the desktop shows through (green backdrop)", is_green(_out), _out);
    });
});
array_push(steps, function()
{
    var _s = sq_win();
    window_ext_hit_rect_clear();
    window_ext_hit_rect_add(_s.x, _s.y, _s.w, _s.h);
    check("click-through OutsideRects on", window_ext_set_click_through(WindowExtClickThrough.OutsideRects) == WindowExtError.Ok);
    game_clicks = 0;
    delay = 15;
    if (!helper) { skip("clicks through the window", "no probe helper"); return; }
    probe(["clicks", "click " + string(outside_x()) + " " + string(outside_y()), "clicks", "click " + string(centre_x()) + " " + string(centre_y()), "clicks"], function(_r)
    {
        var _ok = is_array(_r) && array_length(_r) >= 5;
        var _c0 = _ok ? gw_probe_clicks(_r[0]) : -1, _c1 = _ok ? gw_probe_clicks(_r[2]) : -1, _c2 = _ok ? gw_probe_clicks(_r[4]) : -1;
        check("OutsideRects: a click beside the square reaches the desktop", _c0 >= 0 && _c1 == _c0 + 1, string(_c0) + " -> " + string(_c1));
        check("OutsideRects: a click on the square does not reach the desktop", _c1 >= 0 && _c2 == _c1, string(_c1) + " -> " + string(_c2));
        delay = 10;
    });
});
array_push(steps, function()
{
    if (helper) check("OutsideRects: the game got the click on the square", game_clicks >= 1, game_clicks);
    check("click-through Whole", window_ext_set_click_through(WindowExtClickThrough.Whole) == WindowExtError.Ok);
    game_clicks = 0;
    delay = 15;
    if (!helper) return;
    probe(["clicks", "click " + string(centre_x()) + " " + string(centre_y()), "clicks"], function(_r)
    {
        var _ok = is_array(_r) && array_length(_r) >= 3;
        var _c0 = _ok ? gw_probe_clicks(_r[0]) : -1, _c1 = _ok ? gw_probe_clicks(_r[2]) : -1;
        check("Whole: a click on the square reaches the desktop", _c0 >= 0 && _c1 == _c0 + 1, string(_c0) + " -> " + string(_c1));
        delay = 10;
    });
});
array_push(steps, function()
{
    if (helper) check("Whole: the game got no click", game_clicks == 0, game_clicks);
    check("click-through Off", window_ext_set_click_through(WindowExtClickThrough.Off) == WindowExtError.Ok);
    window_ext_hit_rect_clear();
    delay = 15;
    if (!helper) { skip("window_ext_begin_drag with the mouse", "no probe helper"); return; }
    probe_x0 = window_get_x();
    drag_armed = true;
    probe(["drag " + string(centre_x()) + " " + string(centre_y()) + " 60 40"], function(_r) { delay = 20; });
});
array_push(steps, function()
{
    if (helper)
    {
        var _dx = window_get_x() - probe_x0;
        check("begin_drag: the window followed the mouse (+60 px)", abs(_dx - 60) <= 8, _dx);
    }
    drag_armed = false;
    if (!window_ext_is_supported(WindowExtFeature.TransparentColorKey)) return;
    pattern = 2;
    check("set_transparent(ColorKey, c_fuchsia)", window_ext_set_transparent(WindowExtTransparency.ColorKey, c_fuchsia) == WindowExtError.Ok);
    check("get_transparent ColorKey", window_ext_get_transparent() == WindowExtTransparency.ColorKey);
    delay = 30;
});
array_push(steps, function()
{
    if (pattern != 2) return;
    screen_save("gmwindow_autotest_colorkey.png");
    if (!helper) { skip("pixels through the colour key", "no probe helper"); return; }
    probe(["sample " + string(centre_x()) + " " + string(centre_y()), "sample " + string(outside_x()) + " " + string(outside_y()), shot_cmd("gmwindow_autotest_screen_colorkey.png")], function(_r)
    {
        var _in = is_array(_r) && array_length(_r) >= 2 ? gw_probe_rgb(_r[0]) : undefined;
        var _out = is_array(_r) && array_length(_r) >= 2 ? gw_probe_rgb(_r[1]) : undefined;
        check("ColorKey: the red square is on screen", is_red(_in), _in);
        check("ColorKey: fuchsia is see-through (green backdrop)", is_green(_out), _out);
    });
});
array_push(steps, function()
{
    pattern = 0;
    check("set_transparent(None)", window_ext_set_transparent(WindowExtTransparency.None, 0) == WindowExtError.Ok);
    check("get_transparent None", window_ext_get_transparent() == WindowExtTransparency.None);
    check("set_borderless(false)", window_ext_set_borderless(false) == WindowExtError.Ok);
    window_ext_set_topmost(false);
    delay = 30;
});
// ---- Linux: what the desktop and other programs see (the Linux helper has commands for it) ------------------------------
linux_helper = function() { return os_type == os_linux && helper; };
array_push(steps, function()
{
    if (!linux_helper()) return;
    window_ext_set_topmost(true);
    pattern = 1;
    check("opacity 0.5 for the screen check", window_ext_set_opacity(0.5) == WindowExtError.Ok);
    delay = 40;
});
array_push(steps, function()
{
    if (!linux_helper()) return;
    probe(["sample " + string(centre_x()) + " " + string(centre_y()), shot_cmd("gmwindow_autotest_screen_opacity.png")], function(_r)
    {
        var _c = is_array(_r) ? gw_probe_rgb(_r[0]) : undefined;
        check("opacity 0.5: red over the green backdrop mixes", is_array(_c) && abs(_c[0] - 120) < 30 && abs(_c[1] - 130) < 30, _c);
        window_ext_set_opacity(1);
        drop_ev = undefined;
        check("drop_enable for the drop check", window_ext_drop_enable(function(_e) { drop_ev = _e; log("event: drop " + string(_e)); }) == WindowExtError.Ok);
        delay = 30;
    });
});
array_push(steps, function()
{
    if (!linux_helper()) return;
    probe(["drop " + string(centre_x()) + " " + string(centre_y())], function(_r) { log("info: drop " + string(_r)); drop_ans = _r; delay = 30; wait_for(function() { return is_struct(drop_ev); }, 5000); }, 40000);
});
array_push(steps, function()
{
    if (!linux_helper()) return;
    check("drop: the other program says it was taken", is_array(drop_ans) && drop_ans[0] == "ok", drop_ans);
    check("drop: callback with 2 paths", is_struct(drop_ev) && array_length(drop_ev.files) == 2, drop_ev);
    if (is_struct(drop_ev) && array_length(drop_ev.files) == 2)
    {
        check("drop: the paths are right (spaces, %, accents)", drop_ev.files[0] == "/tmp/gmw drop one.txt" && drop_ev.files[1] == "/tmp/gmw drop ñ 100%.txt", drop_ev.files);
        var _s = sq_win();
        check("drop: position", abs(drop_ev.x - (_s.x + _s.w / 2)) <= 3 && abs(drop_ev.y - (_s.y + _s.h / 2)) <= 3, string(drop_ev.x) + "," + string(drop_ev.y));
    }
    window_ext_drop_disable();
    if (!window_ext_is_supported(WindowExtFeature.CursorConfine)) return;
    var _s2 = sq_win();
    check("cursor_confine to the square", window_ext_cursor_confine(_s2.x, _s2.y, _s2.w, _s2.h) == WindowExtError.Ok);
    delay = 10;
    probe(["push 2000 0", "push 0 2000", "push -2000 0", "push 0 -2000"], function(_r)
    {
        var _ok = is_array(_r) && array_length(_r) == 4;
        var _x0 = gw_probe_x(sq.x), _y0 = gw_probe_y(sq.y), _x1 = gw_probe_x(sq.x + sq.w), _y1 = gw_probe_y(sq.y + sq.h);
        for (var _i = 0; _ok && _i < 4; _i++)
        {
            var _p = string_split(_r[_i], " ");
            var _px = real(_p[1]), _py = real(_p[2]);
            if (_px < _x0 - 2 || _px > _x1 + 2 || _py < _y0 - 2 || _py > _y1 + 2) _ok = false;
        }
        check("cursor confined: pushes of 2000 px stay in the square", _ok, string(_r) + " square " + string([_x0, _y0, _x1, _y1]));
        window_ext_cursor_release();
        delay = 10;
    });
});
array_push(steps, function()
{
    if (!linux_helper() || !window_ext_is_supported(WindowExtFeature.CursorConfine)) return;
    probe(["push 600 0"], function(_r)
    {
        var _p = is_array(_r) ? string_split(_r[0], " ") : [];
        check("cursor_release: the mouse leaves the square", array_length(_p) == 3 && real(_p[1]) > gw_probe_x(sq.x + sq.w) + 50, _r);
    });
});
array_push(steps, function()
{
    if (!linux_helper()) return;
    window_ext_prevent_sleep(WindowExtSleep.Display);
    probe(["inhibited 4", "inhibited 8"], function(_r)
    {
        if (is_array(_r) && string_pos("err no GNOME", _r[0]) == 1) { skip("keep awake, seen by the desktop", "not a GNOME session"); return; }
        check("prevent_sleep(Display): GNOME holds sleep and idle", is_array(_r) && _r[0] == "yes" && _r[1] == "yes", _r);
        window_ext_prevent_sleep(WindowExtSleep.System);
    });
});
array_push(steps, function()
{
    if (!linux_helper()) return;
    probe(["inhibited 4", "inhibited 8"], function(_r)
    {
        if (is_array(_r) && string_pos("err no GNOME", _r[0]) == 1) return;
        check("prevent_sleep(System): GNOME holds sleep only", is_array(_r) && _r[0] == "yes" && _r[1] == "no", _r);
        window_ext_prevent_sleep(WindowExtSleep.Allow);
    });
});
array_push(steps, function()
{
    if (!linux_helper()) return;
    probe(["inhibited 4"], function(_r)
    {
        if (is_array(_r) && string_pos("err no GNOME", _r[0]) == 1) return;
        check("prevent_sleep(Allow): GNOME holds nothing", is_array(_r) && _r[0] == "no", _r);
    });
    window_ext_set_taskbar_visible(false);
    window_ext_set_dark_mode(true);
    delay = 20;
});
array_push(steps, function()
{
    if (!linux_helper()) return;
    var _w = string(int64(window_handle()));
    probe(["prop " + _w + " _NET_WM_STATE", "prop " + _w + " _GTK_THEME_VARIANT", shot_cmd("gmwindow_autotest_screen_dark.png")], function(_r)
    {
        var _ok = is_array(_r) && array_length(_r) >= 2;
        check("the window manager keeps it off the taskbar and on top", _ok && string_pos("SKIP_TASKBAR", _r[0]) > 0 && string_pos("ABOVE", _r[0]) > 0, _r);
        if (window_ext_is_supported(WindowExtFeature.DarkMode)) check("dark title bar asked for", _ok && string_pos("dark", _r[1]) > 0, _r);
        window_ext_set_taskbar_visible(true);
        window_ext_set_dark_mode(false);
        saved_w = window_get_width();
        resize_armed = true;
        probe(["drag " + string(centre_x()) + " " + string(centre_y()) + " 80 0"], function(_r2) { delay = 30; });
    });
});
array_push(steps, function()
{
    if (!linux_helper()) return;
    resize_armed = false;
    check("begin_resize(Right): the window got 80 px wider", abs(window_get_width() - saved_w - 80) <= 8, string(saved_w) + " -> " + string(window_get_width()));
    window_set_size(saved_w, window_get_height());
    window_ext_set_topmost(false);
    pattern = 0;
    delay = 30;
});
array_push(steps, function()
{
    if (os_type != os_linux) return;
    saved_h = window_get_height();
    window_ext_set_borderless(true);
    window_set_size(900, 500);
    delay = 90;
});
array_push(steps, function()
{
    if (os_type != os_linux) return;
    check("the game's own window_set_size right after set_borderless wins", window_get_width() == 900 && window_get_height() == 500, string([window_get_width(), window_get_height()]));
    if (linux_helper()) probe(["geom " + string(window_ext_get_window_handle())], function(_r) { check("... and the desktop shows that size", is_array(_r) && _r[0] == "geom 900 500", _r); });
});
array_push(steps, function()
{
    if (os_type != os_linux) return;
    window_ext_set_borderless(false);
    delay = 60;
});
array_push(steps, function()
{
    if (os_type != os_linux) return;
    window_set_size(saved_w, saved_h);
    delay = 30;
});
// ---- a second monitor ---------------------------------------------------------------------------------------------------
array_push(steps, function()
{
    events = [];
    var _l = window_ext_get_monitors();
    if (!is_struct(_l) || _l.count < 2) { skip("move to a second monitor and back", "one monitor"); return; }
    window_ext_set_on_state(function(_e) { array_push(events, _e); log("event: " + gw_state_event_text(_e)); });
    check("move_to_monitor(1)", window_ext_move_to_monitor(1) == WindowExtError.Ok);
    delay = 40;
    wait_for(function() { return window_ext_get_window_monitor() == 1 && array_length(events) >= 2; });
});
array_push(steps, function()
{
    var _l = window_ext_get_monitors();
    if (!is_struct(_l) || _l.count < 2) return;
    var _m = _l.monitors[1], _seen = false;
    for (var _i = 0; _i < array_length(events); _i++) if (events[_i].kind == WindowExtStateKind.MonitorChanged) _seen = true;
    check("window now on monitor 1", window_ext_get_window_monitor() == 1 && window_get_x() >= _m.x && window_get_x() < _m.x + _m.width, window_get_x());
    check("MonitorChanged event", _seen, string(array_length(events)) + " events");
    check("move_to_monitor(0) again", window_ext_move_to_monitor(0) == WindowExtError.Ok);
    delay = 40;
    wait_for(function() { return window_ext_get_window_monitor() == 0; });
});
array_push(steps, function()
{
    check("window on monitor 0", window_ext_get_window_monitor() == 0, window_ext_get_window_monitor());
    window_ext_clear_on_state();
});
array_push(steps, function()
{
    check("opaque, framed window again", !window_ext_get_borderless() && window_ext_get_transparent() == WindowExtTransparency.None);
    // shutdown resets everything; the extension keeps working after it
    window_ext_set_opacity(0.8);
    window_ext_shutdown();
    check("after shutdown: opacity 1", abs(window_ext_get_opacity() - 1) < 0.01, window_ext_get_opacity());
    check("after shutdown: the window is found again", window_ext_get_window_handle() == int64(window_handle()));
});
