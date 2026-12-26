# The 13-minute hang after the suite summary is unexplained

**What.** The cause of the 13-minute hang is unmeasured, and so are the exit codes of the UTC and machine-zone runs. At `f956873` (L11f: GitHub-free photo, drain and restore copy; Sync row never reads) (L11f GitHub-free photo commit) the New York run printed its summary and "all green". It then stayed alive with no CPU use for 13 minutes, until it was killed by hand. The UTC and machine-zone runs were stopped by hand just after their summaries. The gap closes when both are measured and recorded.

**Status:** open.

**Assigned:** the mailaudit coordinator session.

**Fix by:** 2026-12-01.

**Decision:** `suite-size`.
