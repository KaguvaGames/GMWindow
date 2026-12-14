var _d = global.gw_drop_page.drops;
for (var _i = array_length(_d) - 1; _i >= 0; _i--) { _d[_i].t--; if (_d[_i].t <= 0) array_delete(_d, _i, 1); }
