# GMWindow

Desktop window control for GameMaker beyond the built-in `window_*` functions, on **Windows, macOS and Linux**, with
one GML API. Every function is prefixed **`window_ext_`** (GameMaker already owns `window_*`), every enum
`WindowExt*`.

- **Shape and look**: borderless windows that can still be moved, resized, snapped and minimised; per-pixel
  transparent windows (desktop pets, overlays) and colour-key transparency; click-through (whole window, or everywhere
  except the rects you give, so a pet stays clickable while the desktop around it works); always on top; whole-window
  opacity; dark title bar, title-bar colours and Windows 11 corners; hiding the taskbar button / Dock icon.
- **Moving and resizing borderless windows**: drag rects (with holes for your own buttons), resize borders,
  `window_ext_begin_drag()` / `window_ext_begin_resize(edge)` from any click.
- **State**: minimise / maximise / restore / hide / focus, and a callback for state, focus, move, resize and
  monitor changes.
- **Monitors**: every monitor's bounds, work area, scale, DPI, refresh rate and name; move the window to a monitor.
- **Taskbar / Dock**: progress (normal, paused, error, indeterminate) and flash / bounce for attention.
- **System tray / menu-bar icon**: tooltip, your own icon from a buffer, a menu (checked, disabled, separators),
  click / double-click / right-click / menu callbacks.
- **Global hotkeys** that work while the game is not focused.
- **Files dropped on the window**: paths and drop position through a callback (file dialogs are in GMFileManager).
- **Keeping the computer / display awake**, and **confining the cursor** to the window or a rect.

Events come back through the **callback** you pass (extgen callbacks), on the game's thread, at the start of a later
frame, in the order they happened. Every function that does something returns a `WindowExtError` (Ok = 0, failures
< 0); `window_ext_last_error()` says what went wrong in words. `window_ext_is_supported(WindowExtFeature.X)` tells in
advance what this platform can do; a call to something it cannot do returns `Unsupported` and changes nothing.

## When to use it

**A good choice for:**

- Desktop pets and overlays: see-through windows, clicks that go through them, and always on top.
- Tray icons, shortcuts that work while the game is in the background, and files dropped on the window.
- Borderless windows that the player can still move and resize.

**Better with something else:**

- Only full screen or a window without a border: window_set_fullscreen and window_set_showborder are built in.
- See-through windows on Linux: GameMaker's window can't do it there, so use Windows or a Mac.
- Open and save windows for files: GMFileManager has those, and this extension doesn't.

## Status (2026-12-12)

| Platform | Built | Autotest |
|---|---|---|
| Windows x64 (Windows 10 test PC) | yes (VS 2022, /W4, no warnings) | **170 pass, 0 fail, 1 skipped** (one monitor), including the helper's checks of what a person sees and does: pixels through the per-pixel transparent and colour-keyed window, clicks through it (whole window and outside the hit rects), `begin_drag` moving the window with the mouse, the global hotkey pressed, the tray icon clicked and its menu used |
| macOS universal (arm64 + x86_64, 11.0+) | yes (no warnings) | **150 pass, 0 fail, 7 skipped**: the skipped ones need a helper that sees the screen and moves the mouse (macOS refuses screen capture over SSH), a second monitor, and the minimise round trip (the Mac runner stops while minimised) |
| Linux x64, X11 desktop (Ubuntu 24.04, GNOME 46) | yes (clang, Ubuntu 22.04, glibc 2.34; no warnings) | **160 pass, 0 fail, 2 skipped** (per-pixel transparency, one monitor), including the helper's checks from outside the game: opacity on screen, clicks through the window, `begin_drag` and `begin_resize`, the hotkey with another window focused, two files dropped from another program, the mouse held in and let go, GNOME holding sleep off |
| Linux x64, Wayland desktop (GNOME 46, the game runs through XWayland) | same library | **one monitor: 145 pass, 0 fail, 4 skipped; two monitors: 149 pass, 0 fail, 3 skipped** (no desktop service for keep-awake in the nested session, per-pixel transparency, one monitor) |

