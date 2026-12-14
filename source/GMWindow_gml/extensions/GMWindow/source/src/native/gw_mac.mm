// GMWindow macOS backend (AppKit, Carbon hot keys, IOKit power assertions).
//
// Every AppKit call runs on the main thread (on_main: directly when the game already calls from there, else
// dispatch_sync). A 60 Hz timer on the main queue does the work that needs polling: click-through outside rects,
// window_ext_begin_drag / begin_resize (the window follows the mouse, so the game keeps running) and cursor
// confinement. Drag regions and resize borders use a local mouse-down monitor. Borderless windows get a tiny runtime
// subclass so they can still take the keyboard; dropped files a runtime subclass of the content view.
#include "gw_common.h"

#import <AppKit/AppKit.h>
#import <Carbon/Carbon.h>
#import <IOKit/pwr_mgt/IOPMLib.h>
#import <QuartzCore/QuartzCore.h>
#import <OpenGL/OpenGL.h>
#include <objc/runtime.h>

#include <algorithm>
#include <cmath>
#include <cstring>

using namespace gm_structs;
using namespace gm_enums;

#pragma clang diagnostic ignored "-Wdeprecated-declarations"  // NSOpenGLView / NSOpenGLContext (GameMaker's GL view)

namespace gw
{
namespace
{
// An Objective-C exception must never leave a block: it would unwind through GameMaker's frame. It becomes the
// call's error instead (done() reports it).
std::string g_exception;

template <class F>
void on_main(F&& f)
{
    auto guarded = [&] {
        @try
        {
            f();
        }
        @catch (NSException* e)
        {
            g_exception = std::string(e.name.UTF8String ? e.name.UTF8String : "NSException") + ": " +
                          (e.reason.UTF8String ? e.reason.UTF8String : "");
            NSLog(@"GMWindow: %@: %@", e.name, e.reason);
        }
    };
    if ([NSThread isMainThread])
        guarded();
    else
        dispatch_sync(dispatch_get_main_queue(), ^{ guarded(); });
}

// The result of a call that ran on_main: Ok, or Failed with the exception it caught
std::int32_t done()
{
    if (g_exception.empty()) return ok();
    std::string m = g_exception;
    g_exception.clear();
    return fail(Err::Failed, m);
}

__weak NSWindow* g_win = nil;
NSWindow* g_forced = nil;  // strong: from window_ext_set_window_handle

bool g_borderless = false;
NSWindowStyleMask g_saved_mask = 0;
bool g_saved_shadow = true;
int g_transparent = 0;
NSColor* g_saved_bg = nil;
bool g_saved_opaque = true;
bool g_topmost = false;
bool g_state_events = false;
bool g_drop = false;
bool g_ignoring = false;
// window_ext_set_visible(false): GameMaker's Mac runner draws no frames (so no callbacks either) while its window is
// ordered out, so a hidden window stays on screen at alpha 0 and lets every click through.
bool g_soft_hidden = false;
double g_hidden_alpha = 1;

// follow-the-mouse drag / resize (window_ext_begin_drag / begin_resize)
int g_follow = 0;  // 0 none, -1 drag, 1..8 WindowExtEdge
NSPoint g_follow_start_mouse{};
NSRect g_follow_start_frame{};

dispatch_source_t g_timer = nullptr;
id g_mouse_monitor = nil;
NSMutableArray* g_observers = nil;

int g_last_state = 0;
bool g_last_focus = false;
int g_last_monitor = -1;

// ---------------------------------------------------------------------------------------------------------------------
// Coordinates: AppKit's screen space is bottom-left based; GMWindow reports top-left based desktop coordinates
// ---------------------------------------------------------------------------------------------------------------------

CGFloat primary_height()
{
    NSArray<NSScreen*>* s = [NSScreen screens];
    return s.count ? s[0].frame.size.height : 0;
}

NSRect flip(NSRect r)  // AppKit screen rect <-> top-left desktop rect (its own inverse)
{
    r.origin.y = primary_height() - (r.origin.y + r.size.height);
    return r;
}

// window-relative (top-left of the content, points) -> AppKit screen point
NSPoint content_to_screen(NSWindow* w, double x, double y)
{
    NSRect c = [w contentRectForFrameRect:w.frame];
    return NSMakePoint(c.origin.x + x, c.origin.y + c.size.height - y);
}

NSPoint mouse_in_content(NSWindow* w)
{
    NSPoint m = [NSEvent mouseLocation];
    NSRect c = [w contentRectForFrameRect:w.frame];
    return NSMakePoint(m.x - c.origin.x, c.origin.y + c.size.height - m.y);
}

int screen_index(NSScreen* s)
{
    NSArray<NSScreen*>* all = [NSScreen screens];
    for (NSUInteger i = 0; i < all.count; i++)
        if (all[i] == s) return (int)i;
    return -1;
}

int state_now(NSWindow* w)
{
    if (w.miniaturized) return (int)WindowExtState::Minimized;
    if (!w.visible || g_soft_hidden) return (int)WindowExtState::Hidden;
    if (w.styleMask & NSWindowStyleMaskFullScreen) return (int)WindowExtState::Fullscreen;
    if (w.screen && NSEqualRects(w.frame, w.screen.frame)) return (int)WindowExtState::Fullscreen;
    if (w.zoomed) return (int)WindowExtState::Maximized;
    return (int)WindowExtState::Normal;
}

void soft_unhide(NSWindow* w)
{
    if (!g_soft_hidden || !w) return;
    g_soft_hidden = false;
    w.alphaValue = g_hidden_alpha;
    w.ignoresMouseEvents = g_ignoring;
}

// ---------------------------------------------------------------------------------------------------------------------
// Methods GameMaker's window and view need for borderless windows and dropped files
// ---------------------------------------------------------------------------------------------------------------------
// They are added to the object's own class ([obj class]: GameMaker's GMWindow / YYGLView), never by swapping the
// instance's class with object_setClass: AppKit observes the window with KVO, which swaps the class itself, and a
// second swap breaks it (NSRangeException "Cannot remove an observer ... _titlebarBackdropGroupName" when the style
// changes). class_addMethod only adds what the class does not implement itself.

BOOL yes_imp(id, SEL) { return YES; }

// The class to add methods to: the object's public class, unless that is AppKit's own (then every window / view of
// the app would change, and the caller falls back to doing without).
Class own_class(id obj, Class appkit_base)
{
    Class c = [obj class];
    if (c == appkit_base || [NSStringFromClass(c) hasPrefix:@"NS"]) return nil;
    return c;
}

// A borderless NSWindow refuses key / main status unless its class says otherwise (GameMaker's GMWindow does)
void make_window_keyable(NSWindow* w)
{
    Class c = own_class(w, NSWindow.class);
    if (!c) return;
    class_addMethod(c, @selector(canBecomeKeyWindow), (IMP)yes_imp, "c@:");
    class_addMethod(c, @selector(canBecomeMainWindow), (IMP)yes_imp, "c@:");
}

NSDragOperation drag_entered_imp(id, SEL, id<NSDraggingInfo> info)
{
    if (!g_drop) return NSDragOperationNone;
    return [info.draggingPasteboard canReadObjectForClasses:@[ NSURL.class ] options:@{NSPasteboardURLReadingFileURLsOnlyKey : @YES}]
               ? NSDragOperationCopy
               : NSDragOperationNone;
}

BOOL perform_drag_imp(id self_, SEL, id<NSDraggingInfo> info)
{
    if (!g_drop) return NO;
    NSArray<NSURL*>* urls = [info.draggingPasteboard readObjectsForClasses:@[ NSURL.class ]
                                                                   options:@{NSPasteboardURLReadingFileURLsOnlyKey : @YES}];
    std::vector<std::string> files;
    for (NSURL* u in urls)
        if (u.fileURL && u.path) files.push_back(slashes(u.path.UTF8String));
    NSView* v = (NSView*)self_;
    NSPoint p = [v convertPoint:info.draggingLocation fromView:nil];
    double y = v.flipped ? p.y : v.bounds.size.height - p.y;
    emit_drop(files, p.x, y);
    return files.empty() ? NO : YES;
}

BOOL prepare_drag_imp(id, SEL, id<NSDraggingInfo>) { return g_drop ? YES : NO; }

// GameMaker's own view (YYGLView) in the window: the content view itself or one of its subviews
NSView* game_view(NSView* v, int depth = 0)
{
    if (!v || depth > 4) return nil;
    if (own_class(v, NSView.class)) return v;
    for (NSView* sub in v.subviews)
        if (NSView* g = game_view(sub, depth + 1)) return g;
    return nil;
}

NSView* g_drop_view = nil;

bool make_view_drop_target(NSView* content)
{
    NSView* v = game_view(content);
    Class c = v ? own_class(v, NSView.class) : nil;
    if (!c) return false;
    g_drop_view = v;
    class_addMethod(c, @selector(draggingEntered:), (IMP)drag_entered_imp, "Q@:@");
    class_addMethod(c, @selector(draggingUpdated:), (IMP)drag_entered_imp, "Q@:@");
    class_addMethod(c, @selector(prepareForDragOperation:), (IMP)prepare_drag_imp, "c@:@");
    class_addMethod(c, @selector(performDragOperation:), (IMP)perform_drag_imp, "c@:@");
    [v registerForDraggedTypes:@[ NSPasteboardTypeFileURL ]];
    return true;
}

// ---------------------------------------------------------------------------------------------------------------------
// Transparency: the window, its views' layers and GameMaker's GL / Metal surface
// ---------------------------------------------------------------------------------------------------------------------

void set_surface_opaque(NSView* v, bool opaque)
{
    if (!v) return;
    if ([v isKindOfClass:NSOpenGLView.class])
    {
        GLint o = opaque ? 1 : 0;
        [[(NSOpenGLView*)v openGLContext] setValues:&o forParameter:NSOpenGLContextParameterSurfaceOpacity];
    }
    if (v.layer)
    {
        v.layer.opaque = opaque;
        if (!opaque) v.layer.backgroundColor = CGColorGetConstantColor(kCGColorClear);
        for (CALayer* l in v.layer.sublayers) l.opaque = opaque;
    }
    for (NSView* sub in v.subviews) set_surface_opaque(sub, opaque);
}

void set_gl_context_opaque(NSWindow* w, bool opaque)
{
    NSOpenGLContext* ctx = [NSOpenGLContext currentContext];
    if (ctx && ctx.view && ctx.view.window == w)
    {
        GLint o = opaque ? 1 : 0;
        [ctx setValues:&o forParameter:NSOpenGLContextParameterSurfaceOpacity];
    }
}

// ---------------------------------------------------------------------------------------------------------------------
// Events
// ---------------------------------------------------------------------------------------------------------------------

void send_state(NSWindow* w, int kind)
{
    WindowExtStateEvent ev{};
    ev.kind = kind;
    ev.state = state_now(w);
    ev.previous = g_last_state;
    ev.focused = w.keyWindow;
    NSRect fr = flip(w.frame);
    NSRect c = [w contentRectForFrameRect:w.frame];
    ev.x = fr.origin.x;
    ev.y = fr.origin.y;
    ev.width = c.size.width;
    ev.height = c.size.height;
    ev.monitor = screen_index(w.screen);
    emit_state(ev);
}

void check_state(NSWindow* w, int hint)  // hint: a WindowExtStateKind to send, or -1
{
    if (!g_state_events || !w) return;
    const int s = state_now(w);
    if (s != g_last_state) send_state(w, (int)WindowExtStateKind::StateChanged);
    g_last_state = s;
    const bool f = w.keyWindow;
    if (f != g_last_focus) send_state(w, f ? (int)WindowExtStateKind::FocusGained : (int)WindowExtStateKind::FocusLost);
    g_last_focus = f;
    if (hint == (int)WindowExtStateKind::Moved || hint == (int)WindowExtStateKind::Resized) send_state(w, hint);
    const int mon = screen_index(w.screen);
    if (mon != g_last_monitor && mon >= 0)
    {
        if (g_last_monitor >= 0 || hint == (int)WindowExtStateKind::MonitorChanged) send_state(w, (int)WindowExtStateKind::MonitorChanged);
        g_last_monitor = mon;
    }
}

void reset_tracking(NSWindow* w)
{
    g_last_state = state_now(w);
    g_last_focus = w.keyWindow;
    g_last_monitor = screen_index(w.screen);
}

void add_observers(NSWindow* w)
{
    if (g_observers) return;
    g_observers = [NSMutableArray array];
    NSNotificationCenter* nc = [NSNotificationCenter defaultCenter];
    struct
    {
        NSNotificationName name;
        int hint;
    } list[] = {
        {NSWindowDidMiniaturizeNotification, -1},
        {NSWindowDidDeminiaturizeNotification, -1},
        {NSWindowDidBecomeKeyNotification, -1},
        {NSWindowDidResignKeyNotification, -1},
        {NSWindowDidMoveNotification, (int)WindowExtStateKind::Moved},
        {NSWindowDidEndLiveResizeNotification, (int)WindowExtStateKind::Resized},
        {NSWindowDidEnterFullScreenNotification, -1},
        {NSWindowDidExitFullScreenNotification, -1},
        {NSWindowDidChangeScreenNotification, (int)WindowExtStateKind::MonitorChanged},
        {NSWindowDidChangeOcclusionStateNotification, -1},
    };
    __weak NSWindow* weak = w;
    for (auto& e : list)
    {
        int hint = e.hint;
        id o = [nc addObserverForName:e.name object:w queue:nil usingBlock:^(NSNotification*) {
          NSWindow* s = weak;
          // a live resize sends DidResize repeatedly: only its end counts (DidEndLiveResize)
          check_state(s, hint);
        }];
        [g_observers addObject:o];
    }
    id o = [nc addObserverForName:NSWindowDidResizeNotification object:w queue:nil usingBlock:^(NSNotification*) {
      NSWindow* s = weak;
      if (s && !s.inLiveResize) check_state(s, (int)WindowExtStateKind::Resized);
    }];
    [g_observers addObject:o];
    o = [nc addObserverForName:NSApplicationDidChangeScreenParametersNotification object:nil queue:nil usingBlock:^(NSNotification*) {
      NSWindow* s = weak;
      if (s && g_state_events) send_state(s, (int)WindowExtStateKind::MonitorChanged);
    }];
    [g_observers addObject:o];
}

void remove_observers()
{
    if (!g_observers) return;
    for (id o in g_observers) [[NSNotificationCenter defaultCenter] removeObserver:o];
    g_observers = nil;
}

// ---------------------------------------------------------------------------------------------------------------------
// The 60 Hz timer and the mouse-down monitor
// ---------------------------------------------------------------------------------------------------------------------

void timer_tick()
{
    NSWindow* w = g_win;
    if (!w) return;
    const bool left_down = ([NSEvent pressedMouseButtons] & 1) != 0;
    if (st().click_mode == (int)WindowExtClickThrough::OutsideRects)
    {
        NSPoint p = mouse_in_content(w);
        bool ignore = !in_hit_rect(p.x, p.y);
        if (ignore && left_down && !g_ignoring) ignore = false;  // keep a drag that left the rect going
        if (ignore != g_ignoring)
        {
            g_ignoring = ignore;
            w.ignoresMouseEvents = ignore || g_soft_hidden;
        }
    }
    if (g_follow != 0)
    {
        if (!left_down)
            g_follow = 0;
        else
        {
            NSPoint m = [NSEvent mouseLocation];
            const double dx = m.x - g_follow_start_mouse.x, dy = m.y - g_follow_start_mouse.y;
            NSRect f = g_follow_start_frame;
            if (g_follow == -1)
                [w setFrameOrigin:NSMakePoint(f.origin.x + dx, f.origin.y + dy)];
            else
            {
                const int e = g_follow;  // AppKit y is up: "Top" moves the top edge = origin.y + height
                const bool l = e == 1 || e == 5 || e == 7, r = e == 2 || e == 6 || e == 8;
                const bool t = e == 3 || e == 5 || e == 6, b = e == 4 || e == 7 || e == 8;
                NSSize mn = w.minSize;
                double minw = std::max(64.0, (double)mn.width), minh = std::max(64.0, (double)mn.height);
                if (r) f.size.width = std::max(minw, f.size.width + dx);
                if (l)
                {
                    double nw = std::max(minw, f.size.width - dx);
                    f.origin.x += f.size.width - nw;
                    f.size.width = nw;
                }
                if (t) f.size.height = std::max(minh, f.size.height + dy);
                if (b)
                {
                    double nh = std::max(minh, f.size.height - dy);
                    f.origin.y += f.size.height - nh;
                    f.size.height = nh;
                }
                [w setFrame:f display:YES];
            }
        }
    }
    bool confined;
    Rect r;
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        confined = st().cursor_confined;
        r = st().cursor_rect;
    }
    if (confined && NSApp.active && w.keyWindow && !w.miniaturized)
    {
        NSRect c = [w contentRectForFrameRect:w.frame];
        double x0 = 0, y0 = 0, x1 = c.size.width, y1 = c.size.height;
        if (r.w > 0 && r.h > 0)
        {
            x0 = r.x;
            y0 = r.y;
            x1 = r.x + r.w;
            y1 = r.y + r.h;
        }
        NSPoint p = mouse_in_content(w);
        double cx = std::min(std::max(p.x, x0), x1 - 1), cy = std::min(std::max(p.y, y0), y1 - 1);
        if (cx != p.x || cy != p.y)
        {
            NSPoint sp = content_to_screen(w, cx, cy);  // AppKit -> CoreGraphics global (top-left) for the warp
            CGWarpMouseCursorPosition(CGPointMake(sp.x, primary_height() - sp.y));
            CGAssociateMouseAndMouseCursorPosition(true);
        }
    }
}

void ensure_timer()
{
    if (g_timer) return;
    g_timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(g_timer, dispatch_time(DISPATCH_TIME_NOW, 0), NSEC_PER_SEC / 60, NSEC_PER_MSEC);
    dispatch_source_set_event_handler(g_timer, ^{ timer_tick(); });
    dispatch_resume(g_timer);
}

void ensure_mouse_monitor()
{
    if (g_mouse_monitor) return;
    g_mouse_monitor = [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskLeftMouseDown handler:^NSEvent*(NSEvent* e) {
      NSWindow* w = g_win;
      if (!w || e.window != w) return e;
      NSPoint p = mouse_in_content(w);
      NSRect c = [w contentRectForFrameRect:w.frame];
      int border;
      {
          std::lock_guard<std::recursive_mutex> lk(st().m);
          border = st().resize_border;
      }
      if (g_borderless && border > 0 && !w.zoomed)
      {
          const bool l = p.x < border, r = p.x >= c.size.width - border, t = p.y < border, b = p.y >= c.size.height - border;
          int edge = 0;
          if (t && l) edge = 5;
          else if (t && r) edge = 6;
          else if (b && l) edge = 7;
          else if (b && r) edge = 8;
          else if (l) edge = 1;
          else if (r) edge = 2;
          else if (t) edge = 3;
          else if (b) edge = 4;
          if (edge)
          {
              g_follow = edge;
              g_follow_start_mouse = [NSEvent mouseLocation];
              g_follow_start_frame = w.frame;
              ensure_timer();
              return nil;
          }
      }
      if (in_drag_rect(p.x, p.y))
      {
          if (e.clickCount == 2)
              [w zoom:nil];
          else
              [w performWindowDragWithEvent:e];
          return nil;  // like a title bar: the game does not see this click
      }
      return e;
    }];
}

NSWindow* find_window()
{
    if (NSApp.mainWindow) return NSApp.mainWindow;
    if (NSApp.keyWindow) return NSApp.keyWindow;
    NSWindow* best = nil;
    for (NSWindow* w in NSApp.windows)
    {
        if ([w isKindOfClass:NSPanel.class] || !w.contentView) continue;
        if (!best || (w.visible && !best.visible) ||
            (w.frame.size.width * w.frame.size.height > best.frame.size.width * best.frame.size.height && w.visible == best.visible))
            best = w;
    }
    return best;
}

// ---------------------------------------------------------------------------------------------------------------------
// Tray (menu-bar extra)
// ---------------------------------------------------------------------------------------------------------------------

NSStatusItem* g_status = nil;
NSMenu* g_menu = nil;
std::vector<int> g_menu_ids;

}  // namespace
}  // namespace gw

