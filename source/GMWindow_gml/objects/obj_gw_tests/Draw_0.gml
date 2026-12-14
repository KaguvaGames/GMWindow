/// The test pattern for the transparency checks: a red square on transparent (1) or on the colour key (2)
if (pattern == 0) exit;
if (pattern == 1) draw_clear_alpha(c_black, 0); else draw_clear(c_fuchsia);
draw_set_colour(c_red);
draw_set_alpha(1);
draw_rectangle(sq.x, sq.y, sq.x + sq.w - 1, sq.y + sq.h - 1, false);
