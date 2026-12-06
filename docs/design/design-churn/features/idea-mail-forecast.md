# idea-mail-forecast: Should a seven-day strip show which days should bring envelopes, as ranges learned from your own arrivals?

**Set:** idea-mail-forecast | **Change size:** medium | **Where:** both
**Mockups:** docs/design/design-churn/ideas/mockups/mail-forecast.html, docs/design/design-churn/ideas/plans/delight.md (its "Phase 2: mail-forecast and the-reveal, fleshed out" section, forecast part; no -notes.md file sits beside the mockups)
**Already ruled or built:**
- `duo-card-in-hand` (Card in Hand on the iPhone Duo, built): its past-transit page already lists late envelopes, oldest last, from the 14 day usual transit. The running-late shelf here overlaps that page.
- `lost-mail-flags-use-order-date` (ruled, built): the 14 day amber and 30 day red warnings. The forecast reads this threshold and adds no second rule.
- `orderwand-csv` (the CSV schema): the file has an order date and a shipping status, and no ship-date column. A forecast starts from the order date.
- `check-in-time-field` (plan, built): each line keeps its last check-in time. That gives the received dates the transit ranges need.
- `stamped-package-hides-lost-flag` (ruled, built): a stamp hides the warning. A claimed or refunded package leaves the forecast.
- `orphaned-mail-never-decides` (invariant): orphaned mail never matches an expected envelope.

**Question:** Should a seven-day strip show which days should bring envelopes, as ranges learned from your own past arrivals?

## Features
Each feature is one yes/no for the owner.
- **F1 Seven-day strip of expected envelopes** (tag: forecast): If yes, a strip above the list shows each day's likely card count, solid for likely days and faded for the spread. Cost or catch: ranges come from past order-to-arrival gaps, and the strip shows only after about 20 deliveries. Seen in: docs/design/design-churn/ideas/mockups/mail-forecast.html (week strip: "Wed 3", "Thu 2–4" faded).
- **F2 Tap a day to see its expected packages** (tag: forecast): If yes, a day opens to its packages, with seller, card count and cost. Cost or catch: seller names come from the order data already held. Seen in: docs/design/design-churn/ideas/mockups/mail-forecast.html (day opened: "Seller A, 6 cards").
- **F3 Running-late shelf for packages past their range** (tag: late-shelf): If yes, a package past its expected range moves to a Running late shelf before the lost-mail warning appears. Cost or catch: the iPhone Duo's past-transit page already does this (`duo-card-in-hand`), so this brings the idea to the web and the list. Seen in: docs/design/design-churn/ideas/mockups/mail-forecast.html (late shelf: "Seller D, 3 cards… 9 days late").
- **F4 Week total of cards on the way** (tag: forecast): If yes, the strip shows the number of cards still on the way this week and their value. Cost or catch: value is a sticker sum, read against the basis in `cost-basis-excludes-ship-and-tax`. Seen in: docs/design/design-churn/ideas/mockups/mail-forecast.html ("14 cards on the way").
- **F5 Today reads All in, or what is still out** (tag: forecast): If yes, today's line reads "All in", or "2 still out, due by Sat". Cost or catch: none beyond F1. Seen in: docs/design/design-churn/ideas/mockups/mail-forecast.html ("All in", "due by").
