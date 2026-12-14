/// Drop page
if (gw_ui_header("Drop files", "Drag files or folders onto this window. Their paths arrive in one callback per drop.")) { room_goto(rm_gw_menu); exit; }
var _p = global.gw_drop_page;
gw_ui_panel(24, 70, 640, 670);
if (_p.sprite >= 0)
{
    var _s = min(1, 600 / sprite_get_width(_p.sprite), 600 / sprite_get_height(_p.sprite));
    draw_sprite_ext(_p.sprite, 0, 44, 100, _s, _s, 0, c_white, 1);
    gw_ui_text(44, 76, _p.sprite_name, GW_UI_DIM);
}
else
{
    draw_set_halign(fa_center);
    gw_ui_text(344, 380, "Drop a picture here to see it", GW_UI_DIM);
    draw_set_halign(fa_left);
}
// where the drops landed (window pixels; the GUI is scaled to the window)
var _sx = display_get_gui_width() / max(1, window_get_width()), _sy = display_get_gui_height() / max(1, window_get_height());
for (var _i = 0; _i < array_length(_p.drops); _i++)
{
    var _d = _p.drops[_i];
    draw_set_alpha(_d.t / 90);
    draw_set_colour(GW_UI_ACCENT);
    draw_circle(_d.x * _sx, _d.y * _sy, 20 + (90 - _d.t) * 0.5, true);
    draw_set_alpha(1);
}
gw_ui_log(680, 70, 662, 670, _p.log);