Not verified by any test yet (see the human checklist below): Windows 11-only features (title-bar colour, corner
style: the test PC is Windows 10, where they correctly return Unsupported), dropped files on Windows and macOS (no
automated drag source), drag rects and resize borders with a real mouse, cursor confinement with a real mouse, every
macOS on-screen effect (transparency, click-through, Dock progress / bounce, menu-bar icon, hotkeys pressed), what
attention looks like on Linux, and Linux desktops other than GNOME (KDE, Xfce, Sway...). The Wayland session was one
nested in a window; a full login session and real second monitors were not tried.

"Autotest" is the demo's own test page (`rm_gw_tests`): every function, error paths included, and what the OS reports
back (state, events, monitors, opacity, topmost...).

### Human checklist

Run the demo and check by eye: desktop pet (transparent, drag it, clicks beside it reach the desktop), tray icon +
menu, Ctrl+Shift+G hides / shows while another app has focus, Dock / taskbar progress and bounce / flash, drop files
from Explorer / Finder, custom title bar (drag, resize from the edges), cursor confinement, dark title bar, and on
Windows 11 the title colour and corners.

## Quick start

```gml
// A desktop pet: transparent, borderless, on top, clicks go through except on the pet
window_ext_set_transparent(WindowExtTransparency.PerPixel, 0);
window_ext_set_topmost(true);
window_ext_set_taskbar_visible(false);
window_ext_set_click_through(WindowExtClickThrough.OutsideRects);

// Draw event: clear with alpha 0, then draw the pet (see "Transparency" below for the blend mode)
draw_clear_alpha(c_black, 0);
gpu_set_blendmode_ext_sepalpha(bm_src_alpha, bm_inv_src_alpha, bm_one, bm_inv_src_alpha);
draw_sprite(spr_pet, 0, x, y);
gpu_set_blendmode(bm_normal);

// Step event: the pet's rect takes the mouse (window coordinates), dragging it moves the window
window_ext_hit_rect_clear();
window_ext_hit_rect_add(x - 64, y - 64, 128, 128);
if (mouse_check_button_pressed(mb_left)) window_ext_begin_drag();

// Tray icon with a menu
window_ext_tray_create("My pet", function(_e)
{
    if (_e.kind == WindowExtTrayKind.MenuItem && _e.item == 1) game_end();
});
window_ext_tray_menu_add(1, "Quit", WindowExtMenuFlag.None);

// A global hotkey
window_ext_hotkey_register(ord("P"), WindowExtMod.Ctrl | WindowExtMod.Shift, function(_e) { paused = !paused; });

// Files dropped on the window
window_ext_drop_enable(function(_e)
{
    for (var _i = 0; _i < array_length(_e.files); _i++) show_debug_message("dropped " + _e.files[_i]);
});

// Monitors
var _l = window_ext_get_monitors();
for (var _i = 0; _i < _l.count; _i++)
{
    var _m = _l.monitors[_i];
    show_debug_message(_m.name + " " + string(_m.width) + "x" + string(_m.height) + " @" + string(_m.refresh_rate) + " Hz, scale " + string(_m.scale));
}
window_ext_move_to_monitor(1);
```

## Transparency: what to draw

With `WindowExtTransparency.PerPixel` the window shows the desktop wherever the **application surface's alpha** is
below 1. Two things decide that alpha:

1. **Clear with alpha 0** every frame: `draw_clear_alpha(c_black, 0)` in a Draw event (or turn the room's background
   colour off and clear yourself). Anything not drawn stays see-through.
2. **Use a blend mode that keeps alpha right.** GameMaker's default blend (`bm_normal`) also multiplies the
   destination alpha by the source alpha, so a half-transparent sprite edge over alpha 0 ends up more transparent
   than it should, and a shadow can punch holes. Draw with
   `gpu_set_blendmode_ext_sepalpha(bm_src_alpha, bm_inv_src_alpha, bm_one, bm_inv_src_alpha)`: colour blends as usual,
   alpha adds up the way the compositor expects. The demo's `gw_alpha_blend_begin()` / `gw_alpha_blend_end()` do this.

The GUI layer (Draw GUI) is drawn on top of the application surface into the same window, so it follows the same rule.

**Windows needs GameMaker's BitBlt swap chain** for both transparency modes: in Game Options > Windows > Graphics,
tick *"Use DXGI_SWAP_EFFECT_DISCARD"* (`"option_windows_d3dswapeffectdiscard":true` in `options_windows.yy`; the demo
has it). With GameMaker's default flip-model swap chain DWM shows the window opaque (per-pixel: black where it should
be see-through) and a colour-keyed window shows nothing of the game. GMWindow cannot see which swap chain the runner
made, so `window_ext_set_transparent` still returns Ok: check the option if your window stays black. (The option also
turns off tearing / uncapped frame rates, which the runner logs at start.)

