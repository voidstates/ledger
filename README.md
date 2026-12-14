# Ledger

![Ledger showing a sample dashboard](share/screenshot.png)

Ledger is a local-first personal finance app for **Windows x64**, **Omarchy / Arch Linux x64**, and **Android ARM64** in preview. Create monthly plans, record what you actually receive or spend, and see how far you are from your goals. Your financial records stay in a local workspace.

## What you can do

Ledger uses a green dark palette across platforms. On Android, the home screen puts the available balance, monthly totals, and upcoming payments above a fixed navigation bar with quick access to planning, reports, and adding transactions.

- **Plan a month.** Create multiple named plans for the same month. Open a plan card to forecast expected income and fixed, variable, or one-time expenses. Generate recurring commitments, edit amounts inline, and finalize or revise the plan.
- **Track money as it moves.** Record income, expenses, refunds, and transfers across accounts and currencies. Choose a monthly plan and a named expense or income entry to autofill the available details. Linked partial payments and receipts update the remaining amount.
- **Manage loans and debts.** Select **Loan & debt** in Add Transaction to see outstanding balances, choose a loan, and record a repayment.
- **Budget, save, and review.** Set category spending limits, track savings goals, manage bills and subscriptions, and export reports as CSV.
- **Organize and back up.** Manage categories, subcategories, and tags. Export and restore a local workspace backup. Use **Load sample data** in an empty workspace to explore.

![Ledger Monthly Planning with sample expenses](share/planning.png)

## Download and install

