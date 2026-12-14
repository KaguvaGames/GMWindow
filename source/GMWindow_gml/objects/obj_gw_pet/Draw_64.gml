/// Pet
gw_alpha_blend_begin();
var _bob = (walk_target >= 0) ? abs(sin(t * 8)) * 6 : 0;
gw_draw_pet(pet.x, pet.y - _bob, pet.r, t, colour);
draw_set_halign(fa_center);
draw_set_colour(c_black);
draw_set_alpha(0.55);
var _hint = "drag me  -  right-click: back";
draw_roundrect_ext(pet.x - string_width(_hint) / 2 - 8, pet.y + pet.r + 4, pet.x + string_width(_hint) / 2 + 8, pet.y + pet.r + 26, 8, 8, false);
draw_set_alpha(1);
draw_set_colour(c_white);
draw_text(pet.x, pet.y + pet.r + 6, _hint);
if (status != "") draw_text_ext(win_w / 2, 8, status, 18, win_w - 16);
draw_set_halign(fa_left);
gw_alpha_blend_end();
