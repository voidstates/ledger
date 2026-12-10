# Ledger

![Ledger showing sample income, expenses, and balance](share/screenshot.png)

Ledger is a personal finance tracker for Omarchy. Record income and expenses in Sri Lankan rupees (LKR) and see the totals and balance across all recorded transactions. Select a transaction to edit or delete it. Undo and redo are available for saved changes during the current session.

Enter a description, a positive amount, and a date in YYYY-MM-DD format. Choose **Income** or **Expense** to set how the entry affects the balance. Entries are saved locally in `~/.local/share/ledger/ledger.json` by default. The file follows `XDG_DATA_HOME` when set.

## Keyboard shortcuts

| Shortcut | Action |
| --- | --- |
| Ctrl+N | Focus the transaction form |
| Ctrl+S | Save the transaction |
| Ctrl+L | Focus transaction history |
| Up / Down, Enter | Choose a transaction to edit |
| Ctrl+D | Delete the selected transaction |
| Ctrl+Z / Ctrl+Shift+Z | Undo or redo a saved change from outside the text fields |
| F1 / Ctrl+? | Show shortcuts |
| Ctrl+Q / Ctrl+W | Close Ledger |

## Build and install

```sh
bin/test
cmake --install build --prefix ~/.local
```

Open **Ledger** from the Omarchy launcher with **Super+Space**.

Use `ledger --help` for headless commands. Run `ledger list --json` to read the ledger from a script. Amounts in JSON are whole LKR cents. Run `ledger skill install` to make the bundled command reference available to coding agents.
