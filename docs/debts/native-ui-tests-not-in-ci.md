# Native UI tests do not run in CI on their own

**What.** No ready pull request runs a native UI test with no label, and no milestone run starts by itself. The `native` job runs the ST tests, and `app-build` compiles the app and its tests for the iOS Simulator. No CI job builds for macOS, see `mac-target-unbuilt`.

The gap closes when a milestone run that starts by itself runs every UI test class in `native/ManifestUITests` and stays green on a hosted macOS runner.

**Status:** open. The Duo classes (`DUO_UI_TESTS` in the Makefile) run in `duo-ui.yml` by the label `duo-ui` or a dispatch, see `duo-ui-runs-on-pr-label`. Run 42577148982 (head 3a4863d (test: scrollToEnd decides on-screen by frame, not isHittable), scrollToEnd frame test) was green. The milestone workflow (`milestone-runs-full-suite`) runs by dispatch on the hosted `xcode-27` image, in two jobs (`make ui-a` and `make ui-b`). It runs every UI test class but the Duo classes. Its automatic dispatch is off, and no run of it has passed yet.

**Decision:** `native-ci-on-hosted-macos`.

**Decision:** `duo-ui-runs-on-pr-label` (the Duo classes).