@interface GMWindowTrayTarget : NSObject
- (void)clicked:(id)sender;
- (void)menuItem:(NSMenuItem*)item;
@end

@implementation GMWindowTrayTarget
- (void)clicked:(id)sender
{
    (void)sender;
    NSEvent* e = NSApp.currentEvent;
    const bool right = e.type == NSEventTypeRightMouseUp || e.type == NSEventTypeRightMouseDown ||
                       (e.modifierFlags & NSEventModifierFlagControl);
    if (right)
    {
        bool has_menu;
        {
            std::lock_guard<std::recursive_mutex> lk(gw::st().m);
            has_menu = !gw::st().menu.empty();
        }
        if (has_menu && gw::g_menu)
        {
            gw::g_status.menu = gw::g_menu;  // the documented way to pop a status item's menu on demand
            [gw::g_status.button performClick:nil];
            gw::g_status.menu = nil;
        }
        else
            gw::emit_tray((int)WindowExtTrayKind::RightClick, -1);
    }
    else
        gw::emit_tray((int)WindowExtTrayKind::Click, -1);
}
- (void)menuItem:(NSMenuItem*)item
{
    gw::emit_tray((int)WindowExtTrayKind::MenuItem, (int)item.tag);
}
@end

namespace gw
{
namespace
{
GMWindowTrayTarget* g_tray_target = nil;

NSImage* default_tray_image()
{
    NSImage* img = [NSImage imageWithSize:NSMakeSize(18, 18) flipped:NO drawingHandler:^BOOL(NSRect) {
      [[NSColor blackColor] setFill];
      [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(3, 3, 12, 12)] fill];
      return YES;
    }];
    [img setTemplate:YES];
    return img;
}

void rebuild_menu()
{
    std::vector<MenuItem> items;
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        items = st().menu;
    }
    NSMenu* m = [[NSMenu alloc] initWithTitle:@""];
    m.autoenablesItems = NO;
    for (const auto& it : items)
    {
        if (it.flags & (int)WindowExtMenuFlag::Separator)
        {
            [m addItem:[NSMenuItem separatorItem]];
            continue;
        }
        NSMenuItem* mi = [[NSMenuItem alloc] initWithTitle:([NSString stringWithUTF8String:it.text.c_str()] ? [NSString stringWithUTF8String:it.text.c_str()] : @"")
                                                    action:@selector(menuItem:)
                                             keyEquivalent:@""];
        mi.target = g_tray_target;
        mi.tag = it.id;
        mi.state = (it.flags & (int)WindowExtMenuFlag::Checked) ? NSControlStateValueOn : NSControlStateValueOff;
        mi.enabled = !(it.flags & (int)WindowExtMenuFlag::Disabled);
        [m addItem:mi];
    }
    g_menu = m;
}

