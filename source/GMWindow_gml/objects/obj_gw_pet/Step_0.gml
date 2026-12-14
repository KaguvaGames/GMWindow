/// Pet: input, walking, hit rect
t += delta_time / 1000000;
if (settle > 0)
{
    settle -= delta_time / 1000000;
    if (window_get_x() != win_x || window_get_y() != win_y) window_set_position(win_x, win_y);
}

// only the pet (and its hint) take the mouse
window_ext_hit_rect_clear();
window_ext_hit_rect_add(pet.x - pet.r - 8, pet.y - pet.r - 8, pet.r * 2 + 16, pet.r * 2 + 30);

var _mx = device_mouse_x_to_gui(0), _my = device_mouse_y_to_gui(0);
var _over = point_distance(_mx, _my, pet.x, pet.y) < pet.r + 6;
if (_over && mouse_check_button_pressed(mb_left))
{
    window_ext_begin_drag();   // the OS-independent drag: the window follows the mouse until the button is up
    walk_target = -1;
    settle = 0;
    walk_wait = 180;
}
if ((_over && mouse_check_button_pressed(mb_right)) || keyboard_check_pressed(vk_escape))
{
    room_goto(rm_gw_menu);
    exit;
}

// walk along the bottom of the work area now and then (not while dragged)
if (walk && !mouse_check_button(mb_left))
{
    if (walk_target < 0)
    {
        walk_wait--;
        if (walk_wait <= 0) walk_target = work.x + irandom(max(1, work.w - win_w));
    }
    else
    {
        win_x = window_get_x();
        var _dx = clamp(walk_target - win_x, -2, 2);
        window_set_position(win_x + _dx, window_get_y());
        if (abs(walk_target - win_x) <= 2) { walk_target = -1; walk_wait = 240 + irandom(240); }
    }
}
