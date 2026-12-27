# Platform status

| Platform | What is implemented | Verification |
| --- | --- | --- |
| Omarchy / Arch Linux | Native Qt desktop app, live Omarchy integration, launcher installation | Built and tested here |
| Windows | Shared C++ backend and responsive Qt desktop UI; CMake executable target | Build tools are not available here; no EXE or installer has been produced |
| Android | Shared QML phone layout, touch controls, and Qt Android-aware executable target | Signed ARM64 preview built by `.github/workflows/android-bento.yml`; Android 15 x86_64 emulator smoke test accompanies each build |

## Windows

Use a Qt 6 desktop kit with the MSVC compiler, CMake, OpenSSL 3 development libraries, and the modules listed in README. In that kit's command prompt:

```powershell
cmake -S . -B build-windows -DBUILD_TESTING=OFF
cmake --build build-windows --config Release
```

The GUI executable is `build-windows/Release/ledger.exe` with a multi-config generator, or `build-windows/ledger.exe` otherwise. Package its runtime with the matching kit's `windeployqt`, including QML imports from `src`, the Qt OpenSSL backend, and the matching OpenSSL 3 runtime DLLs. A native Windows smoke test and installer remain necessary before describing Windows as supported. Linux-specific shell/socket fixture tests have not been ported to Windows.

## Android

The `Android Bento APK` GitHub Actions workflow builds a signed ARM64 APK using Qt 6.10.3, JDK 17, Android SDK 36, and NDK 27.2.12479018. It also builds an x86_64 debug APK. Its Android 15 emulator checks begin with Wi-Fi and mobile data disabled, exercise the local QR camera, then enable the emulator network to pair with an isolated desktop test peer and check changes in both directions. Package verification checks the signature, 16 KB ZIP alignment, app identity, native ABI, and a strict permission allowlist: INTERNET for opt-in local sync, CAMERA for QR scanning, and AndroidX's app-private signature permission. No shared-storage permission is requested.

The preview uses package ID `com.voidstates.ledger.bento` and launcher name **Ledger Bento Preview**. It installs alongside earlier Ledger builds and uses separate app-private storage. It does not migrate or overwrite their data. Android 9 (API 28) or later and ARM64 hardware are required. Native ARM64 hardware testing remains necessary.

Signing uses the dedicated `LEDGER_BENTO_KEYSTORE` and `LEDGER_BENTO_KEYSTORE_PASSWORD` repository secrets. The private key is never committed or uploaded as a build artifact. Retain the matching local key under `~/.local/share/ledger-build-tools/signing/` for subsequent preview updates.

To rebuild, push `android/bento-preview`, or run the workflow manually. Download the signed APK artifact after both jobs pass. The corresponding GitHub prerelease provides the APK directly without needing to extract an Actions artifact ZIP. The tested 0.2.0 build is [available here](https://github.com/voidstates/ledger/releases/tag/android-bento-preview-51984638626).

The UI changes below 760 pixels: cards stack, forms fit the viewport, the sidebar becomes a bottom bar with Home, Plan, Add, Activity, and Budgets. Reports and Backup are reached from Home. Android minimum window size restrictions are relaxed so the system keyboard can resize editors. The bottom tabs and transaction editor reserve the Android system-bar safe areas.

File operations currently accept local paths. Android system document-picker integration and file sharing are still unfinished. Use app-private paths for local operations; do not assume the desktop import/export flow provides a native Android picker. Google sign-in and Drive sync are unavailable. Local device sync uses the network permission and requests camera access when scanning a QR code. Android automatic cloud backup is disabled. See [local pairing and sync](local-sync.md) for setup and limits.

## Sri Lankan rupees

LKR is already in the reporting-currency selector on Linux and Android. Select **LKR** above the dashboard; enter **LKR** in the currency field when creating an account, budget, bill, or plan. New records default to the selected reporting currency. Transactions use their account's currency. Balances remain separate by currency; changing reporting currency does not perform exchange-rate conversion or relabel existing accounts. Automated tests verify LKR cents, reporting isolation from USD, and persistence after restart.

## Planning and category compatibility

Workspace version 1 remains supported. Plans optionally carry `date` (within `month`) and `transactionId`; month-only plans remain valid. A completion is a single atomic commit creating a normal transaction and linking it from the plan. Actual amount and date can differ from the forecast. The chosen account must use the plan currency. Repeated completion is rejected while its linked transaction exists. Removing that transaction reopens the planned item; Undo/Redo and local backups include both changes. Editing a plan preserves its link. CSV continues to use the existing transaction format.

Categories optionally carry `kind` (`income`, `expense`, or `both`). Older categories default to shared use. Income and expense categories are both created through Add category; there are no bulk setup buttons. Animation preference is stored with other local settings rather than financial data. Neon Bento uses locally bundled outlined Material Symbols and QML animations; no mascot artwork remains.

Short desktop windows use compact banners and summary cards, grouped category actions, an explicit record count, a persistent main scrollbar, and scrollable sidebar navigation. Window minimum size is 320 × 380 on desktop; all eleven routes are also checked at 820 × 480 and 640 × 480. Entry dialogs compact when the keyboard reduces height, keep the focused field visible, and show the custom number pad only for amount entry when enough space is available. Android uses its numeric keyboard on shorter screens.

Bills optionally retain a category chosen in their entry form. Recording payment copies that category to the expense and preserves it when advancing recurrence. Existing uncategorized bills remain valid. This is tested through desktop and phone-width selection, save, reopen, payment, and recurring-payment undo.