// ---------------------------------------------------------------------------------------------------------------------
// Hot keys (Carbon RegisterEventHotKey: no Accessibility permission needed)
// ---------------------------------------------------------------------------------------------------------------------

constexpr OSType kHotkeySig = 0x474D576E;  // 'GMWn'
EventHandlerRef g_hk_handler = nullptr;
std::map<int, EventHotKeyRef> g_hk_refs;

OSStatus hotkey_handler(EventHandlerCallRef, EventRef ev, void*)
{
    EventHotKeyID hk{};
    if (GetEventParameter(ev, kEventParamDirectObject, typeEventHotKeyID, nullptr, sizeof(hk), nullptr, &hk) == noErr &&
        hk.signature == kHotkeySig)
        emit_hotkey((int)hk.id);
    return noErr;
}

// GameMaker key codes are Windows virtual-key codes -> macOS kVK_ codes (-1: none)
int vk_to_mac(int vk)
{
    if (vk >= 'A' && vk <= 'Z')
    {
        static const int letters[26] = {kVK_ANSI_A, kVK_ANSI_B, kVK_ANSI_C, kVK_ANSI_D, kVK_ANSI_E, kVK_ANSI_F, kVK_ANSI_G,
                                        kVK_ANSI_H, kVK_ANSI_I, kVK_ANSI_J, kVK_ANSI_K, kVK_ANSI_L, kVK_ANSI_M, kVK_ANSI_N,
                                        kVK_ANSI_O, kVK_ANSI_P, kVK_ANSI_Q, kVK_ANSI_R, kVK_ANSI_S, kVK_ANSI_T, kVK_ANSI_U,
                                        kVK_ANSI_V, kVK_ANSI_W, kVK_ANSI_X, kVK_ANSI_Y, kVK_ANSI_Z};
        return letters[vk - 'A'];
    }
    if (vk >= '0' && vk <= '9')
    {
        static const int digits[10] = {kVK_ANSI_0, kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4,
                                       kVK_ANSI_5, kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9};
        return digits[vk - '0'];
    }
    if (vk >= 0x60 && vk <= 0x69)
    {
        static const int pad[10] = {kVK_ANSI_Keypad0, kVK_ANSI_Keypad1, kVK_ANSI_Keypad2, kVK_ANSI_Keypad3, kVK_ANSI_Keypad4,
                                    kVK_ANSI_Keypad5, kVK_ANSI_Keypad6, kVK_ANSI_Keypad7, kVK_ANSI_Keypad8, kVK_ANSI_Keypad9};
        return pad[vk - 0x60];
    }
    if (vk >= 0x70 && vk <= 0x83)
    {
        static const int fk[20] = {kVK_F1,  kVK_F2,  kVK_F3,  kVK_F4,  kVK_F5,  kVK_F6,  kVK_F7,  kVK_F8,  kVK_F9,  kVK_F10,
                                   kVK_F11, kVK_F12, kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19, kVK_F20};
        return fk[vk - 0x70];
    }
    switch (vk)
    {
        case 0x08: return kVK_Delete;  // backspace
        case 0x09: return kVK_Tab;
        case 0x0D: return kVK_Return;
        case 0x1B: return kVK_Escape;
        case 0x20: return kVK_Space;
        case 0x21: return kVK_PageUp;
        case 0x22: return kVK_PageDown;
        case 0x23: return kVK_End;
        case 0x24: return kVK_Home;
        case 0x25: return kVK_LeftArrow;
        case 0x26: return kVK_UpArrow;
        case 0x27: return kVK_RightArrow;
        case 0x28: return kVK_DownArrow;
        case 0x2D: return kVK_Help;  // insert
        case 0x2E: return kVK_ForwardDelete;
        case 0x6A: return kVK_ANSI_KeypadMultiply;
        case 0x6B: return kVK_ANSI_KeypadPlus;
        case 0x6D: return kVK_ANSI_KeypadMinus;
        case 0x6E: return kVK_ANSI_KeypadDecimal;
        case 0x6F: return kVK_ANSI_KeypadDivide;
        case 0xBA: return kVK_ANSI_Semicolon;
        case 0xBB: return kVK_ANSI_Equal;
        case 0xBC: return kVK_ANSI_Comma;
        case 0xBD: return kVK_ANSI_Minus;
        case 0xBE: return kVK_ANSI_Period;
        case 0xBF: return kVK_ANSI_Slash;
        case 0xC0: return kVK_ANSI_Grave;
        case 0xDB: return kVK_ANSI_LeftBracket;
        case 0xDC: return kVK_ANSI_Backslash;
        case 0xDD: return kVK_ANSI_RightBracket;
        case 0xDE: return kVK_ANSI_Quote;
        default: return -1;
    }
}

