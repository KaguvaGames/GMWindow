/**
 * @function_partial window_ext_get_version
 * @returns {String}
 * @function_end
 */

/**
 * @function_partial window_ext_last_error_code
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_last_error
 * @returns {String}
 * @function_end
 */

/**
 * @function_partial window_ext_is_supported
 * @param {Real} feature
 * @returns {Bool}
 * @function_end
 */

/**
 * @function_partial window_ext_set_window_handle
 * @param {Real} handle
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_get_window_handle
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_shutdown
 * @function_end
 */

/**
 * @function_partial window_ext_set_borderless
 * @param {Bool} enable
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_get_borderless
 * @returns {Bool}
 * @function_end
 */

/**
 * @function_partial window_ext_set_topmost
 * @param {Bool} enable
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_get_topmost
 * @returns {Bool}
 * @function_end
 */

/**
 * @function_partial window_ext_set_opacity
 * @param {Real} alpha
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_get_opacity
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_set_transparent
 * @param {Real} mode
 * @param {Real} colour
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_get_transparent
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_set_click_through
 * @param {Real} mode
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_get_click_through
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_hit_rect_add
 * @param {Real} x
 * @param {Real} y
 * @param {Real} width
 * @param {Real} height
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_hit_rect_clear
 * @function_end
 */

/**
 * @function_partial window_ext_set_taskbar_visible
 * @param {Bool} visible
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_set_dark_mode
 * @param {Bool} enable
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_set_title_bar_color
 * @param {Real} colour
 * @param {Real} text_colour
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_set_corner_style
 * @param {Real} style
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_drag_rect_add
 * @param {Real} x
 * @param {Real} y
 * @param {Real} width
 * @param {Real} height
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_drag_exclude_add
 * @param {Real} x
 * @param {Real} y
 * @param {Real} width
 * @param {Real} height
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_drag_rect_clear
 * @function_end
 */

/**
 * @function_partial window_ext_set_resize_border
 * @param {Real} pixels
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_begin_drag
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_begin_resize
 * @param {Real} edge
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_minimize
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_maximize
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_restore
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_get_state
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_set_visible
 * @param {Bool} visible
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_focus
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_has_focus
 * @returns {Bool}
 * @function_end
 */

/**
 * @function_partial window_ext_set_on_state
 * @param {Function} callback
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_clear_on_state
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_get_monitors
 * @returns {Struct.WindowExtMonitorList}
 * @function_end
 */

/**
 * @function_partial window_ext_get_monitor_count
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_get_window_monitor
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_move_to_monitor
 * @param {Real} index
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_set_progress
 * @param {Real} state
 * @param {Real} value
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_request_attention
 * @param {Real} kind
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_tray_create
 * @param {String} tooltip
 * @param {Function} callback
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_tray_destroy
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_tray_exists
 * @returns {Bool}
 * @function_end
 */

/**
 * @function_partial window_ext_tray_set_tooltip
 * @param {String} tooltip
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_tray_set_icon
 * @param {Buffer} buffer
 * @param {Real} width
 * @param {Real} height
 * @param {Bool} bgra
 * @param {Bool} as_template
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_tray_menu_add
 * @param {Real} id
 * @param {String} text
 * @param {Real} flags
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_tray_menu_set
 * @param {Real} id
 * @param {String} text
 * @param {Real} flags
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_tray_menu_clear
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_hotkey_register
 * @param {Real} key
 * @param {Real} modifiers
 * @param {Function} callback
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_hotkey_unregister
 * @param {Real} id
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_hotkey_unregister_all
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_drop_enable
 * @param {Function} callback
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_drop_disable
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_prevent_sleep
 * @param {Real} mode
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_cursor_confine
 * @param {Real} x
 * @param {Real} y
 * @param {Real} width
 * @param {Real} height
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_cursor_release
 * @returns {Real}
 * @function_end
 */

/**
 * @function_partial window_ext_cursor_is_confined
 * @returns {Bool}
 * @function_end
 */

/**
 * @struct_partial WindowExtMonitor
 * @member {Real} index
 * @member {String} name
 * @member {Bool} is_primary
 * @member {Real} x
 * @member {Real} y
 * @member {Real} width
 * @member {Real} height
 * @member {Real} work_x
 * @member {Real} work_y
 * @member {Real} work_width
 * @member {Real} work_height
 * @member {Real} scale
 * @member {Real} dpi
 * @member {Real} refresh_rate
 * @struct_end
 */

