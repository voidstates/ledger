# Platform status

| Platform | What is implemented | Verification |
| --- | --- | --- |
| Omarchy / Arch Linux | Native Qt desktop app, live Omarchy integration, launcher installation | Built and tested here |
| Windows | Shared C++ backend and responsive Qt desktop UI; CMake executable target | Build tools are not available here; no EXE or installer has been produced |
| Android | Shared QML phone layout, touch controls, and Qt Android-aware executable target | Phone viewport tested on Linux; no SDK/NDK/JDK or Android Qt kit is available here; no APK has been produced |

## Windows

Use a Qt 6 desktop kit with the MSVC compiler, CMake, and the modules listed in README. In that kit's command prompt:

```powershell
cmake -S . -B build-windows -DBUILD_TESTING=OFF
cmake --build build-windows --config Release
```

The GUI executable is `build-windows/Release/ledger.exe` with a multi-config generator, or `build-windows/ledger.exe` otherwise. Package its runtime with the matching kit's `windeployqt`, including QML imports from `src`. A native Windows smoke test and installer remain necessary before describing Windows as supported. Linux-specific shell/socket fixture tests have not been ported to Windows.

## Android

Use Qt Creator with a Qt 6 Android kit and its supported Android SDK, NDK, and JDK. Open CMakeLists.txt, select an Android kit, and configure with `BUILD_TESTING=OFF`. The `qt_add_executable` target allows the Qt Android toolchain to create the application library and deployment targets. Build and deploy with the kit's generated APK target.

The UI changes below 760 pixels: cards stack, forms fit the viewport, the sidebar becomes a bottom bar with Home, Plan, Add, Activity, and Budgets. Reports and Backup are reached from Home. This layout was checked at 390 × 844 on Linux; that is a layout check, not an Android device test.

Native Android document-provider integration, usable import/export through the system file picker, deployment metadata, signing, lifecycle/device tests, and release packaging remain necessary. Current file operations accept local paths, which works for Linux and desktop files but is not a finished Android file-sharing flow. No permissions to access the network are needed by Ledger's own code.
