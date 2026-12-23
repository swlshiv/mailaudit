# The iOS standard of claude-settings (skills/ios-apps). The same targets run in every iOS repo.
# native-check runs the fast checks and the slow UI tests, once per batch on the Mac.
# phone first, then testflight if phone fails. ios-ship and sim-test are claude-settings commands on PATH.
# There is no `tokens` target: the palette is shared/tokens.json, read by the web build and decoded by the app at launch.
APP := Manifest
NATIVE := native
SHIP := ios-ship
CONFIG := tools/ios-ship.json
# The command that runs the UI tests. On the owner's Mac it is sim-test, which picks the one shared simulator.
# A hosted runner has no sim-test, so the milestone and duo-ui workflows set this to xcodebuild with their own destination.
UI_TEST ?= sim-test
# The UI test classes, by who runs them. The Duo classes need the hinge tool and separate pose runs.
# The duo-ui workflow runs them on a pull request: flat, closed, then the two stacked passes. Neither milestone nor native-check runs them
# (debt native-ui-tests-not-in-ci); on the owner's Mac they run by hand.
# UI_TESTS_A is the first milestone job's share. The second job (ui-b) runs every class that is in neither list.
# The pro-ui workflow splits that second share in three: UI_TESTS_B1 (ui-b1), UI_TESTS_B2 (ui-b2, the Stamp class alone,
# the slowest) and every other class (ui-b3). ui-b stays whole for the milestone workflow.
# test/ci-wiring.test.mjs proves each class is in exactly one of A, B1, B2, the rest and Duo.
DUO_UI_TESTS := DuoHandUITests DuoSpreadUITests DuoShellUITests DuoFindPillUITests
UI_TESTS_A := AuditSkippingTabBarUITests LedgerSyncUITests MastheadBackupUITests MastheadPaintUITests OrphanedUITests
UI_TESTS_B1 := PackageBulkUITests PackageCardUITests PackagesShellUITests
UI_TESTS_B2 := PackageStampUITests
UI_ONLY_A := $(addprefix -only-testing:ManifestUITests/,$(UI_TESTS_A))
UI_SKIP_DUO := $(addprefix -skip-testing:ManifestUITests/,$(DUO_UI_TESTS))
UI_SKIP_A := $(addprefix -skip-testing:ManifestUITests/,$(UI_TESTS_A))
UI_ONLY_B1 := $(addprefix -only-testing:ManifestUITests/,$(UI_TESTS_B1))
UI_SKIP_B1 := $(addprefix -skip-testing:ManifestUITests/,$(UI_TESTS_B1))
UI_ONLY_B2 := $(addprefix -only-testing:ManifestUITests/,$(UI_TESTS_B2))
UI_SKIP_B2 := $(addprefix -skip-testing:ManifestUITests/,$(UI_TESTS_B2))
# Known-red audits, as Class/method. The armed Remove audit: owner, page item 133 option a, 2026-11-28 21:53 CST (debt
# native-armed-audit-misses-ask). Each Pro shard skips them only with KNOWN_RED=1, which only the pro-ui pull request run sets.
# The milestone workflow, ui-test and runs without the flag still run them.
UI_KNOWN_RED := PackageStampUITests/testAccessibilityAuditStampRemoveArmed
UI_SKIP_KNOWN_RED := $(if $(filter 1,$(KNOWN_RED)),$(addprefix -skip-testing:ManifestUITests/,$(UI_KNOWN_RED)))
# The Duo test methods that call requirePose(.closed), as Class/method. They run in the closed pose; every other Duo test runs flat.
# scripts/ci-sim.sh duo-counts proves each id names a method in the Swift sources.
DUO_CLOSED_TESTS := DuoShellUITests/testClosedKeepsSystemBar DuoSpreadUITests/testClosedTallyIsOnePage DuoSpreadUITests/testClosedOrphanedComposerSaveClearsTheKeys DuoFindPillUITests/testClosedDuoPackagesShowsThePill DuoFindPillUITests/testClosedDuoEmptyListClearSearchIsAboveTheKeyboard DuoFindPillUITests/testClosedDuoTypedSearchShowsItsFirstMatchAboveTheKeyboard
# The Duo test methods that call requirePose(.stacked), as Class/method. The same list runs in the laptop pose and in the
# held-tall pose; the flat pass skips it. duo-counts proves each id names a method, as for the closed ids.
DUO_STACKED_TESTS := DuoHandUITests/testStackedHandOpensAnswerAboveQueryOverTheSystemBar DuoHandUITests/testStackedHandKeysUpShowQueryTypedLineAndPost
UI_ONLY_DUO := $(addprefix -only-testing:ManifestUITests/,$(DUO_UI_TESTS))
UI_SKIP_DUO_CLOSED := $(addprefix -skip-testing:ManifestUITests/,$(DUO_CLOSED_TESTS))
UI_ONLY_DUO_CLOSED := $(addprefix -only-testing:ManifestUITests/,$(DUO_CLOSED_TESTS))
UI_SKIP_DUO_STACKED := $(addprefix -skip-testing:ManifestUITests/,$(DUO_STACKED_TESTS))
UI_ONLY_DUO_STACKED := $(addprefix -only-testing:ManifestUITests/,$(DUO_STACKED_TESTS))