UInt32 mods_to_mac(int m)
{
    UInt32 r = 0;
    if (m & (int)WindowExtMod::Shift) r |= shiftKey;
    if (m & (int)WindowExtMod::Ctrl) r |= controlKey;
    if (m & (int)WindowExtMod::Alt) r |= optionKey;
    if (m & (int)WindowExtMod::Super) r |= cmdKey;
    return r;
}

// ---------------------------------------------------------------------------------------------------------------------
// Dock progress and power
// ---------------------------------------------------------------------------------------------------------------------

NSProgressIndicator* g_progress = nil;
NSInteger g_attention = 0;
IOPMAssertionID g_assert = kIOPMNullAssertionID;
bool g_title_coloured = false;
bool g_taskbar_hidden = false;
}  // namespace

// =====================================================================================================================
// plat
// =====================================================================================================================
namespace plat
{
const char* name() { return "macos"; }

bool supported(int f)
{
    switch ((WindowExtFeature)f)
    {
        case WindowExtFeature::TransparentColorKey:
        case WindowExtFeature::CornerStyle: return false;
        default: return true;
    }
}

bool ensure()
{
    bool found = false;
    on_main([&] {
        if (g_win) found = true;
        else
        {
            NSWindow* w = g_forced ? g_forced : find_window();
            if (w)
            {
                g_win = w;
                reset_tracking(w);
                found = true;
            }
        }
    });
    if (!found) fail(Err::NoWindow);
    return found;
}

std::int32_t set_handle(double handle)
{
    std::int32_t r = 0;
    on_main([&] {
        if (handle == 0)
        {
            g_forced = nil;
            g_win = nil;
            return;
        }
        void* p = (void*)(uintptr_t)(std::uint64_t)handle;
        NSWindow* match = nil;
        for (NSWindow* w in NSApp.windows)  // compare pointers only: never message an unknown address
            if ((__bridge void*)w == p || (__bridge void*)w.contentView == p) match = w;
        if (!match)
        {
            r = fail(Err::NoWindow, "the handle is not a window of this game (pass int64(window_handle()))");
            return;
        }
        g_forced = match;
        g_win = match;
        reset_tracking(match);
    });
    if (r != 0) return r;
    if (!ensure()) return last_code();
    return done();
}

double get_handle()
{
    double h = 0;
    on_main([&] { h = (double)(uintptr_t)(__bridge void*)g_win; });
    return h;
}

std::int32_t set_borderless(bool enable)
{
    on_main([&] {
        NSWindow* w = g_win;
        if (!w || enable == g_borderless) return;
        NSRect content = [w contentRectForFrameRect:w.frame];
        if (enable)
        {
            g_saved_mask = w.styleMask;
            g_saved_shadow = w.hasShadow;
            make_window_keyable(w);
            NSWindowStyleMask m = NSWindowStyleMaskBorderless | NSWindowStyleMaskMiniaturizable;
            if (g_saved_mask & NSWindowStyleMaskResizable) m |= NSWindowStyleMaskResizable;
            w.styleMask = m;
            g_borderless = true;
        }
        else
        {
            w.styleMask = g_saved_mask ? g_saved_mask : (NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable);
            w.hasShadow = g_saved_shadow;
            g_borderless = false;
        }
        [w setFrame:[w frameRectForContentRect:content] display:YES];
        [w makeKeyAndOrderFront:nil];
    });
    return done();
}

bool get_borderless() { return g_borderless; }

std::int32_t set_topmost(bool enable)
{
    on_main([&] {
        NSWindow* w = g_win;
        w.level = enable ? NSFloatingWindowLevel : NSNormalWindowLevel;
        // overlays stay over full-screen apps and on every Space
        NSWindowCollectionBehavior b = w.collectionBehavior;
        if (enable)
            b |= NSWindowCollectionBehaviorFullScreenAuxiliary;
        else
            b &= ~NSWindowCollectionBehaviorFullScreenAuxiliary;
        w.collectionBehavior = b;
        g_topmost = enable;
    });
    return done();
}

bool get_topmost()
{
    bool r = false;
    on_main([&] { r = g_win.level >= NSFloatingWindowLevel; });
    return r;
}

std::int32_t set_opacity(double alpha)
{
    on_main([&] {
        if (g_soft_hidden)
            g_hidden_alpha = alpha;
        else
            g_win.alphaValue = alpha;
    });
    return done();
}

double get_opacity()
{
    double a = 1;
    on_main([&] { a = g_soft_hidden ? g_hidden_alpha : g_win.alphaValue; });
    return a;
}

std::int32_t set_transparent(int mode, std::int32_t)
{
    if (mode == (int)WindowExtTransparency::ColorKey) return fail(Err::Unsupported, "colour keys are Windows only; use PerPixel");
    on_main([&] {
        NSWindow* w = g_win;
        if (mode == (int)WindowExtTransparency::PerPixel)
        {
            if (!g_borderless) set_borderless(true);
            if (!g_transparent)
            {
                g_saved_bg = w.backgroundColor;
                g_saved_opaque = w.opaque;
            }
            w.opaque = NO;
            w.backgroundColor = NSColor.clearColor;
            w.hasShadow = NO;
            set_surface_opaque(w.contentView, false);
            set_gl_context_opaque(w, false);
            g_transparent = mode;
        }
        else if (g_transparent)
        {
            w.opaque = g_saved_opaque;
            w.backgroundColor = g_saved_bg ? g_saved_bg : NSColor.windowBackgroundColor;
            set_surface_opaque(w.contentView, true);
            set_gl_context_opaque(w, true);
            g_transparent = 0;
        }
        [w invalidateShadow];
        [w display];
    });
    return done();
}

int get_transparent() { return g_transparent; }

std::int32_t set_click_through(int mode)
{
    on_main([&] {
        NSWindow* w = g_win;
        if (mode == (int)WindowExtClickThrough::Whole)
            g_ignoring = true;
        else if (mode == (int)WindowExtClickThrough::Off)
            g_ignoring = false;
        else
        {
            NSPoint p = mouse_in_content(w);
            g_ignoring = !in_hit_rect(p.x, p.y);
            ensure_timer();
        }
        w.ignoresMouseEvents = g_ignoring || g_soft_hidden;
    });
    return done();
}

std::int32_t set_taskbar_visible(bool visible)
{
    on_main([&] {
        [NSApp setActivationPolicy:visible ? NSApplicationActivationPolicyRegular : NSApplicationActivationPolicyAccessory];
        g_taskbar_hidden = !visible;
        NSWindow* w = g_win;
        if (w.visible) [w orderFrontRegardless];
    });
    return done();
}

std::int32_t set_dark_mode(bool enable)
{
    on_main([&] {
        g_win.appearance = [NSAppearance appearanceNamed:enable ? NSAppearanceNameDarkAqua : NSAppearanceNameAqua];
    });
    return done();
}

std::int32_t set_title_bar_color(std::int32_t colour, std::int32_t)
{
    if (g_borderless) return fail(Err::InvalidArgument, "a borderless window has no title bar");
    on_main([&] {
        NSWindow* w = g_win;
        if (colour < 0)
        {
            w.titlebarAppearsTransparent = NO;
            if (!g_transparent) w.backgroundColor = NSColor.windowBackgroundColor;
            g_title_coloured = false;
        }
        else
        {
            w.titlebarAppearsTransparent = YES;
            w.backgroundColor = [NSColor colorWithSRGBRed:col_r(colour) / 255.0 green:col_g(colour) / 255.0 blue:col_b(colour) / 255.0 alpha:1];
            g_title_coloured = true;
        }
    });
    return done();
}

std::int32_t set_corner_style(int) { return fail(Err::Unsupported, "corner styles are Windows 11 only"); }

std::int32_t set_resize_border(int pixels)
{
    if (pixels > 0) on_main([] { ensure_mouse_monitor(); });
    return done();
}

void rects_changed()
{
    bool any;
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        any = !st().drag.empty();
    }
    if (any) on_main([] { ensure_mouse_monitor(); });
}

