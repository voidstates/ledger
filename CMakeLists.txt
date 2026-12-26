cmake_minimum_required(VERSION 3.21)
project(ledger LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
endif()

include(CTest)
find_package(Qt6 REQUIRED COMPONENTS Core Gui Network Qml Quick QuickControls2 Svg)
if(BUILD_TESTING AND NOT ANDROID)
  find_package(Qt6 REQUIRED COMPONENTS Test)
endif()

# Everything but main.cpp, shared by the app and the tests, so each source
# compiles once and a new file in src/ needs no line here.
file(GLOB ledger_sources CONFIGURE_DEPENDS src/*.cpp src/*.h)
list(REMOVE_ITEM ledger_sources ${CMAKE_SOURCE_DIR}/src/main.cpp)
add_library(ledger_core STATIC ${ledger_sources})
target_include_directories(ledger_core PUBLIC src)
target_link_libraries(ledger_core PUBLIC
  Qt6::Core Qt6::Gui Qt6::Network Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Svg)
if(MSVC)
  target_compile_options(ledger_core PUBLIC /W4)
else()
  target_compile_options(ledger_core PUBLIC -Wall -Wextra)
endif()

qt_add_executable(ledger MANUAL_FINALIZATION src/main.cpp src/resources.qrc)
set_target_properties(ledger PROPERTIES WIN32_EXECUTABLE TRUE MACOSX_BUNDLE TRUE)

target_link_libraries(ledger PRIVATE ledger_core)
if(ANDROID)
  set_target_properties(ledger_core PROPERTIES POSITION_INDEPENDENT_CODE ON)
  set_target_properties(ledger PROPERTIES
    QT_ANDROID_PACKAGE_NAME com.voidstates.ledger.bento
    QT_ANDROID_APP_NAME "Ledger Bento Preview"
    QT_ANDROID_PACKAGE_SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/android"
    QT_ANDROID_MIN_SDK_VERSION 28
    QT_ANDROID_TARGET_SDK_VERSION 35
    QT_ANDROID_VERSION_NAME "0.1.1-bento.1"
    QT_ANDROID_VERSION_CODE 2
    QT_QML_ROOT_PATH "${CMAKE_CURRENT_SOURCE_DIR}/src")
endif()
qt_finalize_target(ledger)

# The tests load the real Main.qml, so they carry the resources too.
if(BUILD_TESTING AND NOT ANDROID)
  add_executable(ledger_tests tests/ledger_tests.cpp src/resources.qrc)
  target_link_libraries(ledger_tests PRIVATE ledger_core Qt6::Test)
  add_test(NAME ledger_tests COMMAND ledger_tests)
  set_tests_properties(ledger_tests PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QUICK_BACKEND=software")
endif()

# `cmake --install build --prefix ~/.local` puts the app in the launcher
# before it is packaged; a package installs the same files under /usr.
if(NOT ANDROID)
include(GNUInstallDirs)
install(TARGETS ledger RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(FILES share/ledger.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES share/ledger.svg DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps)
install(FILES LICENSE DESTINATION ${CMAKE_INSTALL_DATADIR}/licenses/ledger)

# Figtree is bundled unchanged and carries its own Open Font License.
install(FILES src/fonts/OFL.txt DESTINATION ${CMAKE_INSTALL_DATADIR}/licenses/ledger RENAME Figtree-OFL.txt)

endif()
