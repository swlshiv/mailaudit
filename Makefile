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
# The duo-ui workflow runs them on a labelled pull request or by dispatch, split over its jobs (see DUO_PART below). Neither milestone nor native-check runs them
# (debt native-ui-tests-not-in-ci); on the owner's Mac they run by hand.
# UI_TESTS_A is the first milestone job's share. The second job (ui-b) runs every class that is in neither list.
# The pro-ui workflow splits that second share in three: UI_TESTS_B1 (ui-b1), UI_TESTS_B2 (ui-b2, the Stamp class alone,
# the slowest) and every other class (ui-b3). ui-b stays whole for the milestone workflow.
# test/ci-wiring.test.mjs proves each class is in exactly one of A, B1, B2, the rest and Duo.
DUO_UI_TESTS := DuoHandUITests DuoSpreadUITests DuoShellUITests DuoFindPillUITests DuoRecentUITests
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
DUO_CLOSED_TESTS := DuoShellUITests/testClosedKeepsSystemBar DuoShellUITests/testClosedSyncLineShots DuoSpreadUITests/testClosedTallyIsOnePage DuoSpreadUITests/testClosedOrphanedComposerSaveClearsTheKeys DuoSpreadUITests/testClosedOrphanedComposerPictures DuoFindPillUITests/testClosedDuoPackagesShowsThePill DuoFindPillUITests/testClosedDuoEmptyListClearSearchIsAboveTheKeyboard DuoFindPillUITests/testClosedDuoTypedSearchShowsItsFirstMatchAboveTheKeyboard DuoRecentUITests/testClosedRecentPicturesAndFrames
# The Duo test methods of the stacked poses (laptop and held tall), as Class/method. The list is empty until those tests exist.
# The flat pass skips them, and the same list runs once in each stacked pose.
DUO_STACKED_TESTS :=
UI_ONLY_DUO := $(addprefix -only-testing:ManifestUITests/,$(DUO_UI_TESTS))
UI_SKIP_DUO_CLOSED := $(addprefix -skip-testing:ManifestUITests/,$(DUO_CLOSED_TESTS))
UI_ONLY_DUO_CLOSED := $(addprefix -only-testing:ManifestUITests/,$(DUO_CLOSED_TESTS))
UI_SKIP_DUO_STACKED := $(addprefix -skip-testing:ManifestUITests/,$(DUO_STACKED_TESTS))
UI_ONLY_DUO_STACKED := $(addprefix -only-testing:ManifestUITests/,$(DUO_STACKED_TESTS))

