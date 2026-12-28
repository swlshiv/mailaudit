# Overlay panels take the paper fill

**Status:** ruled. Owner ruling, page item 63 a, 2026-11-18 21:56 CST: confirm the paper fill, for the web's Sorted by and History panels. Option b, overrule it (panels stay with no fill), is not chosen. Began as an orchestrator default, 2026-10-11. Built. It follows the owner's "Fix both" on press movement, which made disclosure panels overlay the list (`motion-disclosure-panels-arrive`). An overlay with no fill shows the list rows through it.

An overlay panel takes the paper fill. The owner confirmed it for Sorted by and History (item 63 a, 2026-11-18 21:56 CST). Other overlay panels carry it as the default, not owner-confirmed. `paper` is the page colour in `shared/tokens.json`. A paper fill is opaque, so the list rows do not show through it. The option grids still read as raised, because their own cells paint a surface over the panel's rule.

Kind: build

Plan: docs/decisions/head-panels-carry-paper-fill.md#the-open-edge-question (web)

**Holds while:** `panelWrap` in `src/app.jsx` sets `background: C.paper` with the padding and top border, and no other fill.

On the web, the Sorted by and Orders from grids sit open in the Filters popover (`ledger-tab-holds-options`), and each takes this fill.

## The open edge question

The old no-fill rule kept panels free of square, full-bleed edges, because every other filled surface here is a rounded inset card. The default uses `paper`, not `card`. It does not answer the edge point. Whether the square edges show with `paper` is unmeasured. The owner should check it on a screen. The owner confirmed the paper fill for Sorted by and History (item 63 a, 2026-11-18 21:56 CST).

The option grids still read, because `optGrid` paints `line` and each `optCell` paints `card` over it. The cells sit slightly raised against the page. The rule "do not reintroduce the fill" is superseded for Sorted by and History by the ruling above, and for other overlay panels by the default above.

**Mockup:** `docs/design/panel-paper-fill.html` drew a panel with and without the fill.

## See also

- `ruled-head-masthead-vocabulary` — the region thesis this rule protects.
- `ruled-head-range-picked` — the range panel that the default covers.
- `motion-disclosure-panels-arrive` — the overlay ruling that makes the fill needed.