std::int32_t begin_drag()
{
    on_main([] {
        NSWindow* w = g_win;
        g_follow = -1;
        g_follow_start_mouse = [NSEvent mouseLocation];
        g_follow_start_frame = w.frame;
        ensure_timer();
    });
    return done();
}

std::int32_t begin_resize(int edge)
{
    on_main([&] {
        NSWindow* w = g_win;
        g_follow = edge;
        g_follow_start_mouse = [NSEvent mouseLocation];
        g_follow_start_frame = w.frame;
        ensure_timer();
    });
    return done();
}

std::int32_t minimize()
{
    on_main([] {
        NSWindow* w = g_win;
        // a borderless window has no minimise button: miniaturize: still works with the Miniaturizable mask
        [w miniaturize:nil];
    });
    return done();
}

std::int32_t maximize()
{
    on_main([] {
        NSWindow* w = g_win;
        if (w.miniaturized) [w deminiaturize:nil];
        if (!w.zoomed) [w zoom:nil];
    });
    return done();
}

std::int32_t restore()
{
    on_main([] {
        NSWindow* w = g_win;
        soft_unhide(w);
        if (w.miniaturized) [w deminiaturize:nil];
        if (w.zoomed) [w zoom:nil];
        if (!w.visible) [w makeKeyAndOrderFront:nil];
    });
    return done();
}

