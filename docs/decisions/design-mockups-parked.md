# Page-item mockups: parked, no ruling

Kind: process

Home: docs/decisions/design-mockups-parked.md

**Status:** parked, no ruling. Read 2026-12-26 14:05 CST, from the code at 4abe4564 (Name the app kind and its devices, and use the shared stop for a hung download). No quoted ruling names a page-item folder below, so each of those is parked. Each one is an open waiting-page item. The owner picked Find pill option a over b (page item 137, 2026-12-02 22:32 CST).

**Holds while:** no quoted ruling names a page-item folder below. A ruling that names one folder changes its state here.

## The folders

- `docs/design/page-item-178/` (owner page item 178: Duo, held tall, keys up, where Post sits). Two mockups, `docs/design/page-item-178/a.html` and `docs/design/page-item-178/b.html`, from commit eab75410 (Mockups for page items 178 and 179: Duo stacked poses). Built: none. The Duo draws side-by-side pages only, so the stacked pose is not built (debt `duo-stacked-poses-unbuilt`). Parked, no ruling.
- `docs/design/page-item-179/` (owner page item 179: Duo, laptop, keys up, where the search row sits). Two mockups, `docs/design/page-item-179/a.html` and `docs/design/page-item-179/b.html`, from commit eab75410. Built: none. Same debt as 178. Parked, no ruling.
- `docs/design/page-item-180/` (owner page item 180: package card header height). Two mockups from commit 290e6071 (Mockups for page item 180: package card header height): `docs/design/page-item-180/a.html` with an 88 pt header, `docs/design/page-item-180/b.html` with a 115 pt header. The first shows the header as the phone draws it. The second is not built. The Packages header in `native/Manifest/PackagesView.swift` sets neither height. Parked, no ruling.
- `docs/design/page-item-182/` (owner page item 182: composer name field and Save on the Duo). Two mockups from commit 891bc7a7 (Mockups for page item 182: composer name field and Save on the Duo). Built: none. The card name field still scrolls out of view under the keys (debt `native-composer-name-under-head`). Parked, no ruling.
- `docs/design/find-pill-centring/a-as-built.html` (option a, the Find pill text centring as built). Built: `native/Manifest/FindPill.swift`, where the text inset sets the centring. The centring test is in `native/ManifestUITests/FindPillUITests.swift`.
- `docs/design/find-pill-centring/b-raised.html` (option b, the text raised about 1.3 pt). Not picked: the owner chose option a (page item 137).

## What this record does not cover

- The design churn folder `docs/design/design-churn/`. Its record is `design-churn-directions`.
- Built designs in other folders under `docs/design/`, such as `duo-hand-*`. This record does not judge them.
