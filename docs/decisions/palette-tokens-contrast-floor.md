# Every colour token meets a contrast floor

The app defines one fixed set of color tokens, each with a named role. Every token that carries information clears a 4.5 to 1 contrast ratio. The `palette-contrast` record holds the measured ratio for each token.

**Holds while:** `shared/tokens.json` defines each value in the table below, and `src/app.jsx` reads that file as `C`. The values are hex, except `shadow` and `scrim`, which are `rgba()`.

**Pinned by:** native/ManifestKit/Tests/ManifestKitTests/ControlPaintTokensTests.swift (its header names this rule).

| token | value | role | contrast |
|---|---|---|---|
| `paper` | `#F2E9DA` | the page | — |
| `card` | `#FCF6EA` | any raised surface; **the theme's "white"** | — |
| `ink` | `#332E3F` | primary text | 10.88:1 on paper |
| `inkSoft` | `#6E6379` | secondary text | 5.24:1 on card |
| `line` | `#DCCDB6` | rules, borders | — |
| `edge` | `#AB9D9B` | the edge of a card that floats with no scrim (the Filters popover and its tail) | — |
| `accent` | `#6F5CA6` | active controls, progress | 5.19:1 on card |
| `green` | `#2B7358` | received | 4.72:1 on paper, 4.54 on greenSoft, 5.28 on card |
| `greenSoft` | `#E6E7D7` | checked-row wash (gold-warmed) | ink on it 10.46:1 |
| `red` | `#A8443C` | missing money, destructive | — |
| `redSoft` | `#F4E4D9` | danger wash | red on it 4.76:1 |
| `manila` | `#EADBBA` | advisory background | — |
| `manilaInk` | `#695832` | text **on manila** | 5.04:1 on manila |
| `amber` | `#846008` | 14-day lost-mail warning | 5.33:1 on card |
| `gold` | `#C9A961` | ornament only (masthead rules, completed-package gild) — **never text** | 2.09:1 on card |
| `silver` | `#C4C3C0` | the empty half of a progress bar | fill on it 3.17:1 |
| `wax*` | five values | the seal's relief ramp, `<Seal>` only | — |
| `shadow` | `rgba(28,43,36,0.06)` | card shadows | — |
| `scrim` | `rgba(28,43,36,0.92)` | the photo viewer's backdrop | — |

Everything carrying information clears 4.5:1.

`green` is a reversible coordinator pick of 2026-11-28 18:29 CST. The old value, `#2E7A5E`, put the all-received footer line, "ALL ACCOUNTED FOR", below 4.5:1 on web and phone. `#2B7358` clears paper, greenSoft and card. The lighter `#2D765B` clears paper only, at 4.35:1 on greenSoft. On manila the new green gives 4.15:1, below the floor. No green text on manila was looked for, so that use is unmeasured.

Two values are load-bearing in a non-obvious way. Do not nudge them casually: `inkSoft` and `manilaInk`. The See also records give the reasons.

## See also

- `palette-contrast` — the measured ratio for every token in this table.
- `palette-gold-is-ornament-only` — the one token in this table that fails the floor on purpose.
- `palette-inksoft-and-manilaink` — two tokens from this table checked against their real surface.
- `palette-silver-stays-cool` — a token from this table chosen for contrast over warmth.
