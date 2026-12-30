# A split duo-ui job can stick in its flat pass

**What.** 2 of 4 runs of the split `duo-ui` job had one job stay in its flat pass for 47 to 60 minutes until a hand cancel (runs 51441945764, duo-ui run that hung in its flat pass and 51453567919, duo-ui run that hung in its flat pass, 2026-12-23, both before main's merge of the native composer work). The 16 jobs of the next two attempts did not (run 51467170623, duo-ui run of 16 split jobs). The cause is unknown: a cancelled job left no log, so a hang is not proven. A stuck step should end at the hang stop, and `gh run rerun <id> --failed` reruns that job. Whether the hang stop sees a stuck simulator test is unmeasured: simulator apps can run outside the step's process tree. A job it misses runs until GitHub's 6-hour limit. At the next stuck job, read its log first. If stuck jobs recur, use fewer jobs or one job again.

**Seen again, with logs (runs 52293596572, duo-ui run of the shared UI wait, and 52293596383, its twin run on the same commit, 2026-12-28).** Four jobs of 16 failed. Each part passed in the twin run.

- Part 2 stopped in `xcodebuild build-for-testing`, after "Prepare packages", before it had a simulator. GitHub's 6-hour limit ended it, not the hang stop.
- Part 5 waited 49 minutes for the app to go idle, then read "Unable to monitor event loop". Later cases found the closed window in the flat pass.
- Part 6 closed the hinge. The angle read 0, and the inner display stayed active for all 60 reads.
- Part 1 lost its test runner before the first test ("operation never finished bootstrapping"). Its hinge then stuck like that of part 6.

**The stuck close.** A second close after a boot can leave the angle at 0 with the inner display active for every read. Counted over the closed passes of the 24 job logs kept on 2026-12-30:

- The first close after a boot reached the outer display at read 1 each time, 26 of 26, the two restarted simulators included.
- The second close stuck in 5 of 24 jobs.
- Opening and closing again never freed the display, 0 of 4 rounds. A simulator restart did, 2 of 2. The second close after that restart stuck again in both jobs (163606090850 and 163606090930).
- In job 163606090930 the closed pass then ran 2 tests and both passed. Each checks the folded window's size itself (`requirePose` in `native/ManifestUITests/DuoWindowSupport.swift`).

`pose closed` in `scripts/ci-sim.sh` now closes once. When the pose is not reached, it restarts the simulator, prints a `ci-sim: warning:` line, and closes once more. A second miss fails the job with the last posture read.

The cause inside the simulator is still unknown. For now, rerun a job that still fails.

**Status:** open. It closes when a log names the cause and the fix lands.

**Decision:** `duo-ui-runs-on-pr-label`.