int get_state()
{
    int s = 0;
    on_main([&] { s = state_now(g_win); });
    return s;
}

std::int32_t set_visible(bool visible)
{
    on_main([&] {
        NSWindow* w = g_win;
        if (visible)
        {
            soft_unhide(w);
            [w makeKeyAndOrderFront:nil];
        }
        else if (!g_soft_hidden)
        {
            g_hidden_alpha = w.alphaValue;
            g_soft_hidden = true;
            w.alphaValue = 0;
            w.ignoresMouseEvents = YES;
        }
        check_state(w, -1);
    });
    return done();
}

std::int32_t focus()
{
    on_main([] {
        NSWindow* w = g_win;
        soft_unhide(w);
        if (w.miniaturized) [w deminiaturize:nil];
        [NSApp activateIgnoringOtherApps:YES];
        [w makeKeyAndOrderFront:nil];
    });
    return done();
}

bool has_focus()
{
    bool f = false;
    on_main([&] { f = NSApp.active && g_win.keyWindow; });
    return f;
}

std::int32_t state_events(bool enable)
{
    on_main([&] {
        NSWindow* w = g_win;
        g_state_events = enable;
        if (enable)
        {
            reset_tracking(w);
            add_observers(w);
        }
        else
            remove_observers();
    });
    return done();
}

