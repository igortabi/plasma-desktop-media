cmake_minimum_required(VERSION 3.21)
project(PlasmaDesktopMedia VERSION 1.2.0 LANGUAGES CXX)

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

install(DIRECTORY plasmoid/ DESTINATION plasma/plasmoids/local.desktop-media)
install(TARGETS desktopmediaoutputs LIBRARY DESTINATION plasma/plasmoids/local.desktop-media/contents/ui/OutputTools)
install(TARGETS desktop-video-pin RUNTIME DESTINATION desktop-media-video-pin)
install(DIRECTORY browser-pin/extension DESTINATION desktop-media-video-pin)
install(DIRECTORY kwin/ DESTINATION kwin/scripts)
install(PROGRAMS audio-sync/match.py DESTINATION desktop-media-audio-sync)
