/// GMWindow demo: tray icon + menu, global hotkeys, taskbar / Dock progress, attention, keeping the computer awake.
/// Callbacks write to global.gw_tray_page (not to this instance): one can still arrive on the frame after the page
/// is left, and a method bound to a destroyed instance must not run.
global.gw_tray_page = { log: [], keep_awake: false, hidden: false };
progress_state = WindowExtProgress.None;
progress_value = 0;
sleep_mode = WindowExtSleep.Allow;
taskbar_visible = true;
hotkeys = [];

/// The tray menu: ids come back in WindowExtTrayEvent.item
build_menu = function()
{
    window_ext_tray_menu_clear();
    window_ext_tray_menu_add(1, "Show the game", WindowExtMenuFlag.None);
    window_ext_tray_menu_add(2, "Hide the game", WindowExtMenuFlag.None);
    window_ext_tray_menu_add(-1, "", WindowExtMenuFlag.Separator);
    window_ext_tray_menu_add(3, "Keep the computer awake", global.gw_tray_page.keep_awake ? WindowExtMenuFlag.Checked : WindowExtMenuFlag.None);
    window_ext_tray_menu_add(4, "A disabled item", WindowExtMenuFlag.Disabled);
    window_ext_tray_menu_add(-1, "", WindowExtMenuFlag.Separator);
    window_ext_tray_menu_add(9, "Quit", WindowExtMenuFlag.None);
};

on_tray = function(_e)
{
    var _p = global.gw_tray_page;
    var _names = ["Click", "DoubleClick", "RightClick", "MenuItem"];
    gw_log_push(_p.log, "tray: " + _names[_e.kind] + (_e.kind == WindowExtTrayKind.MenuItem ? " item " + string(_e.item) : ""));
    if (_e.kind == WindowExtTrayKind.Click || _e.item == 1) { window_ext_set_visible(true); window_ext_focus(); _p.hidden = false; }
    if (_e.item == 2) { window_ext_set_visible(false); _p.hidden = true; }
    if (_e.item == 3)
    {
        _p.keep_awake = !_p.keep_awake;
        window_ext_prevent_sleep(_p.keep_awake ? WindowExtSleep.Display : WindowExtSleep.Allow);
        window_ext_tray_menu_set(3, "Keep the computer awake", _p.keep_awake ? WindowExtMenuFlag.Checked : WindowExtMenuFlag.None);
    }
    if (_e.item == 9) game_end();
};

on_hotkey = function(_e)
{
    var _p = global.gw_tray_page;
    gw_log_push(_p.log, "hotkey " + string(_e.id) + " (key " + string(_e.key) + ", modifiers " + string(_e.modifiers) + ")");
    if (_e.key == ord("G"))
    {
        _p.hidden = !_p.hidden;
        window_ext_set_visible(!_p.hidden);
        if (!_p.hidden) window_ext_focus();
    }
};

/// A 32x32 tray icon drawn on a surface (GameMaker surfaces read back as BGRA)
make_icon = function(_colour)
{
    var _s = surface_create(32, 32);
    surface_set_target(_s);
    draw_clear_alpha(c_black, 0);
    gw_alpha_blend_begin();
    draw_set_colour(_colour);
    draw_circle(16, 16, 14, false);
    draw_set_colour(c_white);
    draw_circle(11, 13, 4, false);
    draw_circle(21, 13, 4, false);
    gw_alpha_blend_end();
    surface_reset_target();
    var _b = buffer_create(32 * 32 * 4, buffer_fixed, 1);
    buffer_get_surface(_b, _s, 0);
    surface_free(_s);
    var _r = window_ext_tray_set_icon(_b, 32, 32, true, false);
    buffer_delete(_b);
    return _r;
};

say = function(_what, _r) { gw_log_push(global.gw_tray_page.log, _what + ": " + gw_result(_r)); };
