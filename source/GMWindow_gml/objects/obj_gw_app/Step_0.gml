/// The autotest's page tour: each page for 90 frames, a screenshot, then the next; quits after the last
if (!global.gw_tour) exit;
if (tour_i < 0 || room != tour_rooms[tour_i])
{
    if (tour_i < 0) { tour_i = 0; room_goto(tour_rooms[0]); }
    tour_frames = 0;
    exit;
}
tour_frames++;
if (tour_frames == 90)
{
    screen_save("gmwindow_autotest_" + room_get_name(room) + ".png");
    show_debug_message("GMWindow demo: screenshot " + room_get_name(room));
}
if (tour_frames > 95)
{
    tour_i++;
    if (tour_i >= array_length(tour_rooms))
    {
        global.gw_tour = false;
        var _f = file_text_open_append("gmwindow_autotest_log.txt");
        file_text_write_string(_f, "tour done");
        file_text_writeln(_f);
        file_text_close(_f);
        window_ext_shutdown();
        game_end();
        exit;
    }
    tour_frames = 0;
    room_goto(tour_rooms[tour_i]);
}
