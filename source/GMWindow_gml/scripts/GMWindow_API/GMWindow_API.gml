// ##### extgen :: Auto-generated file do not edit!! #####

// #####################################################################
// # Macros
// #####################################################################

// #####################################################################
// # Enums
// #####################################################################

enum WindowExtError
{
    Ok = 0,
    NoWindow = -1,
    InvalidArgument = -2,
    Unsupported = -3,
    InvalidId = -4,
    AlreadyRegistered = -5,
    Failed = -6,
    NotCreated = -7
}

enum WindowExtFeature
{
    Borderless = 0,
    TransparentPerPixel = 1,
    TransparentColorKey = 2,
    ClickThrough = 3,
    Topmost = 4,
    Opacity = 5,
    DragRegions = 6,
    BeginDrag = 7,
    StateEvents = 8,
    Monitors = 9,
    Progress = 10,
    Attention = 11,
    Tray = 12,
    Hotkeys = 13,
    FileDrop = 14,
    PreventSleep = 15,
    DarkMode = 16,
    TitleBarColor = 17,
    CursorConfine = 18,
    TaskbarVisibility = 19,
    CornerStyle = 20
}

enum WindowExtState
{
    Normal = 0,
    Minimized = 1,
    Maximized = 2,
    Fullscreen = 3,
    Hidden = 4
}

enum WindowExtTransparency
{
    None = 0,
    PerPixel = 1,
    ColorKey = 2
}

enum WindowExtClickThrough
{
    Off = 0,
    Whole = 1,
    OutsideRects = 2
}

enum WindowExtEdge
{
    Left = 1,
    Right = 2,
    Top = 3,
    Bottom = 4,
    TopLeft = 5,
    TopRight = 6,
    BottomLeft = 7,
    BottomRight = 8
}

enum WindowExtProgress
{
    None = 0,
    Normal = 1,
    Paused = 2,
    Error = 3,
    Indeterminate = 4
}

enum WindowExtAttention
{
    Stop = 0,
    Informational = 1,
    Critical = 2
}

enum WindowExtSleep
{
    Allow = 0,
    System = 1,
    Display = 2
}

enum WindowExtCorners
{
    Default = 0,
    Square = 1,
    Round = 2,
    RoundSmall = 3
}

enum WindowExtMod
{
    None = 0,
    Shift = 1,
    Ctrl = 2,
    Alt = 4,
    Super = 8
}

enum WindowExtStateKind
{
    StateChanged = 0,
    FocusGained = 1,
    FocusLost = 2,
    Moved = 3,
    Resized = 4,
    MonitorChanged = 5
}

enum WindowExtTrayKind
{
    Click = 0,
    DoubleClick = 1,
    RightClick = 2,
    MenuItem = 3
}

enum WindowExtMenuFlag
{
    None = 0,
    Separator = 1,
    Checked = 2,
    Disabled = 4
}

// #####################################################################
// # Constructors
// #####################################################################

/**
 * @returns {Struct.WindowExtMonitor}
 */
function WindowExtMonitor() constructor
{
    /**
     * Internally generated hash for quick validation
     * @ignore
     */
    static __uid = 2681232994;

    self.index = undefined;
    self.name = undefined;
    self.is_primary = undefined;
    self.x = undefined;
    self.y = undefined;
    self.width = undefined;
    self.height = undefined;
    self.work_x = undefined;
    self.work_y = undefined;
    self.work_width = undefined;
    self.work_height = undefined;
    self.scale = undefined;
    self.dpi = undefined;
    self.refresh_rate = undefined;

}

/**
 * @returns {Struct.WindowExtStateEvent}
 */
function WindowExtStateEvent() constructor
{
    /**
     * Internally generated hash for quick validation
     * @ignore
     */
    static __uid = 3241594603;

    self.kind = undefined;
    self.state = undefined;
    self.previous = undefined;
    self.focused = undefined;
    self.x = undefined;
    self.y = undefined;
    self.width = undefined;
    self.height = undefined;
    self.monitor = undefined;

}

/**
 * @returns {Struct.WindowExtTrayEvent}
 */
function WindowExtTrayEvent() constructor
{
    /**
     * Internally generated hash for quick validation
     * @ignore
     */
    static __uid = 1384796740;

    self.kind = undefined;
    self.item = undefined;

}