# The duo-ui jobs: job DUO_PART of DUO_PARTS runs every DUO_PARTS-th test of the sorted list of all Duo test methods, read from
# the sources. So a new test lands in one job with no list to edit. With no DUO_PART a pass runs its whole set.
DUO_SCAN_AWK = /^[[:space:]]*(@MainActor[[:space:]]+)?func test[A-Za-z0-9_]*\(/ { c = FILENAME; sub(/.*\//, "", c); sub(/\.swift$$/, "", c); f = $$0; sub(/^.*func /, "", f); sub(/\(.*/, "", f); print c "/" f }
DUO_ALL_TESTS = $(shell awk '$(DUO_SCAN_AWK)' $(DUO_UI_TESTS:%=$(NATIVE)/ManifestUITests/%.swift) | LC_ALL=C sort)
DUO_PART_TESTS = $(shell printf '%s\n' $(DUO_ALL_TESTS) | awk -v p='$(DUO_PART)' -v n='$(DUO_PARTS)' 'n > 0 && (NR - 1) % n == p - 1')
DUO_FLAT_IDS = $(filter-out $(DUO_CLOSED_TESTS) $(DUO_STACKED_TESTS),$(DUO_PART_TESTS))
DUO_CLOSED_IDS = $(if $(DUO_PART),$(filter $(DUO_CLOSED_TESTS),$(DUO_PART_TESTS)),$(DUO_CLOSED_TESTS))
DUO_STACKED_IDS = $(if $(DUO_PART),$(filter $(DUO_STACKED_TESTS),$(DUO_PART_TESTS)),$(DUO_STACKED_TESTS))
UI_DUO_FLAT = $(if $(DUO_PART),$(addprefix -only-testing:ManifestUITests/,$(DUO_FLAT_IDS)),$(UI_ONLY_DUO) $(UI_SKIP_DUO_CLOSED) $(UI_SKIP_DUO_STACKED))
UI_DUO_CLOSED = $(if $(DUO_PART),$(addprefix -only-testing:ManifestUITests/,$(DUO_CLOSED_IDS)),$(UI_ONLY_DUO_CLOSED))
UI_DUO_STACKED = $(if $(DUO_PART),$(addprefix -only-testing:ManifestUITests/,$(DUO_STACKED_IDS)),$(UI_ONLY_DUO_STACKED))
# xcodebuild with no -only-testing runs every test, so a pass that selects no test stops here.
duo-selects = @test -n "$(strip $(1))" || { echo "$@: no test selected (DUO_PART=$(DUO_PART) DUO_PARTS=$(DUO_PARTS))"; exit 1; }

.PHONY: tokens-check kit-test project app-build ui-test ui-a ui-b ui-b1 ui-b2 ui-b3 ui-duo-flat ui-duo-closed ui-duo-stacked duo-closed-list duo-part-list native-check phone testflight web-build web-check web-test web-serve web-deploy worker-dev worker-deploy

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
	$(call duo-selects,$(if $(DUO_PART),$(DUO_FLAT_IDS),$(DUO_UI_TESTS)))
	cd $(NATIVE) && $(UI_TEST) -project $(APP).xcodeproj -scheme $(APP) -derivedDataPath build CODE_SIGNING_ALLOWED=NO $(UI_DUO_FLAT)

# The Duo tests that expect the closed pose (outer screen), run after the workflow closes the hinge.
ui-duo-closed:
	$(call duo-selects,$(DUO_CLOSED_IDS))
	cd $(NATIVE) && $(UI_TEST) -project $(APP).xcodeproj -scheme $(APP) -derivedDataPath build CODE_SIGNING_ALLOWED=NO $(UI_DUO_CLOSED)

# The Duo tests of the stacked poses, run after the workflow sets the laptop pose and again after the held-tall pose.
ui-duo-stacked:
	$(call duo-selects,$(DUO_STACKED_IDS))
	cd $(NATIVE) && $(UI_TEST) -project $(APP).xcodeproj -scheme $(APP) -derivedDataPath build CODE_SIGNING_ALLOWED=NO $(UI_DUO_STACKED)

# The workflow reads the closed ids from here, so the list has one home.
duo-closed-list:
	@echo $(DUO_CLOSED_TESTS)

# The ids one job runs in one pose (flat, closed or stacked), for the expected counts.
duo-part-list:
	@echo $(if $(filter flat,$(POSE)),$(DUO_FLAT_IDS)) $(if $(filter closed,$(POSE)),$(DUO_CLOSED_IDS)) $(if $(filter stacked,$(POSE)),$(DUO_STACKED_IDS))

native-check: tokens-check kit-test app-build ui-test

# The npm commands of package.json, one target per group.
web-build:
	npm run build
	npm run build:extension
	npm run build:extension-icons

web-check:
	npm run check:build
	npm run check:rules
	npm run check:seed
	npm run check:docs
	npm run check:records
	npm run check:golden
	npm run check:screens

web-test:
	npm test
	npm run test:check-docs
	npm run test:check-records
	npm run test:ci-wiring
	npm run test:duo-ui-wiring
	npm run test:key-state
	npm run test:ask-focus
	npm run test:fail-line
	npm run test:tests-for
	npm run test:milestone-due
	npm run test:worker
	npm run test:extension
	npm run test:send-key
	npm run test:view-rules
	npm run test:golden
	npm run test:rules
	npm run test:recent-rules

web-serve:
	npm run serve

web-deploy:
	npm run deploy

worker-dev:
	npm run worker:dev

worker-deploy:
	npm run worker:deploy

# Install a Release build on the phone from this Mac.
phone:
	$(SHIP) install $(CONFIG) --app $(APP)

# The fallback when phone fails: archive and upload to TestFlight. Needs a clean tree at origin/main.
testflight:
	$(SHIP) testflight $(CONFIG) --app $(APP)
