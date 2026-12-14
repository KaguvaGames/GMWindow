/// GMWindow demo: files dragged from Explorer / Finder / the file manager onto the window.
/// The callback writes to global.gw_drop_page (see obj_gw_tray for why not to this instance). Pictures (.png / .jpg /
/// .gif) are shown with sprite_add, which reads any path on desktop platforms.
global.gw_drop_page = { log: [], drops: [], sprite: -1, sprite_name: "" };
var _r = window_ext_drop_enable(function(_e)
{
    var _p = global.gw_drop_page;
    gw_log_push(_p.log, string(array_length(_e.files)) + " item(s) at " + string(_e.x) + "," + string(_e.y));
    array_push(_p.drops, { x: _e.x, y: _e.y, t: 90 });
    for (var _i = 0; _i < array_length(_e.files); _i++)
    {
        var _f = _e.files[_i];
        gw_log_push(_p.log, "  " + _f);
        var _ext = string_lower(filename_ext(_f));
        if (_ext == ".png" || _ext == ".jpg" || _ext == ".jpeg" || _ext == ".gif")
        {
            var _s = sprite_add(_f, 1, false, false, 0, 0);
            if (_s >= 0)
            {
                if (_p.sprite >= 0) sprite_delete(_p.sprite);
                _p.sprite = _s;
                _p.sprite_name = filename_name(_f);
            }
        }
    }
});
gw_log_push(global.gw_drop_page.log, "drop_enable: " + gw_result(_r));
