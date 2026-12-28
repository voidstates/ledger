# Record ordering and Monthly plan

Desktop and mobile lists show the latest record dates first, then the saved time within the same day. New records retain an ISO UTC creation timestamp; edits preserve it. Older records without times use reverse saved insertion order for same-day ties. Loans without a due date sort by creation time. The date-first order also applies to Home upcoming payments.

Monthly plan has no Categories card. Pending entries appear first; completed plans and recorded bill payments appear below them, sorted newest first within their group. Completed entries use a pale-green background and an explicit Completed label. Removing a linked transaction returns its plan to the pending group. Recorded bill payments remain visible even after the recurring bill advances to its next due date.

The shared entry editor reads the original stored record before opening, so display-only sorting/completion fields never enter saved records or interfere with conflict checking.

Validation: 35 local regression checks, plus a separate real-window mobile calendar/plan-completion test. Coverage includes date/time ties, UTC midnight, legacy insertion order, timestamp preservation across edits, atomic completion, completed-item placement and color.
