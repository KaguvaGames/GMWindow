set(SRC_DIR ${CMAKE_CURRENT_LIST_DIR})

# =============================================================================
# Sources
#  - native/GMWindow_native.cpp: the API (argument checks, state, callbacks), every platform
#  - one backend per desktop OS: native/gw_win.cpp (Win32 + DWM + Shell), native/gw_mac.mm (Cocoa + Carbon hotkeys
#    + IOKit), native/gw_linux.cpp (X11: Xlib, XShape, XRandR, XFixes, xcb; libdbus-1 and XScreenSaver loaded at run time)
#  GMWindow is desktop only: there is no mobile / console target.
# =============================================================================
set(TARGET_SRCS "${SRC_DIR}/native/GMWindow_native.cpp")

if(WIN32)
  list(APPEND TARGET_SRCS "${SRC_DIR}/native/gw_win.cpp")
  target_link_libraries(${PROJECT_NAME} PRIVATE user32 gdi32 shell32 ole32 dwmapi)
  target_compile_definitions(${PROJECT_NAME} PRIVATE UNICODE _UNICODE)
elseif(APPLE)
  list(APPEND TARGET_SRCS "${SRC_DIR}/native/gw_mac.mm")
  target_link_libraries(${PROJECT_NAME} PRIVATE "-framework AppKit" "-framework Carbon" "-framework IOKit"
                        "-framework QuartzCore")
elseif(UNIX AND NOT ANDROID)
  list(APPEND TARGET_SRCS "${SRC_DIR}/native/gw_linux.cpp")
  find_package(X11 REQUIRED)
  if(NOT X11_Xext_FOUND OR NOT X11_Xrandr_FOUND OR NOT X11_Xfixes_FOUND OR NOT X11_Xshape_FOUND)
    message(FATAL_ERROR "GMWindow needs the X11 development files: libx11-dev libxext-dev libxrandr-dev libxfixes-dev")
  endif()
  find_package(Threads REQUIRED)
  target_include_directories(${PROJECT_NAME} PRIVATE ${X11_INCLUDE_DIR})
  target_link_libraries(${PROJECT_NAME} PRIVATE ${X11_X11_LIB} ${X11_Xext_LIB} ${X11_Xrandr_LIB} ${X11_Xfixes_LIB} xcb
                        Threads::Threads ${CMAKE_DL_LIBS})
endif()

target_sources(${PROJECT_NAME} PRIVATE ${TARGET_SRCS})
target_include_directories(${PROJECT_NAME} PRIVATE "${SRC_DIR}" "${SRC_DIR}/native")
