/// Tray / hotkeys / taskbar page
if (gw_ui_header("Tray, hotkeys, taskbar", "Every action is logged on the right. Callbacks arrive on a later frame.")) { room_goto(rm_gw_menu); exit; }
var _x = 24, _y = 70, _w = 200, _h = 34, _g = 8;

gw_ui_text(_x, _y, "Tray / menu-bar icon", GW_UI_ACCENT); _y += 26;
var _has = window_ext_tray_exists();
if (gw_ui_button(_x, _y, _w, _h, _has ? "Update tooltip" : "Create icon", true, _has))
{
    say("tray_create", window_ext_tray_create("GMWindow demo - " + string(current_second), on_tray));
    build_menu();
}
if (gw_ui_button(_x + _w + _g, _y, _w, _h, "Custom icon", _has)) say("tray_set_icon", make_icon(make_colour_hsv(irandom(255), 200, 230)));
if (gw_ui_button(_x + 2 * (_w + _g), _y, _w, _h, "Destroy icon", _has)) say("tray_destroy", window_ext_tray_destroy());
_y += _h + 6;
gw_ui_text(_x, _y, "Left click: show the game. Right click: the menu.", GW_UI_DIM); _y += 34;

gw_ui_text(_x, _y, "Global hotkeys (work while another app has focus)", GW_UI_ACCENT); _y += 26;
if (gw_ui_button(_x, _y, 2 * _w + _g, _h, "Register Ctrl+Shift+G (hide / show)", array_length(hotkeys) == 0))
{
    var _id = window_ext_hotkey_register(ord("G"), WindowExtMod.Ctrl | WindowExtMod.Shift, on_hotkey);
    say("hotkey_register Ctrl+Shift+G", _id);
    if (_id > 0) array_push(hotkeys, _id);
    var _id2 = window_ext_hotkey_register(vk_f9, WindowExtMod.Ctrl | WindowExtMod.Alt, on_hotkey);
    say("hotkey_register Ctrl+Alt+F9 (logs)", _id2);
    if (_id2 > 0) array_push(hotkeys, _id2);
}
if (gw_ui_button(_x + 2 * (_w + _g), _y, _w, _h, "Unregister all", array_length(hotkeys) > 0))
{
    say("hotkey_unregister_all", window_ext_hotkey_unregister_all());
    hotkeys = [];
}
_y += _h + 30;

gw_ui_text(_x, _y, "Taskbar button / Dock icon progress", GW_UI_ACCENT); _y += 26;
var _labels = ["None", "25%", "50%", "100%", "Paused", "Error", "Busy"];
var _states = [WindowExtProgress.None, WindowExtProgress.Normal, WindowExtProgress.Normal, WindowExtProgress.Normal, WindowExtProgress.Paused, WindowExtProgress.Error, WindowExtProgress.Indeterminate];
var _vals = [0, 0.25, 0.5, 1, 0.6, 0.8, 0];
for (var _i = 0; _i < 7; _i++)
{
    if (gw_ui_button(_x + _i * 90, _y, 82, _h, _labels[_i], true, progress_state == _states[_i] && progress_value == _vals[_i]))
    {
        progress_state = _states[_i];
        progress_value = _vals[_i];
        say("set_progress " + _labels[_i], window_ext_set_progress(progress_state, progress_value));
    }
}
_y += _h + 30;

gw_ui_text(_x, _y, "Attention (switch to another window within 3 s to see it)", GW_UI_ACCENT); _y += 26;
var _kinds = [WindowExtAttention.Informational, WindowExtAttention.Critical, WindowExtAttention.Stop];
var _kn = ["Informational", "Critical", "Stop"];
for (var _i = 0; _i < 3; _i++)
{
    if (gw_ui_button(_x + _i * (_w + _g), _y, _w, _h, _kn[_i]))
    {
        var _k = _kinds[_i], _n = _kn[_i];
        if (_k == WindowExtAttention.Stop) say("request_attention Stop", window_ext_request_attention(_k));
        else call_later(3, time_source_units_seconds, method({ k: _k, n: _n }, function() { gw_log_push(global.gw_tray_page.log, "request_attention " + n + ": " + gw_result(window_ext_request_attention(k))); }));
    }
}
_y += _h + 30;

gw_ui_text(_x, _y, "Keep the computer awake", GW_UI_ACCENT); _y += 26;
var _sn = ["Allow sleep", "Keep system awake", "Keep display on"];
for (var _i = 0; _i < 3; _i++)
{
    if (gw_ui_button(_x + _i * (_w + _g), _y, _w, _h, _sn[_i], true, sleep_mode == _i))
    {
        sleep_mode = _i;
        say("prevent_sleep " + _sn[_i], window_ext_prevent_sleep(_i));
    }
}
_y += _h + 30;

gw_ui_text(_x, _y, "Taskbar button / Dock icon", GW_UI_ACCENT); _y += 26;
if (gw_ui_button(_x, _y, 2 * _w + _g, _h, taskbar_visible ? "Hide from taskbar / Dock" : "Show in taskbar / Dock"))
{
    taskbar_visible = !taskbar_visible;
    say("set_taskbar_visible " + string(taskbar_visible), window_ext_set_taskbar_visible(taskbar_visible));
}

gw_ui_log(700, 70, 642, 670, global.gw_tray_page.log);
