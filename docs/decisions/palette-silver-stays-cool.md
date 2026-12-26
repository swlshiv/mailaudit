# Silver must stay a cool grey

The `silver` token was chosen on looks, not on legibility. It was chosen for a struck-coin read, and it is the one cool value in the theme. The `line` colour it replaced measured better against the violet fill: 3.58:1, against 3.17:1 for `silver`. Both clear the 3:1 floor for graphical objects, so the trade is fair. If `silver` is ever revisited, it must stay **cool**. Every warm metal tested (pewter, deep parchment) fell below 3:1 against violet. The measured ratios are in `palette-contrast`.

**Holds while:** the `silver` token in `shared/tokens.json` is `#C4C3C0`, and it measures 3.17:1 against `accent`.

**Pinned in part by:** test/app.test.mjs:7813 (silver's contrast row). No test checks that silver stays cool.

## See also

- `palette-contrast` — the measured ratios behind this choice.
- `palette-tokens-contrast-floor` — the floor this token must clear.