/**
 * @returns {Struct.WindowExtHotkeyEvent}
 */
function WindowExtHotkeyEvent() constructor
{
    /**
     * Internally generated hash for quick validation
     * @ignore
     */
    static __uid = 810085306;

    self.id = undefined;
    self.key = undefined;
    self.modifiers = undefined;

}

/**
 * @returns {Struct.WindowExtDropEvent}
 */
function WindowExtDropEvent() constructor
{
    /**
     * Internally generated hash for quick validation
     * @ignore
     */
    static __uid = 1024269539;

    self.files = undefined;
    self.x = undefined;
    self.y = undefined;

}

/**
 * @returns {Struct.WindowExtMonitorList}
 */
function WindowExtMonitorList() constructor
{
    /**
     * Internally generated hash for quick validation
     * @ignore
     */
    static __uid = 927128126;

    self.error = undefined;
    self.count = undefined;
    self.monitors = undefined;

}

// #####################################################################
// # Codecs
// #####################################################################

/**
 * @func __WindowExtMonitor_encode(_inst, _buffer, _offset, _where)
 * @param {Struct.WindowExtMonitor} _inst
 * @param {Id.Buffer} _buffer
 * @param {Real} _offset
 * @param {String} _where
 * @ignore
 */
function __WindowExtMonitor_encode(_inst, _buffer, _offset, _where = _GMFUNCTION_)
{
    buffer_seek(_buffer, buffer_seek_start, _offset);
    with (_inst)
    {
        // field: index, type: Int32
        if (!is_numeric(self.index)) show_error($"{_where} :: self.index expected number", true);
        buffer_write(_buffer, buffer_s32, self.index);

        // field: name, type: String
        if (!is_string(self.name)) show_error($"{_where} :: self.name expected string", true);
        buffer_write(_buffer, buffer_u32, string_byte_length(self.name));
        buffer_write(_buffer, buffer_string, self.name);

        // field: is_primary, type: Bool
        if (!is_bool(self.is_primary)) show_error($"{_where} :: self.is_primary expected bool", true);
        buffer_write(_buffer, buffer_bool, self.is_primary);

        // field: x, type: Float64
        if (!is_numeric(self.x)) show_error($"{_where} :: self.x expected number", true);
        buffer_write(_buffer, buffer_f64, self.x);

        // field: y, type: Float64
        if (!is_numeric(self.y)) show_error($"{_where} :: self.y expected number", true);
        buffer_write(_buffer, buffer_f64, self.y);

        // field: width, type: Float64
        if (!is_numeric(self.width)) show_error($"{_where} :: self.width expected number", true);
        buffer_write(_buffer, buffer_f64, self.width);

        // field: height, type: Float64
        if (!is_numeric(self.height)) show_error($"{_where} :: self.height expected number", true);
        buffer_write(_buffer, buffer_f64, self.height);

        // field: work_x, type: Float64
        if (!is_numeric(self.work_x)) show_error($"{_where} :: self.work_x expected number", true);
        buffer_write(_buffer, buffer_f64, self.work_x);

        // field: work_y, type: Float64
        if (!is_numeric(self.work_y)) show_error($"{_where} :: self.work_y expected number", true);
        buffer_write(_buffer, buffer_f64, self.work_y);

        // field: work_width, type: Float64
        if (!is_numeric(self.work_width)) show_error($"{_where} :: self.work_width expected number", true);
        buffer_write(_buffer, buffer_f64, self.work_width);

        // field: work_height, type: Float64
        if (!is_numeric(self.work_height)) show_error($"{_where} :: self.work_height expected number", true);
        buffer_write(_buffer, buffer_f64, self.work_height);

        // field: scale, type: Float64
        if (!is_numeric(self.scale)) show_error($"{_where} :: self.scale expected number", true);
        buffer_write(_buffer, buffer_f64, self.scale);

        // field: dpi, type: Float64
        if (!is_numeric(self.dpi)) show_error($"{_where} :: self.dpi expected number", true);
        buffer_write(_buffer, buffer_f64, self.dpi);

        // field: refresh_rate, type: Float64
        if (!is_numeric(self.refresh_rate)) show_error($"{_where} :: self.refresh_rate expected number", true);
        buffer_write(_buffer, buffer_f64, self.refresh_rate);

    }
}

