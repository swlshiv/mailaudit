# Mail Day Ledger

Mail Day Ledger tracks which TCGplayer card orders have arrived, using OrderWand CSV exports.

The app presents itself as MANIFEST.

**Live site:** https://swlshiv.github.io/mailaudit/

**Status:** live. The native iPhone client is installed on the owner's phone and still under active work.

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

CI runs its checks in [`.github/workflows/checks.yml`](.github/workflows/checks.yml). It does not run `npm test` as one step. It runs the app suite as three `node test/app.test.mjs` parts and the photo suite as its own job. Read that file for the full list of checks.

`npm run build` rewrites the committed `index.html`. For the design and the data rules, see [CLAUDE.md](CLAUDE.md).