Get the current Windows and Linux packages from [GitHub Releases](https://github.com/voidstates/ledger/releases/latest).

- **Windows x64.** Extract the Windows ZIP and open `ledger.exe`. Keep the DLLs and plugin folders alongside it. If Windows reports a missing Visual C++ runtime, install the [Microsoft Visual C++ x64 Redistributable](https://aka.ms/vs/17/release/vc_redist.x64.exe).
- **Omarchy / Arch Linux x64.** Install the Arch packages `qt6-base`, `qt6-declarative`, and `qt6-svg` if needed. Extract the Linux archive into `~/.local` and open Ledger from **Super+Space → Ledger** on Omarchy.

```sh
mkdir -p ~/.local
tar -xzf Ledger-1.11.0-linux-x64.tar.gz -C ~/.local
```

### Android preview

Download the signed APK from [Ledger Android releases](https://github.com/voidstates/ledger/releases?q=tag%3Aandroid-v) on an ARM64 device running Android 9 or later. Open it in Files to install. In Ledger, use **Settings → Update Ledger** to open the Android releases in your browser and download a newer version.

Before moving from the original debug-signed 1.10.0 preview to the signed release, export a workspace backup and verify you can find the JSON file. Android requires a one-time uninstall for that signing-key change. Install the new release and restore the backup. Subsequent releases signed with the same key can install over it.

Ledger stores records locally. To move a workspace between devices, use **Settings → Export workspace backup**, copy the JSON file, and use **Settings → Restore workspace backup** on the other device. Restoring replaces the active workspace.

## Existing Ledger data

The first use of the expanded workspace reads transactions and category budgets from the previous `ledger.json` file. On the first save, Ledger writes them to `workspace.json`. The previous file is kept intact. On Linux, both files are in `~/.local/share/ledger/` by default, or under `XDG_DATA_HOME` when configured. On Windows, they are in `%LOCALAPPDATA%\ledger\`. Set `LEDGER_DATA_DIR` to use a different data folder. Older transactions share an **Imported ledger** account because the previous app did not track accounts.

Reminders are shown in Ledger. Explicitly configured automatic transactions are checked when Ledger opens. Reconciliation compares a statement balance with the recorded balance on that date. Set the base currency before entering records.

## Keyboard shortcuts

| Shortcut | Action |
| --- | --- |
| Ctrl+N | Add a transaction |
| Ctrl+Shift+C | Add a category |
| Ctrl+P | Open Monthly Planning |
| [ / ] | Change month in Monthly Planning |
| J / K | Move between expense groups in Monthly Planning |
| Ctrl+I | Add a commitment while editing a monthly plan |
| Ctrl+B | Open Budgets |
| Ctrl+S | Save an open record editor |
| Ctrl+Z / Ctrl+Shift+Z | Undo or redo a saved change outside text fields |
| F1 | Show keyboard shortcuts |
| Ctrl+Q / Ctrl+W | Close Ledger |

## Build from source

### Omarchy / Arch Linux x64

Build with CMake, a C++17 compiler, and Qt 6.10 or later.

```sh
bin/test
cmake --install build --prefix ~/.local
```

### Windows x64

To build locally, install Visual Studio 2022 with Desktop development with C++, CMake, and Qt 6.8 or later for MSVC x64. Run these commands from Developer PowerShell with Qt's `bin` directory on `PATH`.

```powershell
cmake -S . -B build -A x64
cmake --build build --config Release
ctest --test-dir build --build-config Release --output-on-failure
cmake --install build --config Release --prefix stage
windeployqt --release --no-compiler-runtime --qmldir src --include-plugins qsvg,qsvgicon stage/ledger.exe
```

### Android ARM64

Use [Qt 6.10 for Android](https://doc.qt.io/qt-6.10/android-getting-started.html), its matching Linux host SDK, JDK 17, Android SDK 36, build tools 36.0.0, and NDK 27.2.12479018.

```sh
"$QT_ANDROID_PATH/bin/qt-cmake" -S . -B build/android-arm64 -G Ninja \
  -DQT_HOST_PATH="$QT_HOST_PATH" \
  -DANDROID_SDK_ROOT="$ANDROID_HOME" \
  -DANDROID_NDK_ROOT="$ANDROID_HOME/ndk/27.2.12479018" \
  -DANDROID_SUPPORT_FLEXIBLE_PAGE_SIZES=ON \
  -DCMAKE_BUILD_TYPE=Debug
cmake --build build/android-arm64 --target apk
```

The APK is written under `build/android-arm64/android-build/build/outputs/apk/`. For a release, use `-DCMAKE_BUILD_TYPE=Release`, then run Android’s `apksigner` with the Ledger release keystore and verify the signature. Keep the keystore local and use it for every Android release. Android release tags use the `android-vX.Y.Z` format.

The native executable embeds the finance rules and QML. It uses the desktop portal on Omarchy and native file dialogs on Windows and Android. The calculations store monetary amounts in integer minor units, and cross-currency conversion is rounded in C++.

Use `ledger --help` for headless commands. Existing `list`, `add`, `edit`, `remove`, and `budget` commands write to the same workspace as the desktop app. Use `ledger workspace --json` for the complete records, `ledger workspace report "Cash flow" --json` to read a report, and `ledger backup <path>` to save a local backup. `ledger restore <path>` replaces the active workspace.

File chooser behavior is adapted from the [Omacut portal picker](https://github.com/omacom/omacut/blob/master/src/portalfilepicker.cpp).

## Google Drive setup

Google Drive is optional. Enable the [Google Drive API](https://console.cloud.google.com/apis/library/drive.googleapis.com) in a Google Cloud project for Ledger. Configure [Google Auth Platform](https://console.cloud.google.com/auth/overview) with the Drive application-data scope (`https://www.googleapis.com/auth/drive.appdata`), OpenID, and email. For an external app in Testing, add your Google account under **Audience → Test users**.

- **Windows and Linux**. Create a **Desktop app** OAuth client under **Clients**. Download its credentials JSON and select it from **Settings → Google Drive → Connect Google Drive**.
- **Android**. In the same Google Cloud project, create an **Android** OAuth client for package `com.voidstates.ledger`. The signed Ledger release certificate SHA-1 is `BB:46:06:75:C3:52:DD:6F:FE:F0:41:CE:C9:1F:7F:65:38:25:A9:3D`. Use **Settings → Google Drive → Connect Google Drive** on a phone with Google Play services.

Enter the same backup passphrase on every device. Ledger encrypts cloud snapshots before upload. **Back up now** creates a dated copy. **Sync now** exchanges revisions and asks which copy to keep if devices changed independently. Optional automatic sync checks for updates while Ledger is active. The local workspace stays available offline. Sign-in tokens and the passphrase stay in memory for the current session.
