/// GMWindow demo: app controller (persistent, created once in rm_gw_menu)
// persistent: coming back to rm_gw_menu (which holds it) must not make a second one
if (instance_number(obj_gw_app) > 1) { instance_destroy(); exit; }
/// Autotest: environment variable GMWINDOW_AUTOTEST=1 (Windows) or the command-line flag -autotest (macOS: `open`
/// passes no environment). The autotest runs rm_gw_tests, then visits every page for a screenshot and quits.
global.gw_autotest = environment_get_variable("GMWINDOW_AUTOTEST") == "1";
for (var _i = 1; _i < parameter_count(); _i++) if (parameter_string(_i) == "-autotest") global.gw_autotest = true;
global.gw_tour = false;   // set by the autotest when its checks are done
tour_rooms = [rm_gw_menu, rm_gw_pet, rm_gw_tray, rm_gw_monitors, rm_gw_drop];
tour_i = -1;
tour_frames = 0;

// Log GML errors instead of a dialog that would hang an autotest
exception_unhandled_handler(function(_e)
{
    var _text = is_struct(_e) && variable_struct_exists(_e, "longMessage") ? string(_e.longMessage) + "\n" + string(_e.stacktrace) : string(_e);
    var _f = file_text_open_append("gmwindow_autotest_crash.txt");
    file_text_write_string(_f, _text);
    file_text_close(_f);
    show_debug_message("GMWINDOW CRASH: " + _text);
    return 0;
});

display_set_gui_size(1366, 768);
show_debug_message("GMWindow demo: " + string(window_ext_get_version()) + (global.gw_autotest ? " (autotest)" : ""));
if (global.gw_autotest) room_goto(rm_gw_tests);