/**
 * @struct_partial WindowExtStateEvent
 * @member {Real} kind
 * @member {Real} state
 * @member {Real} previous
 * @member {Bool} focused
 * @member {Real} x
 * @member {Real} y
 * @member {Real} width
 * @member {Real} height
 * @member {Real} monitor
 * @struct_end
 */

/**
 * @struct_partial WindowExtTrayEvent
 * @member {Real} kind
 * @member {Real} item
 * @struct_end
 */

/**
 * @struct_partial WindowExtHotkeyEvent
 * @member {Real} id
 * @member {Real} key
 * @member {Real} modifiers
 * @struct_end
 */

/**
 * @struct_partial WindowExtDropEvent
 * @member {Array[String]} files
 * @member {Real} x
 * @member {Real} y
 * @struct_end
 */

/**
 * @struct_partial WindowExtMonitorList
 * @member {Real} error
 * @member {Real} count
 * @member {Array[Struct.WindowExtMonitor]} monitors
 * @struct_end
 */

/**
 * @enum_partial WindowExtError
 * @member Ok
 * @member NoWindow
 * @member InvalidArgument
 * @member Unsupported
 * @member InvalidId
 * @member AlreadyRegistered
 * @member Failed
 * @member NotCreated
 * @enum_end
 */

/**
 * @enum_partial WindowExtFeature
 * @member Borderless
 * @member TransparentPerPixel
 * @member TransparentColorKey
 * @member ClickThrough
 * @member Topmost
 * @member Opacity
 * @member DragRegions
 * @member BeginDrag
 * @member StateEvents
 * @member Monitors
 * @member Progress
 * @member Attention
 * @member Tray
 * @member Hotkeys
 * @member FileDrop
 * @member PreventSleep
 * @member DarkMode
 * @member TitleBarColor
 * @member CursorConfine
 * @member TaskbarVisibility
 * @member CornerStyle
 * @enum_end
 */

/**
 * @enum_partial WindowExtState
 * @member Normal
 * @member Minimized
 * @member Maximized
 * @member Fullscreen
 * @member Hidden
 * @enum_end
 */

/**
 * @enum_partial WindowExtTransparency
 * @member None
 * @member PerPixel
 * @member ColorKey
 * @enum_end
 */

/**
 * @enum_partial WindowExtClickThrough
 * @member Off
 * @member Whole
 * @member OutsideRects
 * @enum_end
 */

/**
 * @enum_partial WindowExtEdge
 * @member Left
 * @member Right
 * @member Top
 * @member Bottom
 * @member TopLeft
 * @member TopRight
 * @member BottomLeft
 * @member BottomRight
 * @enum_end
 */

/**
 * @enum_partial WindowExtProgress
 * @member None
 * @member Normal
 * @member Paused
 * @member Error
 * @member Indeterminate
 * @enum_end
 */

/**
 * @enum_partial WindowExtAttention
 * @member Stop
 * @member Informational
 * @member Critical
 * @enum_end
 */

/**
 * @enum_partial WindowExtSleep
 * @member Allow
 * @member System
 * @member Display
 * @enum_end
 */

/**
 * @enum_partial WindowExtCorners
 * @member Default
 * @member Square
 * @member Round
 * @member RoundSmall
 * @enum_end
 */

/**
 * @enum_partial WindowExtMod
 * @member None
 * @member Shift
 * @member Ctrl
 * @member Alt
 * @member Super
 * @enum_end
 */

/**
 * @enum_partial WindowExtStateKind
 * @member StateChanged
 * @member FocusGained
 * @member FocusLost
 * @member Moved
 * @member Resized
 * @member MonitorChanged
 * @enum_end
 */

/**
 * @enum_partial WindowExtTrayKind
 * @member Click
 * @member DoubleClick
 * @member RightClick
 * @member MenuItem
 * @enum_end
 */

/**
 * @enum_partial WindowExtMenuFlag
 * @member None
 * @member Separator
 * @member Checked
 * @member Disabled
 * @enum_end
 */

