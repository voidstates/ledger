# Neon Bento desktop and mobile reference implementation

The desktop UI follows the supplied HTML compositions: a 240px white sidebar with eight routes, a contextual toolbar, a constrained content column, asymmetric neon summary grids, compact financial rows, account pockets, dark goal/debt/report cards, and dedicated entry presentations. All values come from the existing workspace. No demo data is inserted during normal use.

The shared C++ finance, persistence, backup, CSV and local TLS sync implementations remain unchanged. Existing plan completion, category types, subcategories, icons, colors, tags, loan progress and currencies are retained. Transaction currency is derived from its account, including LKR while another reporting currency is selected.

The reference includes illustrative features that do not exist in the current backend: AES-256 storage, encrypted backups, biometric locking, automatic bank payments, exchange-rate conversion, account APY/institution fields, transaction times and custom budget reset cycles. The interface describes working behavior accurately rather than activating placeholder controls. Plan dates and actual bill recurrence options remain available. Local device sync remains opt-in.

Desktop typography and icon resources are fully offline. The additional icon subset has a separate family name and maps glyphs from the exact bundled font, avoiding fallback-font collisions. Cards and rows use clean borders and flat fills.

Validation: 34 passing local regression checks cover desktop entry, account icons and goal saving, colored transaction modes, full dates, category pickers, planned completion, resize-safe unsaved drafts, local sync and mobile compatibility. Twenty-seven desktop captures cover all eleven routes at 1320px, principal routes at 1000px, and eight entry forms; the empty welcome screen is captured separately. Captures use isolated fictional workspaces.

[Overview](desktop-reference/overview.png) · [Welcome](desktop-reference/welcome.png) · [Plan](desktop-reference/monthly-plan.png) · [Activity](desktop-reference/transactions.png) · [Accounts](desktop-reference/accounts.png) · [Bills/debt](desktop-reference/bills-debt.png) · [Budgets/goals](desktop-reference/budgets-goals.png) · [Reports](desktop-reference/reports.png) · [Settings](desktop-reference/settings.png)

The mobile implementation includes the supplied welcome, overview, monthly plan, activity, accounts, goals, bills/debt, reports, settings and category compositions. Seven icon-only dock destinations remain reachable at narrow widths. The same responsive entry form serves desktop and mobile, with transaction color coding, icon selection, dates, real category/account choices, record deletion, and Android amount entry. Twenty-four additional warning-free captures cover every route at 390px, five routes at 320px, and eight entry forms. See [mobile evidence](mobile-reference/validation.json).

Icon selection is available only for Account and Loan entry forms on both platforms. Transaction, Upcoming, Bill/Subscription, Goal and Category forms omit the selector and preserve existing saved icons. Android forms also reveal the focused field after keyboard resizing.

Desktop navigation uses one short opacity transition instead of overlapping page fades and per-card scale/fade effects. Pages load directly, so Ready means the actual view is ready. The loading indicator appears only after 180 ms and stops while hidden. Progress values animate independently of container width, keeping resizing responsive. Regression coverage includes rapid route changes, final-page visibility, steady cards and reduced-motion behavior.