/**
 * @func __WindowExtMonitor_decode(_buffer, _offset)
 * @param {Id.Buffer} _buffer
 * @param {Real} _offset
 * @returns {Struct.WindowExtMonitor}
 * @ignore
 */
function __WindowExtMonitor_decode(_buffer, _offset)
{
    buffer_seek(_buffer, buffer_seek_start, _offset);

    var _inst = new WindowExtMonitor();
    with (_inst)
    {
        // field: index, type: Int32
        self.index = buffer_read(_buffer, buffer_s32);

        // field: name, type: String
        buffer_read(_buffer, buffer_u32);
        self.name = buffer_read(_buffer, buffer_string);

        // field: is_primary, type: Bool
        self.is_primary = bool(buffer_read(_buffer, buffer_bool));

        // field: x, type: Float64
        self.x = buffer_read(_buffer, buffer_f64);

        // field: y, type: Float64
        self.y = buffer_read(_buffer, buffer_f64);

        // field: width, type: Float64
        self.width = buffer_read(_buffer, buffer_f64);

        // field: height, type: Float64
        self.height = buffer_read(_buffer, buffer_f64);

        // field: work_x, type: Float64
        self.work_x = buffer_read(_buffer, buffer_f64);

        // field: work_y, type: Float64
        self.work_y = buffer_read(_buffer, buffer_f64);

        // field: work_width, type: Float64
        self.work_width = buffer_read(_buffer, buffer_f64);

        // field: work_height, type: Float64
        self.work_height = buffer_read(_buffer, buffer_f64);

        // field: scale, type: Float64
        self.scale = buffer_read(_buffer, buffer_f64);

        // field: dpi, type: Float64
        self.dpi = buffer_read(_buffer, buffer_f64);

        // field: refresh_rate, type: Float64
        self.refresh_rate = buffer_read(_buffer, buffer_f64);

    }

    return _inst;
}

/**
 * @func __WindowExtStateEvent_encode(_inst, _buffer, _offset, _where)
 * @param {Struct.WindowExtStateEvent} _inst
 * @param {Id.Buffer} _buffer
 * @param {Real} _offset
 * @param {String} _where
 * @ignore
 */
function __WindowExtStateEvent_encode(_inst, _buffer, _offset, _where = _GMFUNCTION_)
{
    buffer_seek(_buffer, buffer_seek_start, _offset);
    with (_inst)
    {
        // field: kind, type: Int32
        if (!is_numeric(self.kind)) show_error($"{_where} :: self.kind expected number", true);
        buffer_write(_buffer, buffer_s32, self.kind);

        // field: state, type: Int32
        if (!is_numeric(self.state)) show_error($"{_where} :: self.state expected number", true);
        buffer_write(_buffer, buffer_s32, self.state);

        // field: previous, type: Int32
        if (!is_numeric(self.previous)) show_error($"{_where} :: self.previous expected number", true);
        buffer_write(_buffer, buffer_s32, self.previous);

        // field: focused, type: Bool
        if (!is_bool(self.focused)) show_error($"{_where} :: self.focused expected bool", true);
        buffer_write(_buffer, buffer_bool, self.focused);

        // field: x, type: Float64
        if (!is_numeric(self.x)) show_error($"{_where} :: self.x expected number", true);
        buffer_write(_buffer, buffer_f64, self.x);

        // field: y, type: Float64
        if (!is_numeric(self.y)) show_error($"{_where} :: self.y expected number", true);
        buffer_write(_buffer, buffer_f64, self.y);

        // field: width, type: Float64
        if (!is_numeric(self.width)) show_error($"{_where} :: self.width expected number", true);
        buffer_write(_buffer, buffer_f64, self.width);

        // field: height, type: Float64
        if (!is_numeric(self.height)) show_error($"{_where} :: self.height expected number", true);
        buffer_write(_buffer, buffer_f64, self.height);

        // field: monitor, type: Int32
        if (!is_numeric(self.monitor)) show_error($"{_where} :: self.monitor expected number", true);
        buffer_write(_buffer, buffer_s32, self.monitor);

    }
}

