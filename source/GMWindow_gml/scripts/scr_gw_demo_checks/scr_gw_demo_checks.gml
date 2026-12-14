// GMWindow demo: the autotest's link to an outside helper (tools/windows/gw_probe_helper.ps1 on Windows,
// tools/linux/gw_probe_helper.py on Linux).
// The helper runs in the desktop session beside the game, shows a solid green backdrop behind it and does what a
// person would: reads screen pixels, clicks, presses hotkeys, clicks the tray icon. The game asks through a file in
// its save area and reads the answer from another:
//   gmwindow_probe_req.txt   "seq <n>" then one command per line:
//       ping | sample <x> <y> | click <x> <y> | clicks | hotkey | trayclick | traymenu | drag <x> <y> <dx> <dy>
//   gmwindow_probe_res.txt   "seq <n>" then one answer per command line ("ok", "rgb r g b", "clicks n", "err ...")
// Coordinates are desktop pixels. Without the helper (macOS, a person running the demo) the probe steps
// are reported as SKIP.

/// @desc Sends a request; returns its sequence number
function gw_probe_send(_commands)
{
    static _seq = 0;
    _seq++;
    if (file_exists("gmwindow_probe_res.txt")) file_delete("gmwindow_probe_res.txt");
    var _f = file_text_open_write("gmwindow_probe_req.tmp");
    file_text_write_string(_f, "seq " + string(_seq));
    file_text_writeln(_f);
    for (var _i = 0; _i < array_length(_commands); _i++)
    {
        file_text_write_string(_f, _commands[_i]);
        file_text_writeln(_f);
    }
    file_text_close(_f);
    if (file_exists("gmwindow_probe_req.txt")) file_delete("gmwindow_probe_req.txt");
    file_rename("gmwindow_probe_req.tmp", "gmwindow_probe_req.txt");
    return _seq;
}

/// @desc The answer lines (without "seq") for a request, or undefined while there is none
function gw_probe_poll(_seq)
{
    if (!file_exists("gmwindow_probe_res.txt")) return undefined;
    var _f = file_text_open_read("gmwindow_probe_res.txt");
    if (_f < 0) return undefined;
    var _lines = [];
    var _guard = 0;
    while (!file_text_eof(_f) && _guard < 1000)
    {
        var _l = string_trim(file_text_read_string(_f));
        file_text_readln(_f);
        if (_l != "") array_push(_lines, _l);
        _guard++;
    }
    file_text_close(_f);
    if (array_length(_lines) == 0 || _lines[0] != "seq " + string(_seq)) return undefined;
    array_delete(_lines, 0, 1);
    return _lines;
}

/// @desc [r, g, b] from an "rgb r g b" answer, or undefined
function gw_probe_rgb(_line)
{
    var _p = string_split(_line, " ");
    if (array_length(_p) != 4 || _p[0] != "rgb") return undefined;
    return [real(_p[1]), real(_p[2]), real(_p[3])];
}

/// @desc The number of an "clicks n" answer, or -1
function gw_probe_clicks(_line)
{
    var _p = string_split(_line, " ");
    if (array_length(_p) != 2 || _p[0] != "clicks") return -1;
    return real(_p[1]);
}

/// @desc Desktop pixel of a point given in application-surface pixels (the window may be scaled)
function gw_probe_x(_x) { return window_get_x() + round(_x * window_get_width() / max(1, surface_get_width(application_surface))); }
function gw_probe_y(_y) { return window_get_y() + round(_y * window_get_height() / max(1, surface_get_height(application_surface))); }
