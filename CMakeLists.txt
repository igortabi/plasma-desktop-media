cmake_minimum_required(VERSION 3.21)
project(PlasmaDesktopMedia VERSION 1.2.0 LANGUAGES C CXX)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml DBus)
set(CMAKE_AUTOMOC ON)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

add_library(desktopmediaoutputs MODULE plasmoid/contents/ui/OutputTools/outputs.cpp)
target_link_libraries(desktopmediaoutputs PRIVATE Qt6::Gui Qt6::Qml)

add_executable(desktop-video-pin browser-pin/host.cpp)
target_link_libraries(desktop-video-pin PRIVATE Qt6::Core Qt6::DBus)
set_target_properties(desktop-video-pin PROPERTIES POSITION_INDEPENDENT_CODE ON)

find_package(PkgConfig REQUIRED)
pkg_check_modules(WaylandClient REQUIRED IMPORTED_TARGET wayland-client)
find_program(WAYLAND_SCANNER wayland-scanner REQUIRED)
if(NOT PLASMA_WAYLAND_PROTOCOLS_DIR)
    find_package(PlasmaWaylandProtocols REQUIRED)
endif()

set(firefox_protocols)
foreach(protocol IN ITEMS fake-input plasma-window-management)
    set(xml "${PLASMA_WAYLAND_PROTOCOLS_DIR}/${protocol}.xml")
    set(header "${CMAKE_CURRENT_BINARY_DIR}/${protocol}-client.h")
    set(code "${CMAKE_CURRENT_BINARY_DIR}/${protocol}-protocol.c")
    add_custom_command(
        OUTPUT "${header}" "${code}"
        COMMAND "${WAYLAND_SCANNER}" client-header "${xml}" "${header}"
        COMMAND "${WAYLAND_SCANNER}" private-code "${xml}" "${code}"
        DEPENDS "${xml}"
        VERBATIM)
    list(APPEND firefox_protocols "${header}" "${code}")
endforeach()
add_executable(desktop-firefox-pip browser-pin/firefox/pin.cpp ${firefox_protocols})
target_include_directories(desktop-firefox-pip PRIVATE "${CMAKE_CURRENT_BINARY_DIR}")
target_link_libraries(desktop-firefox-pip PRIVATE Qt6::Core Qt6::DBus PkgConfig::WaylandClient)

install(DIRECTORY plasmoid/ DESTINATION plasma/plasmoids/local.desktop-media)
install(TARGETS desktop-firefox-pip RUNTIME DESTINATION plasma/plasmoids/local.desktop-media/contents/ui/OutputTools)
install(TARGETS desktopmediaoutputs LIBRARY DESTINATION plasma/plasmoids/local.desktop-media/contents/ui/OutputTools)
install(TARGETS desktop-video-pin RUNTIME DESTINATION desktop-media-video-pin)
install(DIRECTORY browser-pin/extension DESTINATION desktop-media-video-pin)
install(DIRECTORY kwin/ DESTINATION kwin/scripts)
install(PROGRAMS audio-sync/match.py DESTINATION desktop-media-audio-sync)