/**
 * @func __WindowExtStateEvent_decode(_buffer, _offset)
 * @param {Id.Buffer} _buffer
 * @param {Real} _offset
 * @returns {Struct.WindowExtStateEvent}
 * @ignore
 */
function __WindowExtStateEvent_decode(_buffer, _offset)
{
    buffer_seek(_buffer, buffer_seek_start, _offset);

    var _inst = new WindowExtStateEvent();
    with (_inst)
    {
        // field: kind, type: Int32
        self.kind = buffer_read(_buffer, buffer_s32);

        // field: state, type: Int32
        self.state = buffer_read(_buffer, buffer_s32);

        // field: previous, type: Int32
        self.previous = buffer_read(_buffer, buffer_s32);

        // field: focused, type: Bool
        self.focused = bool(buffer_read(_buffer, buffer_bool));

        // field: x, type: Float64
        self.x = buffer_read(_buffer, buffer_f64);

        // field: y, type: Float64
        self.y = buffer_read(_buffer, buffer_f64);

        // field: width, type: Float64
        self.width = buffer_read(_buffer, buffer_f64);

        // field: height, type: Float64
        self.height = buffer_read(_buffer, buffer_f64);

        // field: monitor, type: Int32
        self.monitor = buffer_read(_buffer, buffer_s32);

    }

    return _inst;
}

/**
 * @func __WindowExtTrayEvent_encode(_inst, _buffer, _offset, _where)
 * @param {Struct.WindowExtTrayEvent} _inst
 * @param {Id.Buffer} _buffer
 * @param {Real} _offset
 * @param {String} _where
 * @ignore
 */
function __WindowExtTrayEvent_encode(_inst, _buffer, _offset, _where = _GMFUNCTION_)
{
    buffer_seek(_buffer, buffer_seek_start, _offset);
    with (_inst)
    {
        // field: kind, type: Int32
        if (!is_numeric(self.kind)) show_error($"{_where} :: self.kind expected number", true);
        buffer_write(_buffer, buffer_s32, self.kind);

        // field: item, type: Int32
        if (!is_numeric(self.item)) show_error($"{_where} :: self.item expected number", true);
        buffer_write(_buffer, buffer_s32, self.item);

    }
}

/**
 * @func __WindowExtTrayEvent_decode(_buffer, _offset)
 * @param {Id.Buffer} _buffer
 * @param {Real} _offset
 * @returns {Struct.WindowExtTrayEvent}
 * @ignore
 */
function __WindowExtTrayEvent_decode(_buffer, _offset)
{
    buffer_seek(_buffer, buffer_seek_start, _offset);

    var _inst = new WindowExtTrayEvent();
    with (_inst)
    {
        // field: kind, type: Int32
        self.kind = buffer_read(_buffer, buffer_s32);

        // field: item, type: Int32
        self.item = buffer_read(_buffer, buffer_s32);

    }

    return _inst;
}

/**
 * @func __WindowExtHotkeyEvent_encode(_inst, _buffer, _offset, _where)
 * @param {Struct.WindowExtHotkeyEvent} _inst
 * @param {Id.Buffer} _buffer
 * @param {Real} _offset
 * @param {String} _where
 * @ignore
 */
function __WindowExtHotkeyEvent_encode(_inst, _buffer, _offset, _where = _GMFUNCTION_)
{
    buffer_seek(_buffer, buffer_seek_start, _offset);
    with (_inst)
    {
        // field: id, type: Int32
        if (!is_numeric(self.id)) show_error($"{_where} :: self.id expected number", true);
        buffer_write(_buffer, buffer_s32, self.id);

        // field: key, type: Int32
        if (!is_numeric(self.key)) show_error($"{_where} :: self.key expected number", true);
        buffer_write(_buffer, buffer_s32, self.key);

        // field: modifiers, type: Int32
        if (!is_numeric(self.modifiers)) show_error($"{_where} :: self.modifiers expected number", true);
        buffer_write(_buffer, buffer_s32, self.modifiers);

    }
}

/**
 * @func __WindowExtHotkeyEvent_decode(_buffer, _offset)
 * @param {Id.Buffer} _buffer
 * @param {Real} _offset
 * @returns {Struct.WindowExtHotkeyEvent}
 * @ignore
 */
