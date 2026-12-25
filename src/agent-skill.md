---
name: ledger
description: Manage local Ledger finance workspaces from the command line.
---
Run `ledger --help`. Use `ledger summary --json` or `ledger list accounts --json` to inspect before changes. Select a workspace with `--workspace NAME`. Record amounts are integer cents; CSV amounts are decimal units. Use existing account/category IDs. `ledger add TABLE JSON` creates or updates a record with its ID. `ledger remove TABLE ID` deletes a record. Back up with `ledger backup /absolute/new-file.ledger --json` before bulk changes. Never restore or delete without the user's authorization. Restore retains a recovery copy. GUI and CLI cannot open the same workspace at once. Do not expose financial records to external services.
