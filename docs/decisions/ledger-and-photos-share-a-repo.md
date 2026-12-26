# The GitHub data repo holds the frozen history and the photo source

The private repo `mailaudit-data` holds the frozen ledger history on branch `data`. It also holds the GitHub photo files on branch `main`, one file per photo, at `photos/<id>.<ext>`. That is the source of the one-time photo copy. Since the switch, no device writes the ledger there. Web photos go to the Worker, see `sync-revamp-cloudflare`. The repo has been archived read-only since 2026-11-28 16:11 CST. Reads still work; writes are refused.

**Holds while:** `photoName` in `src/photo-rules.mjs` names the photo files, and `REMOTE` in `src/entry.jsx` names the `data` branch.

**No check:** The repo's visibility and the data repo's setup are GitHub settings. No repo test reads them.

Privacy was the whole reason for two repos. A mailing label shows a delivery address. The ledger repo was public. That reason ended when the ledger repo went private.

The merge happened when `mailaudit` went public. The ledger had to leave it regardless. Before that, `mailaudit` held the ledger on its own `data` branch, which is why it had to stay private. Moving the ledger out let the source repo go public. `swlshiv.github.io` is one origin across every Pages project. So a key stored on that origin is exposed to every project there. See `token-sits-on-shared-origin`.

The GitHub 409 on rapid successive Contents writes was a reason too. It retired with the GitHub photo writes, see `photo-writes-wait-one-second`.

The web no longer writes to this repo. The Push control left the UI on 2026-10-12.

Source: the owner's word "Archive it", typed in chat 2026-11-28 16:11:04 CST (the grant); archived 16:11:14 CST; the owner confirmed it on waiting-page item 130 (archive the old data repo), answer a, 2026-11-28 17:00 CST.

Kind: process

Home: docs/decisions/sync-revamp-cloudflare.md

## See also

- `one-repo-for-both-halves` — why the source repo is public and holds no data.
- `token-sits-on-shared-origin` — why a key stored on the shared origin is exposed.
- `photo-branch-must-preexist` — the GitHub photo branch that the copy reads.
- `photo-sync-cannot-conflict` — why photo sync needs no sha at all.
