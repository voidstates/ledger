![Ledger desktop dashboard](docs/desktop.png)

# Ledger

Personal finance, a little lighter. A local-first C++17 / Qt 6 Quick app with a bright bento interface, original sticker-style SVG illustrations, and an offline Figtree font. The same QML interface reflows for desktop, narrow tiled windows, and phone viewports.

![Ledger phone layout](docs/mobile.png)

Version 0.2.0 adds **QR local device sync**: open Backup & workspaces on your desktop, show a pairing QR code, scan it from Ledger on your phone, and approve on the desktop. Keep both apps open on the same Wi-Fi or hotspot. All saved workspaces sync in both directions without Google or a cloud service. See [local sync](docs/local-sync.md). A desktop graphics fallback also avoids startup aborts when OpenGL is unavailable.

Version 0.1.2 adds the category picker to Bills & subscriptions. Expense and shared categories show their stickers; selecting Record payment keeps the category on the expense transaction and future recurring bill.

The 0.1.1 update adds short card, sidebar, button and chart transitions; a saved **Reduce motion** preference; code-drawn Spotify, Claude, money, gym, swimming and grocery stickers; custom income/expense categories; category icons in entry selectors; an offline date calendar; and full dates on monthly plans. Use **Record transaction** on a planned item to confirm its real amount, account and date. The transaction and completion link save atomically; duplicate completion is blocked and Undo reverses both.

In **Categories**, use **Add category** and choose Income, Expenses, or Income and expenses. Select its sticker, color, parent, and tags in the same form. Existing categories remain available, including older categories without a type. No categories or financial records are added automatically.

## Open Ledger

Find **Ledger** with `Super + Space`. A new, empty workspace opens Welcome: choose **Start offline**, add an account with its opening balance, and begin recording transactions. Existing workspaces open with their actual financial data. The production UI never inserts demo records.

- **Home:** hide/show balances, native-currency account cards, income, expenses, monthly savings, net worth, six-month cash flow, upcoming payments, and budget/goal summaries. Reports and Backup are reachable from Home on mobile.
- **Monthly plan:** planned versus actual amounts, existing next-month forecasts, upcoming bill status, and locally recorded bill payments.
- **Transactions & Accounts:** search names/tags, record income or expenses, transfer between same-currency accounts, and use the existing CSV import/export.
- **Budgets & savings:** category limits with labelled over-budget amounts, savings goals, subscriptions, bills, loans, and debt progress. Recording a bill payment retains its existing behavior: create a local expense and advance the due date.
- **Reports:** net worth, monthly savings, savings rate, six-month cash flow, and the full spending-by-category breakdown.
- **Categories & Backup:** icons, colors, subcategories, tags, separate workspaces, JSON backup/restore, and CSV operations.

Google sign-in, encrypted Drive sync, report-file export, and recurring-plan copying were not implemented in the existing backend. The interface identifies these as unavailable; Google Drive is not used; local sync starts off until you enable pairing. The working export action is explicitly labelled **Export transactions (CSV)**. No remote account or network service is needed.

## Design and compatibility

The UI uses the requested white background, neutral `#F2F3F7` cards, dark `#16161A` outlines/text, orange/yellow/sky/mint/pink/violet accents, 24px cards, 16px fields, and pill buttons. Desktop has a dark sidebar with yellow selection. Mobile has Home, Plan, Add, Activity, and Budgets in the bottom bar. Swipe section tabs horizontally on phones to reach additional budget views. Interactive targets are at least 44px; controls expose accessible labels and visible keyboard focus.

Figtree is bundled unchanged as a variable TTF in the compiled resources, with weights 500–800 used by the interface. All app graphics are SVG source or framework drawing; no raster artwork or runtime image downloads are used. Documentation PNGs are screenshots made from isolated test fixtures.

The finance schema and integer amounts are preserved. Sync adds validated record merging, atomic incoming saves with recovery copies, a brief write lock while applying changes, and detection of stale forms. Undo history is cleared when incoming changes replace the active workspace; CSV behavior is preserved. No data migration is required. Omarchy language changes and right-to-left layout remain supported. The new palette and geometry intentionally use Ledger's design tokens rather than the desktop palette. English, Danish, and Arabic catalogs are included; existing untranslated backend errors fall back to English.

See [the UI implementation notes](docs/ui-redesign.md) for the screen/component inventory and validation details.

## Accounting and files

