/// Autotest page
if (pattern != 0) exit;
if (gw_ui_header("Autotest", started ? "" : "Click or press Enter to run every check that needs no person")) { room_goto(rm_gw_menu); exit; }
gw_ui_text(24, 64, "pass " + string(passes) + "   fail " + string(fails) + "   skip " + string(skips) + (finished ? "   done" : ""), fails == 0 ? GW_UI_OK : GW_UI_BAD);
var _n = array_length(lines);
var _first = max(0, _n - 28);
for (var _i = _first; _i < _n; _i++)
{
    var _l = lines[_i];
    gw_ui_text(24, 92 + (_i - _first) * 22, _l, string_pos("FAIL", _l) == 1 ? GW_UI_BAD : (string_pos("PASS", _l) == 1 ? GW_UI_TEXT : GW_UI_DIM));
}
