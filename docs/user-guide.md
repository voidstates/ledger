# Ledger reference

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

## Command line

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