Amounts remain stored in integer hundredths and entered with up to two decimal places, including currencies that are often displayed without decimals. Every displayed account balance uses that account's currency. Reporting totals use the selected currency; currencies are never added together. Transfers require matching currencies. Future transactions remain in the transaction list but are excluded from posted totals until their date.

Savings = income − expenses. Net worth = current account balances − remaining debt. Goals and debt repayments are manually maintained progress trackers. Avoid representing the same liability as both a negative account and a debt if you want it subtracted once. Category budgets and reports use direct category assignments; parent categories organize records without aggregating child spending.

Linux data normally lives in `~/.local/share/ledger/`; Backup shows the actual folder. `LEDGER_DATA_DIR` selects an isolated folder for tests. Workspace files retain JSON schema version 1. Preferences remain in `settings.ini`.

Backups and CSV exports refuse to overwrite existing files. Restore validates the backup, saves a `recovery-<id>.ledger` copy in the data folder, and then replaces the current workspace. Local backups are plain, unencrypted files. The existing limits are 10 MB per workspace/import and 20,000 records per collection.

CSV uses UTF-8, quoted fields, decimal amounts, ISO dates, and this exact header:

```csv
id,name,type,amount,account,destination,category,date,tags
```

Account and category columns contain IDs that must already exist in the destination workspace. Use a complete JSON backup to move all workspace data. CSV imports are validated as a whole and reject duplicate transaction IDs.

## Keyboard

| Shortcut | Action |
| --- | --- |
| Ctrl+N | Add a record in the current section |
| Space | Add a transaction outside text fields |
| Ctrl+Z / Ctrl+Shift+Z | Undo / redo outside text fields |
| Ctrl+B | Back up the current workspace |
| Ctrl+1 / Ctrl+2 / Ctrl+3 | Overview / transactions / reports |
| F1 / Ctrl+? | Show shortcuts |
| ? | Show shortcuts outside text fields |
| Ctrl+Q / Ctrl+W | Quit / close |
| Q | Quit outside text fields |

Edits save through the existing backend. Undo history is session-local and resets when switching workspaces. Closing with an open entry form asks before discarding it.

## Build, test, and install

Requirements: CMake, a C++17 compiler, and Qt 6 Core, Gui, Network, Qml, Quick, QuickControls2, Svg, and Test.

```sh
bin/build
bin/test
cmake --install build --prefix ~/.local
```

`bin/test` runs the finance regression tests, theme/translator/catalog tests, the real offscreen window, headless CLI, offline Welcome, font loading, balance privacy, mobile keypad entry, safe search shortcuts, over-budget text, and the disabled sync state. Temporary Unix sockets must be allowed for the theme fixtures.

For QML checks, include the local singleton module:

```sh
/usr/lib/qt6/bin/qmllint -i src/qmldir --unqualified disable src/*.qml
```

The local install adds the binary, launcher entry, icon, app license, and Figtree license under `~/.local`. Native Windows and Android packaging status is described in [platform build notes](docs/platforms.md). Phone viewport checks on Linux do not constitute an Android device test. The upstream-style CI workflow still expects a future `omarchy-pkgs` recipe; the local test suite is the verification available here. Signed Android Bento preview builds are available through the `Android Bento APK` workflow on `android/bento-preview`. This preview installs separately from older Ledger APKs. See [platform build notes](docs/platforms.md) for requirements and limitations.

## Existing command line

The CLI is unchanged, works without a display, emits JSON for data commands, and exits 0/1. Close a workspace in the GUI before opening it in another process.

```sh
ledger --help
ledger summary --json
ledger list accounts --json
ledger list transactions --workspace Personal --json
ledger backup /tmp/my-ledger-backup.ledger --json
ledger export /tmp/my-ledger-transactions.csv --json
ledger skill install
```

Existing `add`, `remove`, `restore`, `import`, workspace, and explicit CLI demo commands retain their prior behavior. CLI record amounts use integer hundredths. The bundled agent guide installs to `~/.agents/skills/ledger/SKILL.md` without overwriting an existing guide.

## Credits and license

Ledger's illustrations, mascot poses, and icons are original SVG source. The app retains its Omarchy scaffold attribution in LICENSE. App code and artwork are MIT licensed. Figtree is by the Figtree Project Authors and is redistributed unchanged under the SIL Open Font License: [official source](https://github.com/google/fonts/tree/main/ofl/figtree), [bundled license](src/fonts/OFL.txt).