`WindowExtTransparency.ColorKey` (Windows only) is simpler: every pixel of exactly the colour you give is invisible and
lets clicks through, everything else is opaque. No alpha, no blend mode; edges are hard.

## Platform notes

| | Windows | macOS | Linux (X11) |
|---|---|---|---|
| Borderless (movable, resizable) | yes | yes | yes (Motif hints) |
| Per-pixel transparency | yes (DWM; needs the BitBlt swap chain, see above) | yes | no: GameMaker's window has no alpha channel |
| Colour key | yes (BitBlt swap chain) | no | no |
| Click-through, whole / outside rects | yes | yes | yes (XShape input region) |
| Topmost, opacity | yes | yes | yes (EWMH) |
| Drag rects, resize border | yes | yes | no (use `window_ext_begin_drag`) |
| begin_drag / begin_resize | yes | yes | yes |
| State events | yes | yes | yes |
| Monitors | yes | yes | yes (XRandR) |
| Taskbar / Dock progress | yes | yes (Dock tile) | no |
| Attention | flash | bounce | urgent hint |
| Tray / menu-bar icon | yes | yes | no |
| Global hotkeys | yes | yes (Carbon, no permission needed) | yes (XGrabKey); not on Wayland |
| Dropped files | yes | yes | yes (XDND) |
| Prevent sleep | yes | yes (IOPMAssertion) | yes (asks the desktop over D-Bus, plus XScreenSaver) |
| Dark mode / title colour / corners | yes / Win 11 / Win 11 | yes / bar only / no | only where the window manager allows it (not GNOME 43+ or KDE) / no / no |
| Cursor confinement | yes | yes | yes (XFixes barriers); not on Wayland |
| Hide taskbar button | yes | yes (whole app: Dock icon and menu bar) | yes (skip-taskbar) |

- **Wayland**: GameMaker's Linux runner is an X11 program, so on a Wayland desktop it runs through XWayland and GMWindow
  talks X11 too. `window_ext_get_version()` then says `linux-xwayland`. **Global hotkeys and cursor
  confinement don't work there** (only the compositor sees keys pressed in other programs, and only it can hold the
  mouse): `window_ext_is_supported` says false and the calls return `Unsupported` with the reason. Everything else in
  the table works on GNOME's Wayland session; other compositors may refuse window positions or always on top.
- **Linux, after `window_ext_set_borderless` and `window_ext_set_visible`**: GNOME moves or grows the window when its
  title bar goes or comes back. GMWindow puts the game area back where it was within a moment; a `window_set_size` or
  `window_set_position` of your own right after the call wins.
- **Linux, keeping awake**: GNOME, KDE and others ignore X11's screensaver calls, so GMWindow asks the desktop's own
  service. `WindowExtSleep.System` returns `Unsupported` where no such service runs.
- **Coordinates**: window-relative values use the same units as `window_mouse_get_x/y` (pixels on Windows and Linux,
  points on macOS). Monitor bounds are desktop coordinates, y down; on Windows and
  macOS the origin is the primary monitor's top-left, on Linux the top-left of the whole desktop.
- **The window**: GMWindow finds the game's window by itself; `window_ext_set_window_handle(int64(window_handle()))`
  sets it explicitly.
- **Clean-up**: `window_ext_shutdown()` undoes everything (style, transparency, tray, hotkeys, sleep, cursor) and also
  runs by itself when the game ends.
