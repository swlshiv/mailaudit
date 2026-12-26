# The iOS app ships Mac first, TestFlight as the fallback

After each merge, this Mac installs a Release build of MANIFEST on the owner's phone over Wi-Fi or cable. `ios-ship install tools/ios-ship.json --app Manifest` does the install. If it fails for any reason, a manual dispatch of the `testflight` workflow, `.github/workflows/testflight.yml`, uploads the same commit to TestFlight. Each dispatch needs the owner's go.

**Status:** ruled. Owner ruling, 2026-10-22 19:40 CDT, for every app: when the phone is on Wi-Fi and the Mac can install, take that route, with TestFlight as the fallback. It amends the ruling of 2026-10-21 13:58 CDT, which shipped through TestFlight only. Owner ruling, 2026-11-08 19:38 CST, on the waiting page as item 65 a (TestFlight upload from CI): the upload runs from CI, and the holds on it are lifted.

Kind: build

Plan: docs/decisions/build-and-deploy.md#ios-ship-testflight (native)

**Holds while:** the shared `ios-ship install` command installs a Release build from `tools/ios-ship.json`, and `ios-ship testflight` archives and uploads from the same file. Also, the `testflight` workflow runs that upload from CI on a manual dispatch.

**Pinned in part by:** test/ci-wiring.test.mjs (items 25 to 34 and 53, the CI ship job). No test checks the Mac install or the manual-only trigger.

## The command

- `ios-ship testflight tools/ios-ship.json --app Manifest` runs `xcodegen`, archives Release for `generic/platform=iOS`, then uploads the archive to App Store Connect. The steps and flags are in `build-and-deploy`. It does not run `npm run build`, so check `npm run check:rules` first. The workflow does not run it either. Main's required checks run it in the `suite` job, see `.github/workflows/checks.yml`, and keep `native/ManifestKit/Sources/ManifestKit/rules.js` fresh.
- `--export-only` stops before the upload and keeps the export in a printed folder. It is the only proof run without an upload. The workflow's `dry` input passes it.
- On this Mac, `make testflight` runs the same upload as a local fallback, from a clean tree at origin/main. The tool is shared with the owner's Degen project.
- The upload runs once. Never retry it in a loop, and never re-dispatch the workflow in a loop.
- The App Store Connect key file, key id and issuer id are credentials. On this Mac they live in the ios-ship account file under ~/.config, off the repo. In CI they live in the repo secrets `ASC_KEY_P8`, `ASC_KEY_ID` and `ASC_ISSUER_ID`. Never read, copy or print the key, in either place. The optional `ASC_DEV_CERT_P12` (base64 of one .p12) and `ASC_DEV_CERT_PASSWORD` are credentials too, a signing key. Set both or neither. Never write them in the repo.

## The CI workflow

- `.github/workflows/testflight.yml` is the TestFlight fallback in CI. Its one trigger is `workflow_dispatch`, a manual dispatch. It runs on the `xcode-27` runner.
- Inputs: `apps`, default `Manifest`. `dry` passes `--export-only`, so a dry dispatch exports and does not upload.
- The workflow imports one stored Apple Development identity per run. The optional secrets `ASC_DEV_CERT_P12` (base64 of one .p12) and `ASC_DEV_CERT_PASSWORD` (its password) are set both or neither. With both unset, Xcode creates a certificate each run, and Apple caps development certificates per team.
- The signing team id comes from the repo variable `TEAM_ID`. `tools/ios-ship.json` holds no ID, and the job stops early when the variable is empty. The job installs a pinned xcodegen, as `milestone.yml` does, because the runner image has none.
- An upload runs only from main. ios-ship needs a clean tree, with HEAD equal to origin/main.
- The job checks out the branch tip when it starts, not the commit at dispatch. A merge during the wait for a runner then cannot fail the upload. A merge in the minute or two before ios-ship fetches main still stops the run, with nothing uploaded.
- The job runs ios-ship from the claude-settings `stable` folder that the runner downloads for a `uses:` step. It writes the App Store Connect key from the repo secrets into the runner's temp dir, ships, and then deletes the key in a step that always runs.
- Each dispatch needs the owner's go, dry and real alike: the macOS runner slots are shared. Minutes cost nothing while the repo is public, see `milestone-runs-full-suite`.

## The build number

- The build number is a UTC timestamp to the minute, set at archive time. It has 12 digits: year, month, day, hour, minute. The first archive got 202610211858 (first archive build number).
- `ios-ship` passes it as `CURRENT_PROJECT_VERSION` on the `xcodebuild archive` command line. So every target in the archive gets the same number.
- `CFBundleVersion` in `native/Manifest/Info.plist` is `$(CURRENT_PROJECT_VERSION)`. `native/project.yml` sets the default to 1 for builds that are not archives.
- `ITSAppUsesNonExemptEncryption` is false in the same file.

## The app icon

The archive holds `Assets.car` and `CFBundleIconName` AppIcon, from the catalog in `native/Manifest/Assets.xcassets`. The round-1 review found the catalog missing, which App Store Connect rejects. The icon is the master, see `assets-and-icons`. Checked on an archive of 2026-10-21 with `plutil`.

## The Mac route

- `ios-ship install` clones main, builds Release, signs it for development, and installs it with `xcrun devicectl device install app`.
- `tools/ios-ship.json` lists the one app, Manifest. It holds no ID. The team, key and phone IDs live in the ios-ship account file on this Mac, off the repo.
- The phone is Shivinate XIII (owner ruling, 2026-10-26). `make phone` and `make testflight` call `ios-ship` with `tools/ios-ship.json --app Manifest`. The repo has no script or app list of its own.
- The phone must be on home Wi-Fi or cabled. The tool logs under ~/Library/Logs/ios-adblock-reinstall. Exit 75 means that the phone is unreachable.
- Any non-zero exit leaves the same commit for a manual dispatch of the `testflight` workflow, which needs the owner's go, see The CI workflow. The report names the route that landed.
- First run: 2026-10-22 19:42 CDT, installed and launched over Wi-Fi.

## Native files

A TestFlight install puts a native build on the phone. So the first install is the first native ship, and the names in `native-files-are-frozen` freeze then.

## Measured

- Dry run 42745528705 (TestFlight dry run, 2026-11-09), on main at 6a55afc (merge of PR #304 (Batch 41: waiting page URL PR 303), waiting-page batch), 2026-11-09 20:51 CST: green on the xcode-27 runner. A clean runner signs with the ASC key and `TEAM_ID` alone, with no certificate secret. The job took 3 min 6 s, and the Ship step took 2 min 58 s.
- Upload run 42750597378 (TestFlight upload run, 2026-11-09), on main at 727a7b3 (merge of PR #308, TestFlight dry run), 2026-11-09 22:04 CST: build 202611100404 (TestFlight build number) uploaded to TestFlight. The Ship step took 4 min 4 s. The runner keychain went from 0 to 1 signing identity, so the run made one Apple Development certificate. The home repo saw the same 0 to 1 count.
- Upload run 42747709994 (failed TestFlight upload run) failed with nothing uploaded. It waited 14 min for a runner while a merge moved main, and ios-ship refused because HEAD was not origin/main.

## Unmeasured

- Every TestFlight build on the team expired together at 2026-10-22 08:11 CDT, across six apps. The cause is unknown.

## See also

- `build-and-deploy` — the steps and flags behind `ios-ship testflight`.
- `native-build-lanes` — lane N11, the device check, runs on the TestFlight build.
- `assets-and-icons` — the icon source and the archive check.
- `native-swift-rebuild` — the signing team and the bundle id.
- `native-files-are-frozen` — the file names that freeze at the first ship.
