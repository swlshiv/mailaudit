# A split duo-ui job can stick in its flat pass

**What.** 2 of 4 runs of the split `duo-ui` job had one job stay in its flat pass for 47 to 60 minutes until a hand cancel (runs 51441945764 and 51453567919, 2026-12-23, both before main's merge of the native composer work). The 16 jobs of the next two attempts did not (run 51467170623). The cause is unknown: a cancelled job left no log, so a hang is not proven. A stuck job ends at its 60-minute cap, the run reads red, and `gh run rerun <id> --failed` reruns that job. At the next stuck job, read its log first. If stuck jobs recur, use fewer jobs or one job again.

**Status:** open. It closes when a log names the cause and the fix lands.

**Decision:** `duo-ui-runs-on-pr-label`.