std::int32_t monitors(std::vector<WindowExtMonitor>& out)
{
    out.clear();
    on_main([&] {
        NSArray<NSScreen*>* all = [NSScreen screens];
        for (NSUInteger i = 0; i < all.count; i++)
        {
            NSScreen* s = all[i];
            WindowExtMonitor m{};
            m.index = (std::int32_t)i;
            m.is_primary = i == 0;
            NSRect f = flip(s.frame), v = flip(s.visibleFrame);
            m.x = f.origin.x;
            m.y = f.origin.y;
            m.width = f.size.width;
            m.height = f.size.height;
            m.work_x = v.origin.x;
            m.work_y = v.origin.y;
            m.work_width = v.size.width;
            m.work_height = v.size.height;
            m.scale = s.backingScaleFactor;
            m.dpi = 96.0 * m.scale;
            if (@available(macOS 10.15, *)) m.name = s.localizedName.UTF8String ? s.localizedName.UTF8String : "";
            NSNumber* sid = s.deviceDescription[@"NSScreenNumber"];
            double hz = 0;
            if (@available(macOS 12.0, *)) hz = (double)s.maximumFramesPerSecond;
            if (hz <= 0 && sid)
            {
                CGDisplayModeRef mode = CGDisplayCopyDisplayMode(sid.unsignedIntValue);
                if (mode)
                {
                    hz = CGDisplayModeGetRefreshRate(mode);
                    CGDisplayModeRelease(mode);
                }
            }
            m.refresh_rate = hz;
            out.push_back(m);
        }
    });
    if (out.empty()) return fail(Err::Failed, "no screens");
    return done();
}

int window_monitor()
{
    int i = -1;
    on_main([&] { i = screen_index(g_win.screen); });
    return i;
}

std::int32_t move_to_monitor(int index)
{
    on_main([&] {
        NSWindow* w = g_win;
        NSArray<NSScreen*>* all = [NSScreen screens];
        if (index >= (int)all.count) return;
        NSRect v = all[(NSUInteger)index].visibleFrame;
        const bool zoomed = w.zoomed;
        if (zoomed) [w zoom:nil];
        NSRect f = w.frame;
        f.origin.x = v.origin.x + (v.size.width - f.size.width) / 2;
        f.origin.y = v.origin.y + (v.size.height - f.size.height) / 2;
        [w setFrame:f display:YES];
        if (zoomed) [w zoom:nil];
    });
    return done();
}

std::int32_t set_progress(int state, double value)
{
    on_main([&] {
        NSDockTile* tile = NSApp.dockTile;
        if (state == (int)WindowExtProgress::None)
        {
            tile.contentView = nil;
            g_progress = nil;
            [tile display];
            return;
        }
        if (!g_progress)
        {
            NSSize sz = tile.size;
            NSImageView* iv = [[NSImageView alloc] initWithFrame:NSMakeRect(0, 0, sz.width, sz.height)];
            iv.image = NSApp.applicationIconImage;
            g_progress = [[NSProgressIndicator alloc] initWithFrame:NSMakeRect(sz.width * 0.1, sz.height * 0.08, sz.width * 0.8, 16)];
            g_progress.style = NSProgressIndicatorStyleBar;
            g_progress.minValue = 0;
            g_progress.maxValue = 1;
            [iv addSubview:g_progress];
            tile.contentView = iv;
        }
        g_progress.indeterminate = state == (int)WindowExtProgress::Indeterminate;
        g_progress.doubleValue = value;
        [tile display];
    });
    return done();
}

std::int32_t request_attention(int kind)
{
    on_main([&] {
        if (g_attention)
        {
            [NSApp cancelUserAttentionRequest:g_attention];
            g_attention = 0;
        }
        if (kind == (int)WindowExtAttention::Informational)
            g_attention = [NSApp requestUserAttention:NSInformationalRequest];
        else if (kind == (int)WindowExtAttention::Critical)
            g_attention = [NSApp requestUserAttention:NSCriticalRequest];
    });
    return done();
}

std::int32_t tray_create()
{
    on_main([] {
        if (!g_tray_target) g_tray_target = [[GMWindowTrayTarget alloc] init];
        g_status = [[NSStatusBar systemStatusBar] statusItemWithLength:NSSquareStatusItemLength];
        g_status.button.image = default_tray_image();
        g_status.button.target = g_tray_target;
        g_status.button.action = @selector(clicked:);
        [g_status.button sendActionOn:NSEventMaskLeftMouseUp | NSEventMaskRightMouseUp];
        rebuild_menu();
    });
    return tray_update();
}

std::int32_t tray_destroy()
{
    on_main([] {
        if (g_status) [[NSStatusBar systemStatusBar] removeStatusItem:g_status];
        g_status = nil;
        g_menu = nil;
    });
    return done();
}

