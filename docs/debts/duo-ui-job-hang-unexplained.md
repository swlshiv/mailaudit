# A split duo-ui job can stick in its flat pass

**What.** 2 of 4 runs of the split `duo-ui` job had one job stay in its flat pass for 47 to 60 minutes until a hand cancel (runs 51441945764, duo-ui run that hung in its flat pass and 51453567919, duo-ui run that hung in its flat pass, 2026-12-23, both before main's merge of the native composer work). The 16 jobs of the next two attempts did not (run 51467170623, duo-ui run of 16 split jobs). The cause is unknown: a cancelled job left no log, so a hang is not proven. A stuck step should end at the hang stop, and `gh run rerun <id> --failed` reruns that job. Whether the hang stop sees a stuck simulator test is unmeasured: simulator apps can run outside the step's process tree. A job it misses runs until GitHub's 6-hour limit. At the next stuck job, read its log first. If stuck jobs recur, use fewer jobs or one job again.

**Seen again, with logs (runs 52293596572, duo-ui run of the shared UI wait, and 52293596383, its twin run on the same commit, 2026-12-28).** Four jobs of 16 failed. Each part passed in the twin run.

- Part 2 stopped in `xcodebuild build-for-testing`, after "Prepare packages", before it had a simulator. GitHub's 6-hour limit ended it, not the hang stop.
- Part 5 waited 49 minutes for the app to go idle, then read "Unable to monitor event loop". Later cases found the closed window in the flat pass.
- Part 6 closed the hinge. The angle read 0, and the inner display stayed active for all 60 reads.
- Part 1 lost its test runner before the first test ("operation never finished bootstrapping"). Its hinge then stuck like that of part 6.

**The stuck close.** Three jobs ended with the second close at angle 0 and the inner display active for all 60 reads (330 to 430 s); job 163569518878 (the third, 2026-12-30) is one. In each log with a closed pass, the first close reached the outer display at read 1. Every pose that was ever reached was reached at read 1.

`pose closed` in `scripts/ci-sim.sh` now retries a stuck second close: a few short open and close rounds, then one simulator restart. Each retry prints a `ci-sim: warning:` line. It is unmeasured whether a new fold or a restart frees the display.

The cause on the runner is unknown. For now, rerun a job that still fails.

**Status:** open. It closes when a log names the cause and the fix lands.

**Decision:** `duo-ui-runs-on-pr-label`.
