# A host migration resets phone storage

**Status:** open.

A move to Netlify or Cloudflare is on the table for faster deploys. Any new origin wipes both localStorage and IndexedDB on the phone. So each device needs a Backup + Photos, then a restore, to keep its data through the move. The user knows this and is relaxed about it. If the move happens, the user accepts the cost.

The Pages host has already changed once, on 2026-11-26 (commit caec870d (Pages links move to swlshiv.github.io), Pages host move commit), to swlshiv.github.io. That is a new origin, so the same rule applied to that move.

**Holds while:** the app is still served from GitHub Pages at swlshiv.github.io/mailaudit. A move to Netlify or Cloudflare closes this record.

## See also

- `every-origin-has-own-storage` — why a new host gives a new, empty ledger
- `storage-split-three-adapters` — what a Backup + Photos restore has to carry across
