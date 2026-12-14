/// GMWindow demo: the main menu
version = window_ext_get_version();
if (is_undefined(version)) version = "GMWindow is not available on this platform";
features = "";
if (!is_undefined(window_ext_get_version()))
{
    var _yes = "", _no = "", _n = 0;
    for (var _f = 0; _f <= WindowExtFeature.CornerStyle; _f++)
    {
        if (window_ext_is_supported(_f))
        {
            _yes += gw_feature_name(_f) + "  ";
            _n++;
            if (_n mod 9 == 0) _yes += "\n                ";   // wrap: keep the list on screen
        }
        else _no += gw_feature_name(_f) + "  ";
    }
    features = "Supported here: " + _yes + "\nNot here: " + (_no == "" ? "-" : _no);
}
