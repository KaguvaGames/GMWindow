/// Main menu
draw_set_colour(GW_UI_BG);
draw_rectangle(0, 0, display_get_gui_width(), display_get_gui_height(), false);
gw_ui_text(60, 50, "GMWindow demo", GW_UI_ACCENT);
gw_ui_text(60, 76, version, GW_UI_DIM);

var _x = 60, _y = 130, _w = 360, _h = 60, _gap = 80;
if (gw_ui_button(_x, _y, _w, _h, "Desktop pet")) room_goto(rm_gw_pet);
gw_ui_text(_x + _w + 30, _y + 10, "Borderless, per-pixel transparent, click-through, always on top: drag it around", GW_UI_DIM);
_y += _gap;
if (gw_ui_button(_x, _y, _w, _h, "Tray, hotkeys, taskbar")) room_goto(rm_gw_tray);
gw_ui_text(_x + _w + 30, _y + 10, "Tray icon + menu, global hotkeys, taskbar / Dock progress, attention, keep awake", GW_UI_DIM);
_y += _gap;
if (gw_ui_button(_x, _y, _w, _h, "Window and monitors")) room_goto(rm_gw_monitors);
gw_ui_text(_x + _w + 30, _y + 10, "Monitors, move between them, state + events, custom title bar, dark mode, cursor", GW_UI_DIM);
_y += _gap;
if (gw_ui_button(_x, _y, _w, _h, "Drop files")) room_goto(rm_gw_drop);
gw_ui_text(_x + _w + 30, _y + 10, "Drag files from the file manager onto the window", GW_UI_DIM);
_y += _gap;
if (gw_ui_button(_x, _y, _w, _h, "Autotest")) room_goto(rm_gw_tests);
gw_ui_text(_x + _w + 30, _y + 10, "Runs every check that needs no person and shows the results", GW_UI_DIM);
_y += _gap;

gw_ui_text(60, 600, features, GW_UI_DIM);