bool tray_exists()
{
    bool r = false;
    on_main([&] { r = g_status != nil; });
    return r;
}

std::int32_t tray_update()
{
    std::string tip;
    {
        std::lock_guard<std::recursive_mutex> lk(st().m);
        tip = st().tray_tip;
    }
    on_main([&] { g_status.button.toolTip = [NSString stringWithUTF8String:tip.c_str()]; });
    return done();
}

std::int32_t tray_set_icon(const std::uint8_t* rgba, int width, int height, bool as_template)
{
    on_main([&] {
        NSBitmapImageRep* rep = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:nullptr
                                                                        pixelsWide:width
                                                                        pixelsHigh:height
                                                                     bitsPerSample:8
                                                                   samplesPerPixel:4
                                                                          hasAlpha:YES
                                                                          isPlanar:NO
                                                                    colorSpaceName:NSDeviceRGBColorSpace
                                                                      bitmapFormat:NSBitmapFormatAlphaNonpremultiplied
                                                                       bytesPerRow:width * 4
                                                                      bitsPerPixel:32];
        std::memcpy(rep.bitmapData, rgba, (size_t)width * (size_t)height * 4);
        NSImage* img = [[NSImage alloc] initWithSize:NSMakeSize(18, 18)];  // menu-bar size in points
        [img addRepresentation:rep];
        [img setTemplate:as_template ? YES : NO];
        g_status.button.image = img;
    });
    return done();
}

std::int32_t tray_menu_changed()
{
    on_main([] { rebuild_menu(); });
    return done();
}

std::int32_t hotkey_register(int id, int key, int mods)
{
    const int code = vk_to_mac(key);
    if (code < 0) return fail(Err::InvalidArgument, "this key has no macOS equivalent for hotkeys");
    OSStatus err = noErr;
    on_main([&] {
        if (!g_hk_handler)
        {
            EventTypeSpec spec{kEventClassKeyboard, kEventHotKeyPressed};
            InstallApplicationEventHandler(&hotkey_handler, 1, &spec, nullptr, &g_hk_handler);
        }
        EventHotKeyRef ref = nullptr;
        EventHotKeyID hk{kHotkeySig, (UInt32)id};
        err = RegisterEventHotKey((UInt32)code, mods_to_mac(mods), hk, GetApplicationEventTarget(), 0, &ref);
        if (err == noErr) g_hk_refs[id] = ref;
    });
    if (err == eventHotKeyExistsErr) return fail(Err::AlreadyRegistered, "another program already uses this hotkey");
    if (err != noErr) return fail(Err::Failed, "RegisterEventHotKey failed (" + std::to_string((int)err) + ")");
    return done();
}

std::int32_t hotkey_unregister(int id)
{
    on_main([&] {
        auto it = g_hk_refs.find(id);
        if (it != g_hk_refs.end())
        {
            UnregisterEventHotKey(it->second);
            g_hk_refs.erase(it);
        }
    });
    return done();
}

std::int32_t drop_enable(bool enable)
{
    bool ok_target = true;
    on_main([&] {
        NSWindow* w = g_win;
        g_drop = enable;
        if (enable)
            ok_target = make_view_drop_target(w.contentView);
        else if (g_drop_view)
            [g_drop_view unregisterDraggedTypes];
    });
    if (!ok_target)
    {
        g_drop = false;
        return fail(Err::Unsupported, "the game's content view is a plain AppKit view; dropped files need GameMaker's own view");
    }
    return done();
}

std::int32_t prevent_sleep(int mode)
{
    if (g_assert != kIOPMNullAssertionID)
    {
        IOPMAssertionRelease(g_assert);
        g_assert = kIOPMNullAssertionID;
    }
    if (mode == 0) return done();
    CFStringRef type = mode == 2 ? kIOPMAssertionTypePreventUserIdleDisplaySleep : kIOPMAssertionTypePreventUserIdleSystemSleep;
    IOReturn r = IOPMAssertionCreateWithName(type, kIOPMAssertionLevelOn, CFSTR("GMWindow: the game asked to stay awake"), &g_assert);
    if (r != kIOReturnSuccess) return fail(Err::Failed, "IOPMAssertionCreateWithName failed (" + std::to_string((int)r) + ")");
    return done();
}

std::int32_t cursor_confine(const Rect&)
{
    on_main([] { ensure_timer(); });
    return done();
}

std::int32_t cursor_release() { return done(); }

void shutdown()
{
    prevent_sleep(0);
    on_main([] {
        for (auto& kv : g_hk_refs) UnregisterEventHotKey(kv.second);
        g_hk_refs.clear();
        if (g_hk_handler)
        {
            RemoveEventHandler(g_hk_handler);
            g_hk_handler = nullptr;
        }
        if (g_status) [[NSStatusBar systemStatusBar] removeStatusItem:g_status];
        g_status = nil;
        g_menu = nil;
        if (g_timer)
        {
            dispatch_source_cancel(g_timer);
            g_timer = nullptr;
        }
        if (g_mouse_monitor)
        {
            [NSEvent removeMonitor:g_mouse_monitor];
            g_mouse_monitor = nil;
        }
        remove_observers();
        if (g_progress)
        {
            NSApp.dockTile.contentView = nil;
            [NSApp.dockTile display];
            g_progress = nil;
        }
        if (g_attention) [NSApp cancelUserAttentionRequest:g_attention];
        g_attention = 0;
        if (g_taskbar_hidden) [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        g_taskbar_hidden = false;
        NSWindow* w = g_win;
        if (w)
        {
            if (g_drop && g_drop_view) [g_drop_view unregisterDraggedTypes];
            g_soft_hidden = false;
            w.ignoresMouseEvents = NO;
            w.alphaValue = 1;
            if (g_transparent) set_transparent(0, 0);
            if (g_borderless) set_borderless(false);
            if (g_topmost) w.level = NSNormalWindowLevel;
        }
        g_drop = false;
        g_ignoring = false;
        g_follow = 0;
        g_state_events = false;
        g_topmost = false;
        g_forced = nil;
        g_win = nil;
    });
    g_title_coloured = false;
}
}  // namespace plat
}  // namespace gw
