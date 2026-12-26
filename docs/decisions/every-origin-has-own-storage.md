# Every origin holds a separate ledger

The file protocol, the local server, and the live Pages site are three separate origins: `file://`, `http://localhost:4173` and `https://swlshiv.github.io`. Each holds its own storage. The three ledgers cannot see each other. So data that seems to vanish when you switch is expected, not a bug. Moving between origins means Backup → restore. Photos need *Backup + photos*.
The live origin changed once, on 2026-11-26 (commit caec870d, Pages host move commit), to `https://swlshiv.github.io`.

**Holds while:** the live site answers at `swlshiv.github.io/mailaudit/`, and `dev-server.mjs` serves on port 4173 by default.

**No check:** A test would have to load two origins and see two separate ledgers. No test does.

## See also

- `shared-origin-needs-namespace` — the namespace rule inside one of those origins
- `file-protocol-works-locally` — why the file origin needs no server
- `storage-split-three-adapters` — the adapters that hold each origin's data
