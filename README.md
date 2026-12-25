# Mail Day Ledger

Mail Day Ledger tracks which TCGplayer card orders have arrived, using OrderWand CSV exports.

The app presents itself as MANIFEST.

**Live site:** https://swlshiv.github.io/mailaudit/

**Status:** live, on the web and as a native iPhone app.

**Audience:** developers who build, test or change this repo. The app's user is the owner.

## Build and test

Run these commands from the repository root.

```sh
npm ci
npm run build
npm test
npx playwright install chromium
npm run check:screens
```

CI runs these checks, in its own steps, from [`.github/workflows/checks.yml`](.github/workflows/checks.yml).

`npm run build` rewrites the committed `index.html`. For the design and the data rules, see [CLAUDE.md](CLAUDE.md).