.PHONY: tokens-check kit-test project app-build ui-test ui-a ui-b ui-b1 ui-b2 ui-b3 ui-duo-flat ui-duo-closed ui-duo-stacked duo-closed-list duo-stacked-list native-check phone testflight

# index.html embeds shared/tokens.json. This check proves the committed index.html matches this repo's code.
tokens-check:
	npm run check:build

# The app logic lives in the Kit package, so its tests run in seconds with no simulator.
kit-test:
	swift test --package-path $(NATIVE)/$(APP)Kit

project:
	cd $(NATIVE) && xcodegen generate

app-build: project
	cd $(NATIVE) && xcodebuild build-for-testing -project $(APP).xcodeproj -scheme $(APP) -derivedDataPath build \
		-destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO

# Slow: the UI tests, on the one shared simulator. Once per batch, never on each pull request.
# Every class but the Duo classes. The milestone workflow runs the same set as two parallel jobs, ui-a and ui-b.
ui-test: project
	cd $(NATIVE) && $(UI_TEST) -project $(APP).xcodeproj -scheme $(APP) -derivedDataPath build CODE_SIGNING_ALLOWED=NO $(UI_SKIP_DUO)

# Milestone job part-a: only the UI_TESTS_A classes.
ui-a: project
	cd $(NATIVE) && $(UI_TEST) -project $(APP).xcodeproj -scheme $(APP) -derivedDataPath build CODE_SIGNING_ALLOWED=NO $(UI_ONLY_A) $(UI_SKIP_KNOWN_RED)

# Milestone job part-b: every class that is not in UI_TESTS_A and not a Duo class.
ui-b: project
	cd $(NATIVE) && $(UI_TEST) -project $(APP).xcodeproj -scheme $(APP) -derivedDataPath build CODE_SIGNING_ALLOWED=NO $(UI_SKIP_DUO) $(UI_SKIP_A)

# Pro shard b1: only the UI_TESTS_B1 classes.
ui-b1: project
	cd $(NATIVE) && $(UI_TEST) -project $(APP).xcodeproj -scheme $(APP) -derivedDataPath build CODE_SIGNING_ALLOWED=NO $(UI_ONLY_B1) $(UI_SKIP_KNOWN_RED)

# Pro shard b2: only the UI_TESTS_B2 classes.
ui-b2: project
	cd $(NATIVE) && $(UI_TEST) -project $(APP).xcodeproj -scheme $(APP) -derivedDataPath build CODE_SIGNING_ALLOWED=NO $(UI_ONLY_B2) $(UI_SKIP_KNOWN_RED)

# Pro shard b3: every class that is not Duo, A, B1 or B2.
ui-b3: project
	cd $(NATIVE) && $(UI_TEST) -project $(APP).xcodeproj -scheme $(APP) -derivedDataPath build CODE_SIGNING_ALLOWED=NO $(UI_SKIP_DUO) $(UI_SKIP_A) $(UI_SKIP_B1) $(UI_SKIP_B2) $(UI_SKIP_KNOWN_RED)

# The Duo classes in the flat pose (open Duo): every Duo test but the closed and stacked ones. No `project` step: the duo-ui workflow
# builds once with app-build and runs this with xcodebuild test-without-building.
ui-duo-flat:
	cd $(NATIVE) && $(UI_TEST) -project $(APP).xcodeproj -scheme $(APP) -derivedDataPath build CODE_SIGNING_ALLOWED=NO $(UI_ONLY_DUO) $(UI_SKIP_DUO_CLOSED) $(UI_SKIP_DUO_STACKED)

# The Duo tests that expect the closed pose (outer screen), run after the workflow closes the hinge.
ui-duo-closed:
	cd $(NATIVE) && $(UI_TEST) -project $(APP).xcodeproj -scheme $(APP) -derivedDataPath build CODE_SIGNING_ALLOWED=NO $(UI_ONLY_DUO_CLOSED)

# The Duo tests of the stacked poses, run once after the workflow sets the laptop pose and again after the held-tall pose.
ui-duo-stacked:
	cd $(NATIVE) && $(UI_TEST) -project $(APP).xcodeproj -scheme $(APP) -derivedDataPath build CODE_SIGNING_ALLOWED=NO $(UI_ONLY_DUO_STACKED)

# The workflow reads the closed and stacked ids from here, so each list has one home.
duo-closed-list:
	@echo $(DUO_CLOSED_TESTS)

duo-stacked-list:
	@echo $(DUO_STACKED_TESTS)

native-check: tokens-check kit-test app-build ui-test

# Install a Release build on the phone from this Mac.
phone:
	$(SHIP) install $(CONFIG) --app $(APP)

# The fallback when phone fails: archive and upload to TestFlight. Needs a clean tree at origin/main.
testflight:
	$(SHIP) testflight $(CONFIG) --app $(APP)
