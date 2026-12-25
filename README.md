![Ledger desktop dashboard](docs/desktop.png)

# Ledger

Personal finance, a little lighter. A local-first C++ / Qt Quick app for Omarchy with a responsive phone layout, illustrated finance icons, and a penguin companion. No account, network service, telemetry, or cloud is required.

![Ledger phone layout](docs/mobile.png)

## Use it

Open **Ledger** from the Omarchy launcher (`Super + Space`). Your Personal workspace starts empty. Add an account with its opening balance, create categories, then record transactions. Explore made-up data through **Workspaces & backups → Explore a demo**; this creates a separate workspace.

- Dashboard: account balances, monthly income, expenses, net savings, cash flow, upcoming bills, recent transactions, budgets, and savings goals.
- Monthly planning: income and expense forecasts compared with actual posted transactions.
- Transactions: dated income, expenses, same-currency transfers, notes, tags, search, CSV import/export, and editing.
- Accounts: multiple accounts and currencies. Currency totals stay separate. Choose the reporting currency at the top; account records can use any three-letter uppercase currency code.
- Categories: customizable icons and colors, parent categories, subcategories, and notes.
- Budgets: monthly category limits. The dashboard compares spending against each limit.
- Goals and debts: manually maintained savings progress and repayment balances. Debt balances reduce net worth.
- Bills: one-time, monthly, and yearly reminders. **Record payment** creates an expense today and advances the recurring due date; it never sends money. One-time bills disappear after recording payment. Undo reverses both changes together.
- Reports: six-month income and expense charts, current-month spending by category, and net worth.
- Workspaces: independent offline files, atomic saves, workspace locking, recovery backups, and session undo/redo.
- Desktop integration: live Omarchy palette, text size, language, and right-to-left layout. Rounded cards follow the requested visual reference; controls follow desktop rounding. English, Danish, and Arabic interface catalogs are included; untranslated error messages fall back to English.

Changes save immediately. Undo history is kept for the current session and resets when switching workspaces. Cancelling an entry discards the unfinished form; closing the app while the form is open asks first.

## Accounting rules

Amounts are stored as integer hundredths and entered with at most two decimal places, including currencies commonly displayed without decimals. This version does not implement currency conversion, exchange rates, bank connections, securities, interest amortization, or tax reporting. Transfers require the same currency on both accounts. Future transactions appear in the ledger but are excluded from posted totals until their date arrives.

Savings means income minus expenses; savings goals are manual progress trackers, not additional financial accounts. Account balances already include transfers. Debts are manual liabilities, so avoid also entering the same liability as a negative account if you want net worth to subtract it only once. Category reports and budgets currently count direct category assignments; parent categories organize the list but do not combine child spending. Multiple budget entries for the same category each compare against that category's spending.

## Files and backups

On Linux, data normally lives in `~/.local/share/ledger/`. **Workspaces & backups** shows the actual folder. Each workspace is a versioned JSON file. Preferences use `settings.ini`. `LEDGER_DATA_DIR` overrides the folder for tests and isolated demos.

Backups and CSV exports create new files and refuse to overwrite existing paths. Restore replaces the current workspace only after validation and saves the replaced workspace as `recovery-<id>.ledger` in the data folder. Backups are plain, unencrypted files. Keep copies in a private location. Files larger than 10 MB and collections over 20,000 records are rejected with an error; this is intended for personal-scale datasets.

CSV uses UTF-8, quoted fields, decimal amounts, ISO dates, and this exact header:

```csv
id,name,type,amount,account,destination,category,date,tags
```

Account and category columns contain IDs from the destination workspace. Use a JSON backup to move a complete workspace. CSV is for transactions between already configured workspaces, with existing IDs. Imports are all-or-nothing, validate every row, and reject duplicate transaction IDs.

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

## Build and install

The app uses C++17, CMake, and Qt 6 Core, Gui, Network, Qml, Quick, QuickControls2, Svg, and Test. On Omarchy these are supplied by the desktop's development packages. `bin/build` builds in `build/`; `bin/test` builds and runs the registered offscreen tests, including real-window interactions and headless CLI tests. Theme tests need permission to create temporary local sockets.

```sh
bin/build
bin/test
cmake --install build --prefix ~/.local
```

The local install places the binary, icon, desktop entry, and license in `~/.local`, with no system package changes. See [platform build notes](docs/platforms.md) for Windows and Android. The included upstream-style CI workflow expects a future `omarchy-pkgs` recipe; until that recipe is published, use `bin/test` locally. No package or release has been published.

## Command line for agents

The CLI runs without a display, returns JSON for data commands, and exits 0 on success or 1 on failure (errors also go to stderr). Close the GUI workspace before using it through another process.

```sh
ledger --help
ledger summary --json
ledger list accounts --json
ledger workspace Family --json
ledger add accounts '{"name":"Wallet","currency":"USD","amount":12500}' --json
ledger backup /tmp/ledger-backup.ledger --json
ledger export /tmp/ledger-transactions.csv --json
ledger demo Example --json
ledger summary --workspace Family --json
ledger skill install
```

`add TABLE JSON` creates a record, or updates the record identified by its `id`; record amounts are integer hundredths. Tables are `accounts`, `categories`, `transactions`, `plans`, `budgets`, `goals`, `bills`, and `debts`. `remove TABLE ID`, `restore PATH`, and `import PATH` use the same validation and storage as the GUI. `ledger skill install` installs the bundled agent guide into `~/.agents/skills/ledger/SKILL.md` and refuses to overwrite an existing guide.

## Design and license

The provided travel dashboard inspired the card composition, friendly palette, line icons, and penguin motif. The finance icons, app icon, and penguin illustration are original SVG artwork bundled with Ledger; the reference image is not shipped. The app starts from the Omarchy app scaffold and keeps its theme, translator, and offscreen test harness. MIT licensed; see LICENSE for the scaffold attribution.
