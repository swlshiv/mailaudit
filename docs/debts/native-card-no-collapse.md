# A native package card does not collapse

**What.** A web package card starts closed when every copy is in, and a header tap opens or closes any card. The native card always shows every line, so finished packages keep their full height in the list. Draft PR 238 (Restyle step 8: search pill, filters and sort draft, lane handoff) does not add it. The gap closes when the native card collapses as the web card does, with `no-layout-shift-under-pointer` kept and a test that pins the starting state.

**Status:** open. No lane is briefed.

**Decision:** `native-parity-table`.
