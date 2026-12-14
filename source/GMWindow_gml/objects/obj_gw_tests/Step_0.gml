/// One step per frame; steps can wait (delay frames) or ask the probe helper and wait for its answer
if (!started)
{
    if (!global.gw_autotest && !keyboard_check_pressed(vk_enter) && !mouse_check_button_pressed(mb_left)) exit;
    started = true;
    log("start " + date_datetime_string(date_current_datetime()));
    exit;
}
if (finished) exit;

if (mouse_check_button_pressed(mb_left))
{
    game_clicks++;
    if (drag_armed) { drag_armed = false; window_ext_begin_drag(); }
    if (resize_armed) { resize_armed = false; window_ext_begin_resize(WindowExtEdge.Right); }
}

if (probe_seq >= 0)
{
    var _r = gw_probe_poll(probe_seq);
    if (!is_undefined(_r) || current_time > probe_until)
    {
        var _then = probe_then;
        probe_seq = -1;
        probe_then = undefined;
        _then(_r);
    }
    exit;
}
if (delay > 0) { delay--; exit; }
if (is_method(wait_cond))
{
    if (!wait_cond() && current_time < wait_until) exit;
    wait_cond = undefined;
    delay = 5;   // events that came with it
    exit;
}

if (step_i < array_length(steps))
{
    var _s = steps[step_i];
    step_i++;
    _s();
    exit;
}

finished = true;
log("RESULT pass=" + string(passes) + " fail=" + string(fails) + " skip=" + string(skips));
log("done RESULT=" + (fails == 0 ? "PASS" : "FAIL (" + string(fails) + " failed)"));
var _f = file_text_open_write("gmwindow_autotest_log.txt");
for (var _i = 0; _i < array_length(lines); _i++) { file_text_write_string(_f, lines[_i]); file_text_writeln(_f); }
file_text_close(_f);
if (global.gw_autotest)
{
    screen_save("gmwindow_autotest_rm_gw_tests.png");
    gw_probe_send(["quit"]);
    global.gw_tour = true;
}
