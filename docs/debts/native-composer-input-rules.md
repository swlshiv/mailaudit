# The native envelope composer differs on input

**What.** Four differences from the web composer, in `native/Manifest/OrphanedView.swift` and `OrphanedModel.swift`. The card name field keeps system autocorrect, which can change a card name as it is typed. "Add as Typed" compares raw text, not normalized names, so a typed smart quote shows it beside the match. The note is saved untrimmed, and Return adds a line. Save reads "Save envelope" on an edit and gives no reason while off. The gap closes when each matches the web and a test pins it.

**Status:** open. No lane is briefed.

**Decision:** `envelope-names-match-normname`.

**Decision:** `native-parity-table`.