function __WindowExtHotkeyEvent_decode(_buffer, _offset)
{
    buffer_seek(_buffer, buffer_seek_start, _offset);

    var _inst = new WindowExtHotkeyEvent();
    with (_inst)
    {
        // field: id, type: Int32
        self.id = buffer_read(_buffer, buffer_s32);

        // field: key, type: Int32
        self.key = buffer_read(_buffer, buffer_s32);

        // field: modifiers, type: Int32
        self.modifiers = buffer_read(_buffer, buffer_s32);

    }

    return _inst;
}

/**
 * @func __WindowExtDropEvent_encode(_inst, _buffer, _offset, _where)
 * @param {Struct.WindowExtDropEvent} _inst
 * @param {Id.Buffer} _buffer
 * @param {Real} _offset
 * @param {String} _where
 * @ignore
 */
function __WindowExtDropEvent_encode(_inst, _buffer, _offset, _where = _GMFUNCTION_)
{
    buffer_seek(_buffer, buffer_seek_start, _offset);
    with (_inst)
    {
        // field: files, type: String[]
        if (!is_array(self.files)) show_error($"{_where} :: self.files expected array", true);
        var __length__ = array_length(self.files);
        buffer_write(_buffer, buffer_u32, __length__);
        for (var _i = 0; _i < __length__; ++_i)
        {
            if (!is_string(self.files[_i])) show_error($"{_where} :: self.files[_i] expected string", true);
            buffer_write(_buffer, buffer_u32, string_byte_length(self.files[_i]));
            buffer_write(_buffer, buffer_string, self.files[_i]);
        }

        // field: x, type: Float64
        if (!is_numeric(self.x)) show_error($"{_where} :: self.x expected number", true);
        buffer_write(_buffer, buffer_f64, self.x);

        // field: y, type: Float64
        if (!is_numeric(self.y)) show_error($"{_where} :: self.y expected number", true);
        buffer_write(_buffer, buffer_f64, self.y);

    }
}

/**
 * @func __WindowExtDropEvent_decode(_buffer, _offset)
 * @param {Id.Buffer} _buffer
 * @param {Real} _offset
 * @returns {Struct.WindowExtDropEvent}
 * @ignore
 */
function __WindowExtDropEvent_decode(_buffer, _offset)
{
    buffer_seek(_buffer, buffer_seek_start, _offset);

    var _inst = new WindowExtDropEvent();
    with (_inst)
    {
        // field: files, type: String[]
        var __length__ = buffer_read(_buffer, buffer_u32);
        self.files = array_create(__length__);
        for (var _i = 0; _i < __length__; ++_i)
        {
            buffer_read(_buffer, buffer_u32);
            self.files[_i] = buffer_read(_buffer, buffer_string);
        }

        // field: x, type: Float64
        self.x = buffer_read(_buffer, buffer_f64);

        // field: y, type: Float64
        self.y = buffer_read(_buffer, buffer_f64);

    }

    return _inst;
}

/**
 * @func __WindowExtMonitorList_encode(_inst, _buffer, _offset, _where)
 * @param {Struct.WindowExtMonitorList} _inst
 * @param {Id.Buffer} _buffer
 * @param {Real} _offset
 * @param {String} _where
 * @ignore
 */
function __WindowExtMonitorList_encode(_inst, _buffer, _offset, _where = _GMFUNCTION_)
{
    buffer_seek(_buffer, buffer_seek_start, _offset);
    with (_inst)
    {
        // field: error, type: Int32
        if (!is_numeric(self.error)) show_error($"{_where} :: self.error expected number", true);
        buffer_write(_buffer, buffer_s32, self.error);

        // field: count, type: Int32
        if (!is_numeric(self.count)) show_error($"{_where} :: self.count expected number", true);
        buffer_write(_buffer, buffer_s32, self.count);

        // field: monitors, type: struct WindowExtMonitor[]
        if (!is_array(self.monitors)) show_error($"{_where} :: self.monitors expected array", true);
        var __length__ = array_length(self.monitors);
        buffer_write(_buffer, buffer_u32, __length__);
        for (var _i = 0; _i < __length__; ++_i)
        {
            if (self.monitors[_i].__uid != 2681232994) show_error($"{_where} :: self.monitors[_i] expected WindowExtMonitor", true);
            __WindowExtMonitor_encode(self.monitors[_i], _buffer, buffer_tell(_buffer), _where);
        }

    }
}

