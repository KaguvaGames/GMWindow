/// The application surface is cleared to transparent (or to the colour key); everything is drawn in Draw GUI
if (mode == WindowExtTransparency.ColorKey) draw_clear(c_fuchsia);
else draw_clear_alpha(c_black, 0);
