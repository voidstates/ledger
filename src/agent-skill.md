---
name: ledger
description: Read and manage the native local Ledger personal finance workspace at the user's request.
---

Run `ledger workspace --json` for financial records, or use `ledger workspace report "Cash flow" --json` for a report. The old `ledger list --json`, `ledger add`, `ledger edit`, `ledger remove`, and `ledger budget` commands share the desktop workspace. See `ledger --help` for argument order.

Values in workspace JSON are integer minor units in the record currency. Consolidated reports use the configured base currency. Review written transactions against account movements and linked monthly commitments. Transfers, savings allocations, and repayment principal are handled separately from expenses.

Use `ledger backup <path>` to export a workspace and `ledger restore <path>` only when the user authorizes replacing the workspace. Treat transaction data and backups as private.
