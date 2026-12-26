# The stored sha waits for the apply

The app stores the remote sha only after it applies the pulled bytes. Storing the sha is this device's claim to hold the remote's bytes. The claim must be true when it is made, so the sha is stored last.

**Holds while:** `pull()` in `src/entry.jsx` returns the sha without saving it. `src/app.jsx` calls `acceptPull` only after `applyBackup`.

`pull()` returns the sha. `acceptPull()` stores it. The app calls `acceptPull()` after `applyBackup` has landed. This is the rule the whole conflict scheme rests on.

Storing the sha on arrival once let a failed apply leave a current sha over stale data. A failed apply could be a rejected payload, a merge that throws, or a generation guard that bails. The next push was accepted with no conflict, and it destroyed the other device's work. Auto-push makes this unattended, within 90 seconds.

The incident happened on the first day of real two-device use. It cost a check-in. `git log origin/data` has the receipt. Commit `87793de` (origin/data commit, copy of 38017ae) is byte-identical to `38017ae` (origin/data commit, older copy), six days older. It landed on top of a newer ledger with no conflict. Diff the blobs, not just the counts. Identical blobs are how you tell which device wrote what.

Failing to accept leaves the device merely behind. The next push then conflicts loudly. That is the direction this must fail in.

**No check:** the switch to the Worker retired group 35 and test 40.6, which pinned this. The web app keeps no sha and calls no `acceptPull`.

**Retired:** test 26.16 killed a pull that did not refresh the sha. It left with the Pull control on 2026-10-12.

When a sync bug is reported, check what the sha did. Do not check only what the merge computed. A pull that did not land must not license a push.

## See also

- `pushforce-sha-only-after-write` — the same rule reached through the force door.
- `stale-push-conflict-pull-two-tap` — the conflict this rule exists to raise honestly.
- `a-restore-is-not-local` — an operation that deliberately does not touch this sha.
