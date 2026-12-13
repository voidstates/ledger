# Ledger

![Ledger showing a sample dashboard](share/screenshot.png)

Ledger is a native Qt Quick app for Omarchy and Windows. It stores financial records locally. On Omarchy, open it from **Super+Space → Ledger**.

- **Monthly Planning** forecasts fixed, variable, and one-time commitments. Set expected funds, generate recurring occurrences, edit expected amounts inline, track linked payments, and finalize or revise the plan. Create named plans for the same month, select a card to open its details, and use **Back to plans** to return to the cards. Use **Add income** inside a plan to forecast a named source with an optional expected date. Give each plan its own share of expected funds. The dashboard adds up the month’s plans, and recurring expenses are added once per month. Open the three-dot menu on a draft plan or expense to edit or delete it. Unlink related records before deleting a plan or expense with recorded payments.

![Ledger Monthly Planning with sample expenses](share/planning.png)

- **Transactions** and **Accounts & Wallets** track actual money movements, recorded exchange rates, refunds, transfers, and balances. Transfers and principal repayments stay outside expense totals. Use the Add button to create a record and its three-dot menu to edit or delete it. To record a planned expense, choose the monthly plan first and then the expense. Ledger fills the available payment details for you to review. For an income transaction, choose the plan and its named income entry. Linked receipts reduce the amount still expected. Choose **Loan & debt** as the transaction type to select an outstanding loan and record a repayment. Archive accounts referenced by financial records.
- **Recurring Expenses**, **Bills & Subscriptions**, **Budgets**, **Savings Goals**, and **Loans & Debts** each have their own pages. Budgets are independent of monthly plans. The reports page can export CSV.
- **Categories & Tags** manages income and expense categories, subcategories, and tags. Use a category’s three-dot menu to edit, reorder, archive, restore, or delete it. Use **Add category** inside transaction, budget, and planned expense forms to keep your work in progress. Select **Manage tags** to add, rename, or delete tags. Renaming or deleting a tag updates every transaction using it.
- **Settings** provides appearance preferences, data import, backup, and restore. Use **Load sample data** in an empty workspace to explore. Clearing a sample workspace removes the sample records and changes made while exploring.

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

## Build and install

```sh
bin/test
cmake --install build --prefix ~/.local
```

### Windows x64

Download **Ledger-Windows-x64** from a successful Windows run of the GitHub Actions **Test** workflow. Extract the full ZIP and open `ledger.exe`. Keep the supplied DLLs and plugin folders alongside the executable. If Windows reports a missing Visual C++ runtime, install the [Microsoft Visual C++ x64 Redistributable](https://aka.ms/vs/17/release/vc_redist.x64.exe).

To build locally, install Visual Studio 2022 with Desktop development with C++, CMake, and Qt 6.8 or later for MSVC x64. Run these commands from Developer PowerShell with Qt's `bin` directory on `PATH`.

```powershell
cmake -S . -B build -A x64
cmake --build build --config Release
ctest --test-dir build --build-config Release --output-on-failure
cmake --install build --config Release --prefix stage
windeployqt --release --no-compiler-runtime --qmldir src --include-plugins qsvg,qsvgicon stage/ledger.exe
```

To move your workspace from Omarchy to Windows, use **Settings → Export workspace backup** on Omarchy and **Settings → Restore workspace backup** on Windows.

The native executable embeds the finance rules and QML. It uses the desktop portal for file selection. The calculations store monetary amounts in integer minor units, and cross-currency conversion is rounded in C++.

Use `ledger --help` for headless commands. Existing `list`, `add`, `edit`, `remove`, and `budget` commands write to the same workspace as the desktop app. Use `ledger workspace --json` for the complete records, `ledger workspace report "Cash flow" --json` to read a report, and `ledger backup <path>` to save a local backup. `ledger restore <path>` replaces the active workspace.

File chooser behavior is adapted from the [Omacut portal picker](https://github.com/omacom/omacut/blob/master/src/portalfilepicker.cpp).
