/// Leave nothing behind
if (window_ext_tray_exists()) window_ext_tray_destroy();
window_ext_hotkey_unregister_all();
window_ext_set_progress(WindowExtProgress.None, 0);
window_ext_request_attention(WindowExtAttention.Stop);
window_ext_prevent_sleep(WindowExtSleep.Allow);
if (!taskbar_visible) window_ext_set_taskbar_visible(true);
window_ext_set_visible(true);
