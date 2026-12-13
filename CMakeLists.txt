cmake_minimum_required(VERSION 3.21)
project(ledger VERSION 1.11.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
endif()

if(ANDROID)
  set(ledger_platform_qt Widgets)
  set(ledger_qt_minimum 6.10)
elseif(WIN32)
  set(ledger_platform_qt Widgets)
  set(ledger_qt_minimum 6.8)
else()
  set(ledger_platform_qt DBus)
  set(ledger_qt_minimum 6.10)
endif()
find_package(Qt6 ${ledger_qt_minimum} REQUIRED COMPONENTS Core Gui Network Qml Quick QuickControls2 ${ledger_platform_qt})

# Everything but main.cpp, shared by the app and the tests, so each source
# compiles once and a new file in src/ needs no line here.
file(GLOB ledger_sources CONFIGURE_DEPENDS src/*.cpp src/*.h)
list(REMOVE_ITEM ledger_sources ${CMAKE_CURRENT_SOURCE_DIR}/src/main.cpp)
if(WIN32 OR ANDROID)
  list(REMOVE_ITEM ledger_sources ${CMAKE_CURRENT_SOURCE_DIR}/src/portalfiles.cpp)
else()
  list(REMOVE_ITEM ledger_sources ${CMAKE_CURRENT_SOURCE_DIR}/src/portalfiles_native.cpp)
endif()
add_library(ledger_core STATIC ${ledger_sources})
target_include_directories(ledger_core PUBLIC src)
target_link_libraries(ledger_core PUBLIC
  Qt6::Core Qt6::Gui Qt6::Network Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::${ledger_platform_qt})
if(MSVC)
  target_compile_options(ledger_core PUBLIC /W4 /utf-8)
else()
  target_compile_options(ledger_core PUBLIC -Wall -Wextra)
endif()

qt_add_executable(ledger MANUAL_FINALIZATION src/main.cpp src/resources.qrc)
target_link_libraries(ledger PRIVATE ledger_core)
target_compile_definitions(ledger PRIVATE "LEDGER_VERSION=\"${PROJECT_VERSION}\"")
if(ANDROID)
  math(EXPR ledger_android_version_code
    "${PROJECT_VERSION_MAJOR} * 10000 + ${PROJECT_VERSION_MINOR} * 100 + ${PROJECT_VERSION_PATCH}")
  set_target_properties(ledger PROPERTIES
    QT_ANDROID_PACKAGE_NAME com.voidstates.ledger
    QT_ANDROID_APP_NAME Ledger
    QT_ANDROID_PACKAGE_SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/android"
    QT_ANDROID_MIN_SDK_VERSION 28
    QT_ANDROID_TARGET_SDK_VERSION 35
    QT_ANDROID_VERSION_NAME "${PROJECT_VERSION}"
    QT_ANDROID_VERSION_CODE "${ledger_android_version_code}"
    QT_QML_ROOT_PATH "${CMAKE_CURRENT_SOURCE_DIR}/src")
elseif(WIN32)
  set_target_properties(ledger PROPERTIES WIN32_EXECUTABLE TRUE)
endif()
qt_finalize_target(ledger)

if(NOT ANDROID)
  find_package(Qt6 ${ledger_qt_minimum} REQUIRED COMPONENTS QuickTest Test)
  # The tests load the real Main.qml, so they carry the resources too.
  enable_testing()
  add_executable(ledger_tests tests/ledger_tests.cpp src/resources.qrc)
  target_link_libraries(ledger_tests PRIVATE ledger_core Qt6::QuickTest Qt6::Test)
  add_test(NAME ledger_tests COMMAND ledger_tests)
  set_tests_properties(ledger_tests PROPERTIES ENVIRONMENT QT_QPA_PLATFORM=offscreen)
endif()

if(WIN32)
  install(TARGETS ledger RUNTIME DESTINATION .)
  install(FILES LICENSE share/fonts/JetBrainsMono-OFL.txt DESTINATION .)
elseif(NOT ANDROID)
  # Install the launcher and icon on Linux.
  include(GNUInstallDirs)
  install(TARGETS ledger RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
  install(FILES share/ledger.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
  install(FILES share/ledger.svg DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps)
  install(FILES LICENSE share/fonts/JetBrainsMono-OFL.txt DESTINATION ${CMAKE_INSTALL_DATADIR}/licenses/ledger)
endif()
