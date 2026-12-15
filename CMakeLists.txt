cmake_minimum_required(VERSION 3.21)
project(ledger VERSION 1.12.4 LANGUAGES CXX)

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
if(ANDROID)
  include(FetchContent)
  FetchContent_Declare(ledger_android_openssl
    URL https://codeload.github.com/KDAB/android_openssl/zip/b71f1470962019bd89534a2919f5925f93bc5779
    URL_HASH SHA256=9277d62ecdb4809801e2c369e0a639c154e0d9137e8d60863b44bf07d16ed5b3)
  FetchContent_MakeAvailable(ledger_android_openssl)
  include("${ledger_android_openssl_SOURCE_DIR}/android_openssl.cmake")
else()
  find_package(OpenSSL 3 REQUIRED COMPONENTS Crypto)
endif()
if(WIN32 OR ANDROID)
  list(REMOVE_ITEM ledger_sources ${CMAKE_CURRENT_SOURCE_DIR}/src/portalfiles.cpp)
else()
  list(REMOVE_ITEM ledger_sources ${CMAKE_CURRENT_SOURCE_DIR}/src/portalfiles_native.cpp)
endif()
add_library(ledger_core STATIC ${ledger_sources})
target_include_directories(ledger_core PUBLIC src)
target_link_libraries(ledger_core PUBLIC
  Qt6::Core Qt6::Gui Qt6::Network Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::${ledger_platform_qt})
target_link_libraries(ledger_core PUBLIC OpenSSL::Crypto)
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
  # Reuse the Android Gradle template shipped with this Qt SDK.
  set(ledger_android_source "${CMAKE_CURRENT_SOURCE_DIR}/android")
  set(ledger_android_package "${CMAKE_CURRENT_BINARY_DIR}/ledger-android-package")
  set(ledger_android_gradle "${Qt6_DIR}/../../../src/android/templates/build.gradle")
  file(MAKE_DIRECTORY "${ledger_android_package}")
  file(GLOB_RECURSE ledger_android_files CONFIGURE_DEPENDS RELATIVE "${ledger_android_source}"
    "${ledger_android_source}/*")
  foreach(file IN LISTS ledger_android_files)
    configure_file("${ledger_android_source}/${file}" "${ledger_android_package}/${file}" COPYONLY)
  endforeach()
  set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${ledger_android_gradle}")
  file(READ "${ledger_android_gradle}" ledger_android_gradle_contents)
  # These are two official endpoints for the same Maven Central repository.
  string(REPLACE "mavenCentral()"
    "mavenCentral()\n        maven { url = uri('https://repo1.maven.org/maven2/') }"
    ledger_android_gradle_contents "${ledger_android_gradle_contents}")
  file(WRITE "${ledger_android_package}/build.gradle" "${ledger_android_gradle_contents}
dependencies {
    implementation 'com.google.android.gms:play-services-auth:22.0.0'
}
")
  add_android_openssl_libraries(ledger)
  set_target_properties(ledger PROPERTIES
    QT_ANDROID_PACKAGE_NAME com.voidstates.ledger
    QT_ANDROID_APP_NAME Ledger
    QT_ANDROID_PACKAGE_SOURCE_DIR "${ledger_android_package}"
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
