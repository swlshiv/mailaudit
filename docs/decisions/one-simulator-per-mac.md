# Simulator boots and load follow the global machine rules

Kind: process

Home: docs/decisions/one-simulator-per-mac.md

**Status:** ruled. The owner ruled on 2026-10-26 at 16:35 CDT that the global load brake governs mailaudit. The owner ruled on 2026-10-28 at 02:31 CDT that simulator tests run through the shared `sim-test`.

**Holds while:** the global load brake and the `sim-lease` queue stay in force. Also, `bin/sim-test` in claude-settings still reuses a booted iPhone and shuts down only what it booted.

**No check:** The boot rule belongs to the shared simulator lease (bin/sim-lease in claude-settings). No hook named for it exists there.

Mailaudit's load and simulator rules come from the owner's global settings. This record keeps only the steps those rules do not cover.

## Global homes

- Load: `machine-load-brake`. It reads memory, free disk and, on the Mac, CPU load. It governs lane starts, running agents and heavy shell commands.
- Simulator boots, in `sweep-shuts-down-idle-simulators`: `simulator-boot-twin` (refuses a boot when an idle twin exists).
- Worktree removal: `when-a-worktree-may-be-removed`.

## Running tests on the simulator

Run simulator tests through `sim-test`, the shared tool at `bin/sim-test` in the claude-settings repo. Run it from the folder that holds the project: `sim-test <xcodebuild test args without -destination>`.

It takes the Mac-wide `sim-lease` queue itself before it boots a device, and gives the lease back after the shutdown. The queue and its load limit live in the claude-settings decision `sim-lease-tool`.

## Repo steps

These stay with the lane:

1. Do not create a simulator.
2. Batch simulator work into as few runs as possible.
3. When a lane start is refused, wait, then retry. Use a bounded wait. Never use an endless sleep loop.
4. Never end the turn while waiting.
5. If `sim-test` exits 1 without printing a `sim-test: using` line, no test ran. Read its error line: it names a wait that ran out (a lease or a lock) or a failed `simctl` call. Retry once after a bounded wait when a wait ran out or the error says the machine is busy. Never rerun in a loop.

No count of booted simulators stops a boot. The owner removed the cap of two on 2026-12-21 at 19:35 CST (`sim-lease-tool`, ruling 3).

## The Duo device

`sim-test` boots the Duo by default, and the lease queue clears the boot. The Duo is shared with degen. Never boot it with `xcodebuild -destination`: a guard refuses that. Fold it with `~/.local/bin/hinge`, never with Device Hub.

## See also

- `native-build-lanes` — the lanes that run on the simulator.
