# idea-say-it-back: Should each check-in be read back in plain words, and should a card name be spoken in to check it in?

**Set:** idea-say-it-back | **Change size:** medium | **Where:** both
**Mockups:** docs/design/design-churn/ideas/mockups/say-it-back.html, docs/design/design-churn/ideas/plans/access.md (its "Phase 2: Say It Back, fleshed out (with Speakable names as its base)" section; no -notes.md file sits beside the mockups)
**Already ruled or built:**
- `recent-checks-can-be-undone` (the recent-checks log): "Undo" reverses the newest entry. Built on web. The native half is open (ruled, unbuilt: `recent-log-unbuilt`).
- `no-layout-shift-under-pointer` (invariant): the read-back caption sits in a fixed-height slot, so nothing moves under the pointer.
- `no-native-dialogs` (invariant): the read-back uses no dialog. Whether the browser's microphone prompt counts is open.
- `envelope-names-match-normname` (ruled, built): typed names match after normalising apostrophes and case. A spoken name needs the same matching.
- `tally-pools-on-the-exact-name` (ruled, built): Tally pools by exact product name. A spoken name is for display and must not change that grouping.
- `saved-state-shape` (invariant): owner fixes to spoken names need a new stored field, so that step needs a ruling.
- `duo-card-in-hand` (Card in Hand on the iPhone Duo, built): finds a line by typing a name. A spoken name would be a second way in.

**Question:** Should each check-in be read back in plain words, on screen and aloud, and should you be able to speak a card name to check it in?

## Features
Each feature is one yes/no for the owner.
- **F1 Caption each check-in in plain words** (tag: read-back): If yes, after a tick a caption reads, for example, "Got it. Aether Bound Wanderer, return side. 1 of 4 from Tidepool Cards", with Undo. Cost or catch: the spoken name is made at load from the product name, so nothing is stored. Seen in: docs/design/design-churn/ideas/mockups/say-it-back.html (row checked: "Got it", "Undo").
- **F2 Speak each check-in aloud** (tag: read-back): If yes, the same caption is spoken, with speech on or off. Cost or catch: speech comes from the platform, and some browsers send audio to a server. The plan keeps speech off until turned on. Seen in: docs/design/design-churn/ideas/mockups/say-it-back.html ("speech on/off, off at first").
- **F3 Plain spoken names for cards** (tag: read-back): If yes, names are read without punctuation, and "//" is read as "return side". Cost or catch: a per-product name rule. Owner fixes to a spoken name need a stored field (`saved-state-shape`). Seen in: docs/design/design-churn/ideas/mockups/say-it-back.html (caption "Aether Bound Wanderer, return side").
- **F4 Hold the mic and say a card name to check it in** (tag: voice-input): If yes, you hold the mic button and say a name or a number such as "XYZ 112". One match is checked and said back. Cost or catch: needs speech recognition and a microphone prompt, which may count under `no-native-dialogs`. Seen in: docs/design/design-churn/ideas/mockups/say-it-back.html ("Listening… say a name or a number"; "hold to talk").
- **F5 Choose among several matches by number** (tag: voice-input): If yes, when a spoken name matches several lines, each line shows a number to say or tap. Cost or catch: the list must stay still under the pointer. Seen in: docs/design/design-churn/ideas/mockups/say-it-back.html ("Several matches" state).
- **F6 Counter mode on the half-folded iPhone** (tag: counter-mode): If yes, a phone folded half-open on a counter shows the list on the top screen, and big Got it, Next and Undo buttons below, with the last read-back in large type. Cost or catch: a new layout state; the iPhone Duo already has two pages (`duo-card-in-hand`). Seen in: docs/design/design-churn/ideas/mockups/say-it-back.html (state 4: "Fold on the counter", "Got it", "Next", "Undo").
- **F7 Open microphone in counter mode** (tag: voice-input; alternative to F4): If yes, the microphone stays open in counter mode only. Cost or catch: an always-listening mic, which the plan allows only in counter mode. Seen in: docs/design/design-churn/ideas/mockups/say-it-back.html (state 4: "An open mic, if the owner allows it, lives here only").
