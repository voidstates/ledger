---
name: ledger
description: Read and update the local Ledger personal finance app when the user asks to manage transactions.
---

Run `ledger list --json` to read balances and transactions. Amounts in JSON are integer LKR cents. Expense rows have negative cents.

- `ledger add income 2500.00 2026-12-10 "Freelance work" --json`
- `ledger edit ID expense 750.50 2026-12-10 "Groceries" --category "Food" --json`
- `ledger remove ID --json`

Run `ledger budget YYYY-MM --json` to see a month’s budget. Run `ledger budget YYYY-MM "Food" 15000 --json` to set a category limit. A limit of zero clears it.

Use transaction IDs from the listing. Supply positive amounts with a decimal point. Report errors from stderr. Edit or remove entries only as requested by the user. Share transaction data only with the user's explicit authorization.