/**
 * @func __WindowExtMonitorList_decode(_buffer, _offset)
 * @param {Id.Buffer} _buffer
 * @param {Real} _offset
 * @returns {Struct.WindowExtMonitorList}
 * @ignore
 */
function __WindowExtMonitorList_decode(_buffer, _offset)
{
    buffer_seek(_buffer, buffer_seek_start, _offset);

    var _inst = new WindowExtMonitorList();
    with (_inst)
    {
        // field: error, type: Int32
        self.error = buffer_read(_buffer, buffer_s32);

        // field: count, type: Int32
        self.count = buffer_read(_buffer, buffer_s32);

        // field: monitors, type: struct WindowExtMonitor[]
        var __length__ = buffer_read(_buffer, buffer_u32);
        self.monitors = array_create(__length__);
        for (var _i = 0; _i < __length__; ++_i)
        {
            self.monitors[_i] = __WindowExtMonitor_decode(_buffer, buffer_tell(_buffer));
        }

    }

    return _inst;
}

// #####################################################################
// # Functions
// #####################################################################

// Skipping function window_ext_get_version (no wrapper is required)


// Skipping function window_ext_last_error_code (no wrapper is required)


// Skipping function window_ext_last_error (no wrapper is required)


// Skipping function window_ext_is_supported (no wrapper is required)


// Skipping function window_ext_set_window_handle (no wrapper is required)


// Skipping function window_ext_get_window_handle (no wrapper is required)


// Skipping function window_ext_shutdown (no wrapper is required)


// Skipping function window_ext_set_borderless (no wrapper is required)


// Skipping function window_ext_get_borderless (no wrapper is required)


// Skipping function window_ext_set_topmost (no wrapper is required)


// Skipping function window_ext_get_topmost (no wrapper is required)


// Skipping function window_ext_set_opacity (no wrapper is required)


// Skipping function window_ext_get_opacity (no wrapper is required)


// Skipping function window_ext_set_transparent (no wrapper is required)


// Skipping function window_ext_get_transparent (no wrapper is required)


// Skipping function window_ext_set_click_through (no wrapper is required)


// Skipping function window_ext_get_click_through (no wrapper is required)


// Skipping function window_ext_hit_rect_add (no wrapper is required)


// Skipping function window_ext_hit_rect_clear (no wrapper is required)


// Skipping function window_ext_set_taskbar_visible (no wrapper is required)


// Skipping function window_ext_set_dark_mode (no wrapper is required)


// Skipping function window_ext_set_title_bar_color (no wrapper is required)


// Skipping function window_ext_set_corner_style (no wrapper is required)


// Skipping function window_ext_drag_rect_add (no wrapper is required)


// Skipping function window_ext_drag_exclude_add (no wrapper is required)


// Skipping function window_ext_drag_rect_clear (no wrapper is required)


// Skipping function window_ext_set_resize_border (no wrapper is required)


// Skipping function window_ext_begin_drag (no wrapper is required)


// Skipping function window_ext_begin_resize (no wrapper is required)


// Skipping function window_ext_minimize (no wrapper is required)


// Skipping function window_ext_maximize (no wrapper is required)


// Skipping function window_ext_restore (no wrapper is required)


// Skipping function window_ext_get_state (no wrapper is required)


// Skipping function window_ext_set_visible (no wrapper is required)


// Skipping function window_ext_focus (no wrapper is required)


// Skipping function window_ext_has_focus (no wrapper is required)


/**
 * @param {Function} _callback
 * @returns {Real}
 */
function window_ext_set_on_state(_callback)
{
    var __available__ = __GMWindow_is_available();
    if (!__available__) return;

    var __dispatcher__ = __GMWindow_get_dispatcher();

    var __args_buffer__ = __ext_core_get_args_buffer();

    // param: _callback, type: Function
    if (!is_callable(_callback)) show_error($"{_GMFUNCTION_} :: _callback expected callable type", true);
    var _callback_handle = __ext_core_function_register(_callback, __dispatcher__);
    buffer_write(__args_buffer__, buffer_u64, _callback_handle);

    var __return_value__ = __window_ext_set_on_state(buffer_get_address(__args_buffer__), buffer_tell(__args_buffer__));

    return __return_value__;
}

