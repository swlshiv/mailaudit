# quiet-alerts: Which alerts should reach the owner at once, which should wait, and which stay quiet?

**Set:** quiet-alerts | **Change size:** very large | **Where:** native
**Mockups:** docs/design-churn/mockups/quiet-alerts-blind-1.html, docs/design-churn/mockups/quiet-alerts-blind-1-notes.md, docs/design-churn/mockups/quiet-alerts-blind-2.html, docs/design-churn/mockups/quiet-alerts-blind-2-notes.md
**Already ruled or built:**
- `lost-mail-flags-use-order-date` (built): the may-be-lost flag counts 14 days, and the refund-window flag counts 30 days, both from the order date.
- `ruled-head-one-advisory-entrance` (built): the one advisory line on the working screens shows sync cases only.
- `sync-revamp-cloudflare`: a failure must surface and never read as an empty list.

**Question:** Which alerts should reach the owner at once, which should wait for a morning note, and which should stay quiet?

## Features
Each feature is one yes/no for the owner.
- **F1 Three kinds of alert** (tag: alerts): If yes, the app speaks about likely lost mail, a sync that disagrees, and an overdue order, each with its reason and time. Cost or catch: the lost-mail kind reuses the existing flag; the other two need new checks and history. Seen in: docs/design-churn/mockups/quiet-alerts-blind-1.html, docs/design-churn/mockups/quiet-alerts-blind-2.html. Overlaps: orders-job#F7.
- **F2 Three fates for each kind** (tag: alerts): If yes, each kind goes right away, into the morning note, or never. Cost or catch: a settings screen per kind, and the sample defaults (14 days lost, 3 days overdue, 1 hour sync) need the owner's numbers. Seen in: docs/design-churn/mockups/quiet-alerts-blind-1.html, docs/design-churn/mockups/quiet-alerts-blind-2.html. Overlaps: F4 shows these as bands.
- **F3 Ten-day rehearsal week** (tag: alerts): If yes, the first screen is a ten-day clock, three days heard, a "Now" rule, then seven days ahead, with each alert a mark on it. Cost or catch: a bold new screen with no settings list, and a picture to learn. Seen in: docs/design-churn/mockups/quiet-alerts-blind-1.html. Overlaps: alternative to F4.
- **F4 Quiet line with three bands** (tag: alerts): If yes, one screen lists this week's alerts in three bands: right away, at the round-up, and kept quiet below a heavy line. Cost or catch: the bands are the settings, so each change is a move between bands. Seen in: docs/design-churn/mockups/quiet-alerts-blind-1.html, docs/design-churn/mockups/quiet-alerts-blind-2.html. Overlaps: alternative to F3.
- **F5 One morning note a day** (tag: alerts): If yes, everything not due at once goes into one note a day, at 8:00, or a short morning letter that pages back by day. Cost or catch: a daily timer or scheduled notice, whose cost must be stated in its record; an overdue order learned at 8:05 waits a day. Seen in: docs/design-churn/mockups/quiet-alerts-blind-1.html, docs/design-churn/mockups/quiet-alerts-blind-2.html.
- **F6 Quiet hours, lost mail may break through** (tag: alerts): If yes, nothing sounds from 21:00 to 07:00, except likely lost mail, which may break through on a switch. Cost or catch: held alerts wait until the hours end, and the hours need a stored setting. Seen in: docs/design-churn/mockups/quiet-alerts-blind-1.html.
- **F7 Tune from the alert** (tag: alerts): If yes, each alert offers "Worth hearing?" with "Yes" and "Tell me less", or on the rehearsal screen "Interrupt me for" and "Wait for the note". Cost or catch: each tap writes a setting, and the wording must match the fates in F2. Seen in: docs/design-churn/mockups/quiet-alerts-blind-1.html. Overlaps: F2.
- **F8 Kept quiet stays findable, with its reason** (tag: alerts): If yes, "1 kept quiet" opens the quiet rows, each with its reason and a "Tell me about these" control. Cost or catch: every held-back alert needs a stored reason. Seen in: docs/design-churn/mockups/quiet-alerts-blind-1.html, docs/design-churn/mockups/quiet-alerts-blind-2.html.
- **F9 Consequence line per setting** (tag: alerts): If yes, each kind shows what it would have done over the last 30 days, such as "would have spoken 2 times". Cost or catch: needs a log of alerts that were held back. Seen in: docs/design-churn/mockups/quiet-alerts-blind-1.html.
- **F10 Plain sentence behind each alert, with editable words** (tag: alerts): If yes, each alert opens to the one sentence that caused it, and the tinted words in that sentence can be changed. Cost or catch: template wording to keep up and translate. Seen in: docs/design-churn/mockups/quiet-alerts-blind-2.html.
- **F11 "Not sure" when sync has gone quiet** (tag: sync-status): If yes, when the last sync report is old, the alert reads "Not sure" with a Check now button, not "All is well". Cost or catch: needs a last-heard time for the sync. Seen in: docs/design-churn/mockups/quiet-alerts-blind-1.html, docs/design-churn/mockups/quiet-alerts-blind-2.html. Overlaps: orders-job#F9.
- **F12 Badge on the Alerts tab for lost mail only** (tag: lost-mail-flag): If yes, the Alerts tab shows a badge only for likely lost mail heard right away. Cost or catch: the badge keeps its meaning only if no other kind uses it. Seen in: docs/design-churn/mockups/quiet-alerts-blind-1.html. Overlaps: F1.

## Also drawn
- **Bell on each row** (tag: alerts): If yes, a bell on each alert changes that alert's fate; a note takes the row's place with Undo or OK, and the row moves only on OK. Seen in: docs/design-churn/mockups/quiet-alerts-blind-2.html.
- **Alerts screen with no tab bar** (tag: alerts): If yes, the alerts screen has no tab bar, so the alerts and their settings share one screen. Seen in: docs/design-churn/mockups/quiet-alerts-blind-2.html.
- **Timing sheet** (tag: alerts): If yes, a Timing sheet holds the quiet hours and the morning-note time, and opens from a moon button. Seen in: docs/design-churn/mockups/quiet-alerts-blind-1.html.
- **Two pages on the open Duo** (tag: alerts): If yes, on the open Duo the alert list sits on the left page and the detail on the right, and the Rules page puts the kinds on the left and timing on the right. Seen in: docs/design-churn/mockups/quiet-alerts-blind-1.html.