- **macOS runner and hidden / minimised windows**: GameMaker's Mac runner draws no frames (so runs no Step events and
  delivers no callbacks) while its window is minimised or ordered out. `window_ext_set_visible(false)` therefore hides
  the window by making it fully transparent and click-through instead: the game keeps running, tray and hotkey
  callbacks keep arriving, and `window_ext_get_state()` says Hidden. A *minimised* game is paused until the player
  restores it from the Dock (a tray "Show" item can't work then); use hiding, not minimising, for tray apps.
- **Windows tray icons**: Windows may put a new icon in the hidden overflow area (the ^ arrow) until the player pins
  it; that is the shell's choice.
- Off desktop (HTML5, mobile, consoles) the extension is not loaded and calls do nothing.

## Demo

`source/GMWindow_gml/GMWindow.yyp`. The menu leads to:

- **Desktop pet**: the window becomes a small transparent, borderless, topmost square in the corner of the work area
  with an animated pet that walks along the bottom of the screen; drag it with the left button, clicks beside it reach
  the desktop; right-click it (or Esc) to go back.
- **Tray & hotkeys**: tray icon with a menu (checked / disabled items), tooltip, a drawn icon, global hotkeys,
  progress and attention.
- **Monitors & state**: every monitor drawn to scale with its numbers, move-to-monitor buttons, minimise / maximise /
  restore / hide, the live state event log, a custom title bar for a borderless window (drag rect + resize border),
  cursor confinement, keep awake.
- **Drop files**: drop files or folders on the window to list their paths.
- **Autotest**: every non-interactive check (below).

## Autotest

`rm_gw_tests` runs every function, error paths included, and checks what the OS reports back (state, events,
monitors, opacity...). On Windows a small helper (`tools/windows/gw_probe_helper.ps1`) runs beside the game and does
what a person would: it puts a green backdrop behind the game and **reads the screen** through the transparent
window, **clicks** through and onto it, presses the **global hotkey**, clicks the **tray icon** and picks from its
**menu**, and **drags** the window with `window_ext_begin_drag`. On Linux `tools/linux/gw_probe_helper.py` does the
same, and also drops two files on the window from another program, pushes the mouse against the confined area, asks
GNOME whether sleep is held off, and photographs the whole desktop while the demo shows its pages. Without a helper
(macOS, a person running the demo) those checks are reported as SKIP.

- Windows PC: `bash tools/push_windows.sh`, then on the PC
  `powershell -ExecutionPolicy Bypass -File C:\gmx\gmwindow\GMWindow\tools\windows\gw_task.ps1` (runs in the
  logged-in desktop session as a scheduled task: builds the DLL with CMake, the game with Igor, runs it with the
  helper, prints the log; `-NoHelper` leaves the helper out).
- Mac: `bash tools/push_mac.sh`, then `bash tools/mac/gw_run_mac.sh` in the copy on the Mac (builds the universal dylib and
  the game, runs it with `-autotest`).
- Linux, on an X11 desktop: `tools/push_linux.sh` (copies the source to the build machine, builds the library there and
  brings it back), compile the game with Igor, then `tools/linux/gw_run_linux.sh` on the Linux machine.
- Linux, on Wayland: `tools/linux/gw_run_xwayland.sh [WxH] [monitors]` opens a GNOME Wayland session inside a window of
  the X11 desktop and runs the same test in it through XWayland. Its settings stay in memory; nothing outlives the run.
- The game writes `gmwindow_autotest_log.txt` and screenshots `gmwindow_autotest_*.png` to its save folder, then
  visits every demo page for a screenshot and quits.

## Building the native library

extgen (`source/GMWindow_gml/extensions/GMWindow/source/spec.gmidl`) generates the GML API, the wire glue and the
CMake project; our code is `src/` only. Regenerate with `tools/extgen.sh` (runs extgen on the Mac and copies the
result back).

- Windows: CMake preset `win-x64-release` (VS 2022). Links user32, gdi32, shell32, ole32, dwmapi.
- macOS: preset `macos-release`, universal arm64 + x86_64, macOS 11+. Links AppKit, Carbon, IOKit, QuartzCore.
- Linux: preset `linux-clang-x64-release` (`tools/linux/gw_build_linux.sh`). Needs `libx11-dev libxext-dev libxrandr-dev libxfixes-dev libxcb1-dev`; libXss and libdbus-1 are
  loaded at run time if present. Build on Ubuntu 22.04 (the library then needs glibc 2.34, so it runs on 22.04 and later).

## Support

GMWindow is free, also in games that you sell (see the licence). If it helps your game, you can support Kaguva Games
on Ko-fi: https://ko-fi.com/kaguva. Tips pay for new extensions and test devices. They are never required.

## Licence

GMWindow: free to use, also in games you sell. Your game's credits must say "Uses GMWindow by Kaguva Games". See [LICENSE](LICENSE).
