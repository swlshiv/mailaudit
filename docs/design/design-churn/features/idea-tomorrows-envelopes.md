# idea-tomorrows-envelopes: Should the postal service's daily preview email show which envelopes land today?

**Set:** idea-tomorrows-envelopes | **Change size:** large | **Where:** both
**Mockups:** docs/design/design-churn/ideas/mockups/tomorrows-envelopes.html, docs/design/design-churn/ideas/plans/ingestion.md (its "Phase 2: mail-drop and tomorrows-envelopes, fleshed out" section, tomorrows-envelopes part; no -notes.md file sits beside the mockups)
**Already ruled or built:**
- `lost-mail-flags-use-order-date` (ruled, built): the 14 and 30 day warnings. A missed preview adds a line of evidence and leaves the warning rule as it is.
- `orphaned-mail-never-decides` (invariant): an unmatched envelope goes to Orphaned with its image. A match is only a suggestion.
- `photos-stay-out-of-the-ledger` (ruled, built): envelope images are photos. Their blobs stay out of the ledger JSON, and only ids sit inside.
- `sync-revamp-cloudflare` (ruled, built): the Worker is the server. Reading a preview's text and holding its images would run there, which that record does not cover.
- idea-mail-drop (a set, not built): this set needs mail drop's forwarding address before it can receive a preview.

**Question:** Should a daily preview of letter mail show which envelopes arrive today, and add a line of evidence to the late warning?

## Features
Each feature is one yes/no for the owner.
- **F1 Read the postal service's daily preview email** (tag: mail-preview): If yes, a second forwarding rule brings each morning's preview of envelope fronts in. Cost or catch: needs mail drop's address first. The preview covers machine-scanned letter mail only. Seen in: docs/design/design-churn/ideas/mockups/tomorrows-envelopes.html (morning card, "Expected today"). Overlaps: idea-mail-drop#F1.
- **F2 Expected-today card with envelope thumbnails** (tag: mail-preview): If yes, a morning card shows how many envelopes to expect, how many are matched, and their thumbnails. Cost or catch: the images are household mail, and the plan deletes unmatched images within 24 hours. Seen in: docs/design/design-churn/ideas/mockups/tomorrows-envelopes.html ("Expected today", thumbnails).
- **F3 Envelope image on its package** (tag: photo-viewer): If yes, a matched package shows its envelope image among its photos. Cost or catch: a matched image needs its own keep rule, since the plan deletes unmatched images within 24 hours. Seen in: docs/design/design-churn/ideas/mockups/tomorrows-envelopes.html (package detail with the envelope image).
- **F4 Suggest a seller from the return address** (tag: mail-preview; alternative to F5): If yes, the server reads the return-address text and suggests open shipped orders to match. Cost or catch: text reading on the server, which the first slice leaves out. Seen in: docs/design/design-churn/ideas/mockups/tomorrows-envelopes.html (unknown-envelope sheet: "Possible: Seller Brass Heron (shipped 11-17)?", Yes, Not sure).
- **F5 Pick the seller yourself from the envelope image** (tag: mail-preview; alternative to F4): If yes, you tap an unknown envelope, pick its seller, and the app learns that return address. Cost or catch: no text reading, so you do the matching. Seen in: docs/design/design-churn/ideas/mockups/tomorrows-envelopes.html (state: "First slice: pick seller").
- **F6 Missed previews count as evidence on the late warning** (tag: lost-mail-flag): If yes, each mail day with no sighting adds a line to the warning, such as "0 sightings in 11 mail days". Cost or catch: a line of evidence only. The threshold stays until a month of data measures it. Seen in: docs/design/design-churn/ideas/mockups/tomorrows-envelopes.html (sightings line in the warning).
- **F7 Send an unmatched envelope to Orphaned in one tap** (tag: orphaned-composer): If yes, an envelope that arrives unmatched goes to Orphaned with its image, in one tap. Cost or catch: the image is held in the pile until it is deleted. Orphaned mail never decides (`orphaned-mail-never-decides`). Seen in: docs/design/design-churn/ideas/mockups/tomorrows-envelopes.html ("Orphan it when it arrives").
