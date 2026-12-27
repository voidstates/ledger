# Ledger

**Personal finance, a little lighter.**

Plan your month, track spending, and build savings in a crisp Neon Bento workspace. Ledger is local-first, offline-ready, and built with C++17 and Qt Quick for Omarchy / Arch Linux and Android.

[**Download Android APK · 0.4.0**](https://github.com/voidstates/ledger/releases/download/android-bento-preview-52099502690/Ledger-Bento-Android-arm64-v8a.apk) · [Release notes](https://github.com/voidstates/ledger/releases/tag/android-bento-preview-52099502690) · [Build and install](#build-and-install) · [Local sync](docs/local-sync.md)

![Ledger's new desktop design](docs/desktop.png)

## One workspace for your finances

- **Dashboard:** balances, income, expenses, savings, net worth, cash flow, and upcoming payments.
- **Monthly planning:** full payment dates, planned versus actual totals, and a Record transaction action that records an actual payment and completes its plan together. Completed entries move below pending ones and turn pale green; the Categories card is removed.
- **Transactions and accounts:** income, expenses, same-currency transfers, search, and CSV import/export. Accounts keep their own currencies, including **LKR**.
- **Categories:** create income, expense, or shared categories from **Add category**, with colors, tags, and subcategories. Bills and subscriptions have a category picker too.
- **Budgets and savings:** labelled spending limits, savings goals, recurring bills, subscriptions, loans, and debt progress.
- **Reports and backups:** spending breakdowns, savings trends, separate financial workspaces, local backups, recovery copies, and undo/redo.

Records sort newest first by date and saved time on desktop and mobile. Older records without saved times keep reverse insertion order within each date. [Ordering details](docs/record-ordering.md).

A new workspace starts empty. Documentation screenshots use isolated demonstration data.

The complete 0.4.0 redesign removes mascot and sticker artwork. Plus Jakarta Sans, JetBrains Mono, and Material Symbols Outlined are bundled for offline use. The existing finance schema, storage, backup, and QR local sync behavior are preserved.

## Desktop and mobile, together

| Home | Monthly plan | Categories |
| --- | --- | --- |
| <img src="docs/mobile.png" width="230" alt="Ledger mobile dashboard"> | <img src="docs/plan-mobile.png" width="230" alt="Monthly planning on a phone"> | <img src="docs/categories-mobile.png" width="230" alt="Custom categories and icons"> |

The desktop has white navigation with a black active pill, a neon balance card, account pockets, and an obsidian savings card. Narrow tiled windows reflow. Android uses a floating black, icon-only dock for Home, Monthly plan, Activity, Accounts, Bills and debt, Goals, and Reports. Settings opens from Home; category management opens from Settings. Shared entry forms preserve drafts when the window changes size. Icon selection is available only when adding or editing Accounts and Loans.

The supplied desktop and mobile Neon Bento compositions use white cards, neon summaries, dark progress cards, and locally bundled typography and icons. **Reduce motion**, keyboard shortcuts, visible focus, and labelled controls are included. [Desktop implementation](docs/desktop-reference.md) · [Mobile screenshots](docs/mobile-reference/page-0-390.png).

## QR sync, without Google

1. Connect both devices to the same Wi-Fi or hotspot and open Ledger on both.
2. Desktop: **Backup & workspaces → Local device sync → Show pairing QR**.
3. Android: open the same page, tap **Scan desktop QR**, and approve pairing on the desktop.
4. Choose the matching workspace on each device. Saved changes sync in both directions while both apps remain open.

Pairing uses an expiring, single-use QR code, a pinned TLS identity, and desktop approval. Independent record changes combine; conflicting changes require a choice on the desktop. Ledger creates recovery copies before incoming changes replace local files. One paired desktop/phone link is supported. [Setup, merge rules, recovery, and limits →](docs/local-sync.md)

Sync starts off. No Google account, cloud server, analytics, or internet relay is required. Workspace files, backups, and recovery copies are unencrypted in app-private storage; TLS encrypts transfers. Active workspace, reporting currency, other device preferences, and unsaved forms stay local.

## Download and platform status

| Platform | Availability |
| --- | --- |
| Omarchy / Arch Linux | Native desktop app; build and install below. Launch **Ledger** with `Super + Space`. |
| Android | [Signed ARM64 APK](https://github.com/voidstates/ledger/releases/download/android-bento-preview-52099502690/Ledger-Bento-Android-arm64-v8a.apk), Android 9 or later. Launcher name: **Ledger Bento Preview**. |
| Windows | Shared source and CMake target; a new-design Windows installer and native verification are still pending. |

The Android preview uses its own package and storage alongside older Ledger packages. It does not automatically migrate legacy app data. Existing Bento workspace version 1 remains supported. Read the [upgrade notes](docs/new-design-upgrade.md) before replacing an older release, and the [platform notes](docs/platforms.md) for packaging details.

Google sign-in/Drive, recurring-plan copy, report-file export, and Android system document-picker/file-sharing integration remain unavailable in this preview. CSV transaction export and local path operations are available.

## Build and install

Requirements: CMake, a C++17 compiler, OpenSSL 3 development libraries, and Qt 6 Core, Gui, Network, Qml, Quick, QuickControls2, Svg, and Test.

```sh
bin/build
bin/test
cmake --install build --prefix ~/.local
```

The install adds the desktop binary, launcher entry, and icon. Close and reopen Ledger after updating. [Windows and Android build details →](docs/platforms.md)

## Verification

Desktop regression checks cover the finance model, responsive UI, and local sync. Checks cover finance operations, LKR, dates and planned payments, bills and categories, responsive desktop/mobile layouts, renderer fallback, real TLS pairing, two-way workspace changes, deletion, conflict handling, recovery copies, and stale forms.

The Android CI includes Android 15 x86_64 emulator checks for offline navigation and calendar, camera startup/cancellation, actual TLS pairing with a desktop test peer, an LKR account arriving on Android, a category synchronizing back to the desktop, and relaunch. ARM64 package, signature, permission allowlist, and 16 KB ZIP alignment checks run in CI. Physical camera decoding and actual phone Wi-Fi/hotspot pairing still need device testing.

[Accounting, files, shortcuts, and CLI](docs/user-guide.md) · [UI implementation notes](docs/ui-redesign.md) · [Sync details](docs/local-sync.md)

## License

App code is MIT licensed. Plus Jakarta Sans and JetBrains Mono are distributed under the SIL Open Font License; Material Symbols Outlined is distributed under Apache License 2.0. QR drawing uses Nayuki's MIT-licensed QR Code generator; Android camera decoding uses Apache-2.0-licensed JourneyApps ZXing; TLS uses OpenSSL. [Third-party notices](src/licenses/README.md) · [License](LICENSE)
