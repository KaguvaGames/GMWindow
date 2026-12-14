/// Back to a normal window
window_ext_set_click_through(WindowExtClickThrough.Off);
window_ext_hit_rect_clear();
window_ext_set_transparent(WindowExtTransparency.None, 0);
window_ext_set_borderless(false);
window_ext_set_topmost(false);
window_set_size(saved.w, saved.h);
window_set_position(saved.x, saved.y);
display_set_gui_size(1366, 768);
if (surface_exists(application_surface)) surface_resize(application_surface, 1366, 768);
