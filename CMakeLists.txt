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
if(ANDROID)
  include(FetchContent)
  FetchContent_Declare(ledger_android_openssl
    URL https://codeload.github.com/KDAB/android_openssl/zip/b71f1470962019bd89534a2919f5925f93bc5779
    URL_HASH SHA256=9277d62ecdb4809801e2c369e0a639c154e0d9137e8d60863b44bf07d16ed5b3)
  FetchContent_MakeAvailable(ledger_android_openssl)
else()
  find_package(OpenSSL 3 REQUIRED)
endif()
find_package(Qt6 REQUIRED COMPONENTS Core Gui Network Qml Quick QuickControls2 Svg)
if(ANDROID)
  # The helper selects OpenSSL 3 using Qt6_VERSION, so discover Qt first.
  include("${ledger_android_openssl_SOURCE_DIR}/android_openssl.cmake")
endif()
if(BUILD_TESTING AND NOT ANDROID)
  find_package(Qt6 REQUIRED COMPONENTS Test)
endif()

# Everything but main.cpp, shared by the app and the tests, so each source
# compiles once and a new file in src/ needs no line here.
file(GLOB ledger_sources CONFIGURE_DEPENDS src/*.cpp src/*.h)
list(REMOVE_ITEM ledger_sources ${CMAKE_SOURCE_DIR}/src/main.cpp)
add_library(ledger_core STATIC ${ledger_sources} vendor/qrcodegen/qrcodegen.cpp)
target_include_directories(ledger_core PUBLIC src vendor/qrcodegen)
target_link_libraries(ledger_core PUBLIC
  Qt6::Core Qt6::Gui Qt6::Network Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Svg OpenSSL::Crypto)
if(MSVC)
  target_compile_options(ledger_core PUBLIC /W4)
else()
  target_compile_options(ledger_core PUBLIC -Wall -Wextra)
endif()

qt_add_executable(ledger MANUAL_FINALIZATION src/main.cpp src/resources.qrc)
set_target_properties(ledger PROPERTIES WIN32_EXECUTABLE TRUE MACOSX_BUNDLE TRUE)

target_link_libraries(ledger PRIVATE ledger_core)
if(ANDROID)
  add_android_openssl_libraries(ledger)
  # Extend the matching Qt kit's Gradle template, keeping its SDK/tool versions.
  set(ledger_android_package "${CMAKE_CURRENT_BINARY_DIR}/android-package")
  file(COPY "${CMAKE_CURRENT_SOURCE_DIR}/android/" DESTINATION "${ledger_android_package}")
  get_filename_component(ledger_qt_prefix "${Qt6Core_DIR}/../../.." ABSOLUTE)
  configure_file("${ledger_qt_prefix}/src/android/templates/build.gradle" "${ledger_android_package}/build.gradle" COPYONLY)
  file(APPEND "${ledger_android_package}/build.gradle" "\nrepositories { mavenCentral() }\ndependencies { implementation 'com.journeyapps:zxing-android-embedded:4.3.0' }\n")
  set_target_properties(ledger_core PROPERTIES POSITION_INDEPENDENT_CODE ON)
  set_target_properties(ledger PROPERTIES
    QT_ANDROID_PACKAGE_NAME com.voidstates.ledger.bento
    QT_ANDROID_APP_NAME "Ledger Bento Preview"
    QT_ANDROID_PACKAGE_SOURCE_DIR "${ledger_android_package}"
    QT_ANDROID_MIN_SDK_VERSION 28
    QT_ANDROID_TARGET_SDK_VERSION 35
    QT_ANDROID_VERSION_NAME "0.4.1-reference.1"
    QT_ANDROID_VERSION_CODE 7
    QT_QML_ROOT_PATH "${CMAKE_CURRENT_SOURCE_DIR}/src")
endif()
qt_finalize_target(ledger)

option(LEDGER_SYNC_HARNESS "Build the isolated Android LAN integration peer" OFF)
if(LEDGER_SYNC_HARNESS AND NOT ANDROID)
  add_executable(ledger_sync_peer tests/local-sync-peer.cpp)
  target_link_libraries(ledger_sync_peer PRIVATE ledger_core)
endif()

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

# Offline typography carries its bundled font licenses.
install(FILES src/fonts/PlusJakartaSans-OFL.txt src/fonts/JetBrainsMono-OFL.txt src/licenses/Apache-2.0.txt DESTINATION ${CMAKE_INSTALL_DATADIR}/licenses/ledger)

endif()