// Skipping function window_ext_clear_on_state (no wrapper is required)


/**
 * @returns {Struct.WindowExtMonitorList}
 */
function window_ext_get_monitors()
{
    var __available__ = __GMWindow_is_available();
    if (!__available__) return;

    var __ret_buffer__ = __ext_core_get_ret_buffer();

    var __return_value__ = __window_ext_get_monitors(buffer_get_address(__ret_buffer__), buffer_get_size(__ret_buffer__));

    var __result__ = undefined;
    __result__ = __WindowExtMonitorList_decode(__ret_buffer__, buffer_tell(__ret_buffer__));
    return __result__;
}

// Skipping function window_ext_get_monitor_count (no wrapper is required)


// Skipping function window_ext_get_window_monitor (no wrapper is required)


// Skipping function window_ext_move_to_monitor (no wrapper is required)


// Skipping function window_ext_set_progress (no wrapper is required)


// Skipping function window_ext_request_attention (no wrapper is required)


/**
 * @param {String} _tooltip
 * @param {Function} _callback
 * @returns {Real}
 */
function window_ext_tray_create(_tooltip, _callback)
{
    var __available__ = __GMWindow_is_available();
    if (!__available__) return;

    var __dispatcher__ = __GMWindow_get_dispatcher();

    var __args_buffer__ = __ext_core_get_args_buffer();

    // param: _tooltip, type: String
    if (!is_string(_tooltip)) show_error($"{_GMFUNCTION_} :: _tooltip expected string", true);
    buffer_write(__args_buffer__, buffer_u32, string_byte_length(_tooltip));
    buffer_write(__args_buffer__, buffer_string, _tooltip);

    // param: _callback, type: Function
    if (!is_callable(_callback)) show_error($"{_GMFUNCTION_} :: _callback expected callable type", true);
    var _callback_handle = __ext_core_function_register(_callback, __dispatcher__);
    buffer_write(__args_buffer__, buffer_u64, _callback_handle);

    var __return_value__ = __window_ext_tray_create(buffer_get_address(__args_buffer__), buffer_tell(__args_buffer__));

    return __return_value__;
}

// Skipping function window_ext_tray_destroy (no wrapper is required)


// Skipping function window_ext_tray_exists (no wrapper is required)


// Skipping function window_ext_tray_set_tooltip (no wrapper is required)


/**
 * @param {Id.Buffer} _buffer
 * @param {Real} _width
 * @param {Real} _height
 * @param {Bool} _bgra
 * @param {Bool} _as_template
 * @returns {Real}
 */
function window_ext_tray_set_icon(_buffer, _width, _height, _bgra, _as_template)
{
    var __available__ = __GMWindow_is_available();
    if (!__available__) return;

    var __args_buffer__ = __ext_core_get_args_buffer();

    // param: _buffer, type: Buffer
    if (!buffer_exists(_buffer)) show_error($"{_GMFUNCTION_} :: _buffer expected Id.Buffer", true);
    __GMWindow_queue_buffer(buffer_get_address(_buffer), buffer_get_size(_buffer));

    // param: _width, type: Int32
    if (!is_numeric(_width)) show_error($"{_GMFUNCTION_} :: _width expected number", true);
    buffer_write(__args_buffer__, buffer_s32, _width);

    // param: _height, type: Int32
    if (!is_numeric(_height)) show_error($"{_GMFUNCTION_} :: _height expected number", true);
    buffer_write(__args_buffer__, buffer_s32, _height);

    // param: _bgra, type: Bool
    if (!is_bool(_bgra)) show_error($"{_GMFUNCTION_} :: _bgra expected bool", true);
    buffer_write(__args_buffer__, buffer_bool, _bgra);

    // param: _as_template, type: Bool
    if (!is_bool(_as_template)) show_error($"{_GMFUNCTION_} :: _as_template expected bool", true);
    buffer_write(__args_buffer__, buffer_bool, _as_template);

    var __return_value__ = __window_ext_tray_set_icon(buffer_get_address(__args_buffer__), buffer_tell(__args_buffer__));

    return __return_value__;
}

// Skipping function window_ext_tray_menu_add (no wrapper is required)


