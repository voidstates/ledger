# Ledger Neon Bento UI redesign

The requested redesign is implemented in the existing C++17 / Qt 6 Quick / QML / CMake project. Finance, storage, backup, and translation service implementations are unchanged.

## Screen inventory and implementation

| Screen group | Implementation | Existing actions retained |
| --- | --- | --- |
| Welcome | `WelcomePage.qml` | Enter the local workspace; no sample data inserted |
| Dashboard | `DashboardPage.qml` | Add accounts/transactions; open plan, bills, goals, reports, and backup |
| Add/edit transaction and records | `Main.qml` dialogs | Existing record validation and `saveRecord`; same transaction fields and IDs |
| Monthly plan | `PlanPage.qml` | Existing plan CRUD, month navigation, bill payment |
| Transactions/accounts | `ActivityPage.qml` | Search, native currencies, transfers, CSV import/export |
| Budgets/goals/bills/debts | `BudgetsPage.qml` | Existing limits, progress, CRUD, recurring payment behavior |
| Reports | `ReportsPage.qml` | Existing summaries and transaction CSV export |
| Categories/backup/workspaces | `BackupPage.qml` | Icons, colors, parent categories, tags, existing backups and workspaces |

The original eleven page routes are retained for compatibility with window tests and preview hooks. Welcome is an initial presentation state for empty workspaces. The white sidebar with black active pill and floating five-item mobile dock are `LedgerSidebar.qml` and `LedgerBottomBar.qml`. Mobile Reports and Backup links are on Home.

## Shared components

`LedgerStyle.qml` contains the palette, geometry, spacing tokens, and local FontLoader. The local `qmldir` declares the singleton. Reusable components are `LedgerLabel`, `LedgerButton`, `LedgerField`, `LedgerCombo`, `LedgerCard`, `LedgerBadge`, `LedgerProgress`, `LedgerRecord`, `LedgerStat`, `LedgerTabs`, `LedgerCashflow`, `LedgerEmpty`, `LedgerState`, `LedgerIcon`, `LedgerAmount`, `LedgerHeader`, `LedgerBrand`, `LedgerIconButton`, and `LedgerRing`.

Main loads the active screen asynchronously and shows a real loading state during view creation. View/font failures have an explicit error state. Backend errors remain visible in the window and form. An unreadable workspace shows an unavailable state instead of zero balances; the original file is preserved. The welcome view also reports a workspace-open error. Empty lists use actionable empty states rather than sample data.

The approved Neon Bento design removes all mascot and sticker artwork. Material Symbols Outlined supplies icon glyphs through a locally bundled font; legacy saved icon IDs retain their meaning. Plus Jakarta Sans renders headings and controls, and JetBrains Mono renders financial values and dates. Fonts, QML, and language catalogs are compiled into the app; no runtime downloads are required.

## Scope boundaries

At the initial redesign, no OAuth, Drive transport, report-file export, or recurring-plan copy service existed. Those remain unavailable. Version 0.2.0 replaces the disabled Drive placeholder with opt-in [local QR device sync](local-sync.md), including TLS, conflict review, and recovery copies. CSV export remains a working transaction export, clearly labelled as such.

The existing explicit CLI demo helper is preserved because business logic is unchanged; demo creation is removed from the production UI. Preview screenshots use isolated fixture folders. Normal launch reads the actual selected workspace.

## Validation

- Full existing finance, storage, locking, backup, CSV, CLI, theme, and translator regression suite.
- Finance, UI and TLS sync regression tests, with responsive desktop and mobile captures.
- Real-window tests for entering and saving a transaction on desktop and with the mobile keypad.
- Offline Welcome, bundled offline fonts, hide/show balance without data changes, safe search keyboard shortcuts, explicit over-budget text, and opt-in local sync.
- Each page reviewed at desktop and phone sizes; narrow tiled windows, dialogs, menus, empty states, longer translated copy, and right-to-left layout also reviewed.
- QML lint uses the local `qmldir`; the inherited `QQmlApplication.layoutDirection` type warning is known to the scaffold and works at runtime.
- Source diff checked to confirm `backend.*`, `theme.*`, and `translator.*` service files are unchanged.

Native Windows builds remain untested. Android APK packaging and emulator testing were added in the subsequent GitHub Actions build work; see `platforms.md`.
