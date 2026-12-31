# Build, test and deploy commands

Kind: build

Plan: docs/decisions/build-and-deploy.md#the-npm-scripts (web)

This file holds the npm scripts and what each asks. It also holds what the build writes, the deploy sequence, and the Pages queued-workflow quirk.

**Holds while:** `build.mjs --check` compares the whole committed `index.html` with the build of `src/`, and `checks.yml` never fetches the `data` branch.

## The npm scripts

```
npm install
npm run build         # -> index.html and native/ManifestKit/Sources/ManifestKit/rules.js
npm test              # behaviour suite, must be green before deploying
npm run serve         # optional local server on :4173
npm run check:build   # is the committed index.html the code in this repo?
npm run check:seed    # does the built page carry any ledger data?
npm run check:docs    # do the corpus's published numbers and paths hold?
npm run check:records # do the records' citations and fences hold?
npm run check:screens # screen verdicts in a real browser
npm run test:send-key # the send-key script's own test
npm run test:view-rules # the view rules' own test
npm run test:golden   # the golden files' own test
npm run test:fail-line # does each suite print its FAIL line when red?
npm run test:tests-for # the suite selector, and the suites that read the Swift, page, config and tool files, and run the hand tools
npm run check:golden  # do the golden files match what scripts/gen-golden.mjs writes now?
npm run check:rules   # is the committed rules bundle in step with src/?
npm run test:rules    # the contract tests for check:rules
npm run deploy        # build + test, then a branch holding only index.html and native/ManifestKit/Sources/ManifestKit/rules.js, pushed, with a PR to main
```

`scripts/gen-golden.mjs` is not an npm script. After a change to `src/view-rules.mjs`, run `node scripts/gen-golden.mjs` to rewrite the golden files. `npm run check:golden` fails until you do.

The `mutation-report` job in `checks.yml` starts on every non-draft run, and the shared action skips on a push or a schedule. On a pull request it mutates the lines the change adds and replays the defects in `.github/known-defects.json`. A defect no suite catches fails the job. `scripts/tests-for.mjs` tells it which suites cover a file. A mutant is caught only when its suite prints a line that starts with `FAIL`. Every suite prints `FAIL: <n> of <m> failed` when an assertion fails. A crash, a load error or a hang prints no such line. To add a defect, add an entry with the short hash of the commit that fixed it. The decision is `mutation-ci-report-and-replay` in claude-settings.

`scripts/send-key.mjs` is not an npm script. Run it with node and one argument. The argument `mac` opens the sync link on this Mac. The argument `iphone` shows a QR code for the iPhone. The key rules live in `sync-revamp-cloudflare`.

## What the build writes

`build.mjs` bundles `src/entry.jsx` with esbuild. It inlines the JavaScript into a self-contained `index.html`, with iOS home-screen-app meta tags. `index.html` is the build output, and it is committed to the repo. `build.mjs` also writes `native/ManifestKit/Sources/ManifestKit/rules.js`, the rules bundle the Swift client loads. It is committed beside `index.html`. When the bundle is stale, `check:rules` goes red. See `rules-run-in-javascriptcore`, why the bundle exists. GitHub Pages serves it at https://swlshiv.github.io/mailaudit/. The owner runs it as an iOS home-screen web app. `dev-server.mjs` is the optional static server behind `npm run serve`.

## iPhone screen pictures

`.claude/screens-ios.json` names the build, the app and the screens for `screen-check`, the shared tool of claude-settings. It runs on the owner's Mac, or on a GitHub Mac through `.github/workflows/screen-check.yml`. Start that workflow by hand, or add the label `iphone-ci` to a pull request. It boots its simulators with the claude-settings action `sim-boot` and uploads the pictures as the artifact `screen-check`. It is not a required check.

## ios-ship testflight

`ios-ship testflight tools/ios-ship.json --app Manifest` is the iOS fallback path, run on this Mac when the Mac install fails. The ruling is `native-ships-via-testflight`. CI ships through the same tool, as a manual dispatch of the `testflight` workflow, `.github/workflows/testflight.yml`. The shared tool runs `xcodegen generate`, archives Release for `generic/platform=iOS` with a UTC-minute build number, then uploads to App Store Connect. It does not run `npm run build`. Run `npm run check:rules` first. `--export-only` exports without uploading and is the proof run. The upload runs once and is never retried. The key file, key id and issuer id live in the ios-ship account file under ~/.config, off the repo, and are never read or printed. In CI the key comes from the repo secrets `ASC_KEY_P8`, `ASC_KEY_ID` and `ASC_ISSUER_ID`.

## Why check:build compares the whole page, and the Pages quirk

`check:build` compares the whole committed `index.html` with the build of `src/`. The page is built from `src/` alone, and it carries no ledger data (`the-public-seed`). So the whole page is a claim about this repo. The seed-stripping design is retired (`check-build-ignores-seed`).

A source change with no rebuild exits 1 and says "index.html is stale".

GitHub Pages serves from the main branch root. Quirk: if the Pages workflow sits Queued >10 min, do not re-run the same run. Cancel it, and push a trivial commit to start a fresh run.

`npm run deploy` builds, runs `check:seed`, and runs the suite. Then it makes a branch named `deploy/<YYYYMMDDHHMMSS>-<pid>` and commits only `index.html` and `native/ManifestKit/Sources/ManifestKit/rules.js` there. It pushes that branch and opens a pull request to main. If every step succeeded, it switches back to the branch you started on. When that PR merges, Pages deploys. You must commit source and doc changes yourself first.

## See also

- `check-build-ignores-seed`, why `check:build` compares the whole page.
- `check-seed-backstop-not-proof`, what `check:seed` can and cannot catch.
- `data-branch-setup`, the branch the ledger lives on. No build reads it now.
- `pages-queued-workflow-fix`, the record for the queued-run quirk.
- `rules-run-in-javascriptcore`, why the rules bundle exists and what it holds.
- `native-ships-via-testflight`, the ruling behind `ios-ship testflight`, and the build-number rule.