// Skipping function window_ext_tray_menu_set (no wrapper is required)


// Skipping function window_ext_tray_menu_clear (no wrapper is required)


/**
 * @param {Real} _key
 * @param {Real} _modifiers
 * @param {Function} _callback
 * @returns {Real}
 */
function window_ext_hotkey_register(_key, _modifiers, _callback)
{
    var __available__ = __GMWindow_is_available();
    if (!__available__) return;

    var __dispatcher__ = __GMWindow_get_dispatcher();

    var __args_buffer__ = __ext_core_get_args_buffer();

    // param: _key, type: Int32
    if (!is_numeric(_key)) show_error($"{_GMFUNCTION_} :: _key expected number", true);
    buffer_write(__args_buffer__, buffer_s32, _key);

    // param: _modifiers, type: Int32
    if (!is_numeric(_modifiers)) show_error($"{_GMFUNCTION_} :: _modifiers expected number", true);
    buffer_write(__args_buffer__, buffer_s32, _modifiers);

    // param: _callback, type: Function
    if (!is_callable(_callback)) show_error($"{_GMFUNCTION_} :: _callback expected callable type", true);
    var _callback_handle = __ext_core_function_register(_callback, __dispatcher__);
    buffer_write(__args_buffer__, buffer_u64, _callback_handle);

    var __return_value__ = __window_ext_hotkey_register(buffer_get_address(__args_buffer__), buffer_tell(__args_buffer__));

    return __return_value__;
}

// Skipping function window_ext_hotkey_unregister (no wrapper is required)


// Skipping function window_ext_hotkey_unregister_all (no wrapper is required)


/**
 * @param {Function} _callback
 * @returns {Real}
 */
function window_ext_drop_enable(_callback)
{
    var __available__ = __GMWindow_is_available();
    if (!__available__) return;

    var __dispatcher__ = __GMWindow_get_dispatcher();

    var __args_buffer__ = __ext_core_get_args_buffer();

    // param: _callback, type: Function
    if (!is_callable(_callback)) show_error($"{_GMFUNCTION_} :: _callback expected callable type", true);
    var _callback_handle = __ext_core_function_register(_callback, __dispatcher__);
    buffer_write(__args_buffer__, buffer_u64, _callback_handle);

    var __return_value__ = __window_ext_drop_enable(buffer_get_address(__args_buffer__), buffer_tell(__args_buffer__));

    return __return_value__;
}

// Skipping function window_ext_drop_disable (no wrapper is required)


// Skipping function window_ext_prevent_sleep (no wrapper is required)


// Skipping function window_ext_cursor_confine (no wrapper is required)


// Skipping function window_ext_cursor_release (no wrapper is required)


// Skipping function window_ext_cursor_is_confined (no wrapper is required)


/// @ignore
function __GMWindow_get_decoders()
{
    static __decoders__ = [
        __WindowExtMonitor_decode,
        __WindowExtStateEvent_decode,
        __WindowExtTrayEvent_decode,
        __WindowExtHotkeyEvent_decode,
        __WindowExtDropEvent_decode,
        __WindowExtMonitorList_decode
    ];
    return __decoders__;
}
/// @ignore
function __GMWindow_get_dispatcher()
{
    static __dispatcher__ = new __GMNativeFunctionDispatcher(__GMWindow_invocation_handler, __GMWindow_get_decoders());
    return __dispatcher__;
}
/// @ignore
function __GMWindow_is_available()
{
    static __available__ = extension_exists("GMWindow");
    return __available__;
}
// #####################################################################
// # Exports
// #####################################################################

#export WindowExtError, WindowExtFeature, WindowExtState, WindowExtTransparency, WindowExtClickThrough, WindowExtEdge, WindowExtProgress, WindowExtAttention, WindowExtSleep, WindowExtCorners, WindowExtMod, WindowExtStateKind, WindowExtTrayKind, WindowExtMenuFlag, WindowExtMonitor, WindowExtStateEvent, WindowExtTrayEvent, WindowExtHotkeyEvent, WindowExtDropEvent, WindowExtMonitorList, window_ext_set_on_state, window_ext_get_monitors, window_ext_tray_create, window_ext_tray_set_icon, window_ext_hotkey_register, window_ext_drop_enable
