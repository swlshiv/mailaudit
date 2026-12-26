# A session can restate CI run results it has not read

**What.** On 2026-11-29 a lane sent facts for an owner question from its compaction summary, without reading the job logs again. Two were wrong. Run 46227314997 (CI run of 2026-11-28, head f8b98b8e (Hold the running head's 10pt floor in points at every text size)) had one flagged try and one timed-out try, not two flagged tries. Of three 2026-11-22 runs named, only 45025121981 (CI run of 2026-11-22, same flag) showed the same flags. Triage read the logs and corrected both before the question went to the owner. Nothing checks that a cited run was read. The gap closes when a check does, or when a brief for an owner question must quote the log line of each run it cites.

**Status:** open.

**Assigned:** the mailaudit coordinator session.

**Fix by:** 2026-12-01.

**Decision:** none.
