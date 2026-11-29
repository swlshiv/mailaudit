# An armed native Reset or Restore never lapses

**What.** The web disarms an armed Reset or Restore after 4 seconds. The native ask in `VersionsModel` (`Versions.swift`) has no timer, so it stays armed until Cancel or a closed panel. A later tap on the armed control runs it. A saved version is taken first. Found by reading. The gap closes when the native ask lapses as the web one does and a test pins it.

**Status:** open. No lane is briefed.

**Decision:** `armed-reset-takes-the-row`.
