# Ficha's commands. On every pull request whose files aren't all Markdown,
# which none of its steps reads, CI runs `make test` alone on each push while
# it's a draft, and `make check` once it's ready (.github/workflows/check.yml);
# CLAUDE.md says when it runs on the Mac before one opens.
#
# A new or changed check is seen failing once, on purpose, before its pull
# request is ready, and the pull request says how: a check nobody saw fail
# may pass whatever it checks.
#
# Each target has its .PHONY line right above it, as the GNU Make manual shows
# it, and its variables next to it. A check joins `make check` through a
# `CHECKS +=` line beside it, and runs in the order of those lines. So two
# branches that each add a target change different lines. The `CHECKS +=`
# lines are our own.

.DEFAULT_GOAL := check

# The paths several targets share, and the checks, which each check adds
# itself to.
PACKAGE := Packages/FichaKit
DERIVED := .build/DerivedData
RENDER := scripts/render
IMPORT_PREVIEW := scripts/import-preview
CHECKS :=

# Our crate, which builds fsrs-rs, Anki's FSRS library, for FichaKit to link
# (ADR 0026), and the Rust toolchain its rust-toolchain.toml pins. rustup's
# commands, cargo among them, run that toolchain from the crate's folder.
# Homebrew's rustup, which `make bootstrap` installs, keeps them in a folder
# of its own, off the PATH, since it's keg-only: so the recipes find them
# there first.
RUST := $(PACKAGE)/Rust
export PATH := $(shell brew --prefix rustup 2>/dev/null)/bin:$(PATH)

.PHONY: bootstrap
bootstrap: ## Install the tools the build and the lint need, and the Rust toolchain.
	@command -v xcodegen >/dev/null || brew install xcodegen
	@command -v shellcheck >/dev/null || brew install shellcheck
	@command -v actionlint >/dev/null || brew install actionlint
	@command -v rustup >/dev/null || brew install rustup
	$(MAKE) rust-toolchain

.PHONY: rustup
rustup: ## Fail unless rustup, which runs the Rust toolchain that rust-toolchain.toml pins, is installed.
	@command -v rustup >/dev/null || { \
		echo "There's no rustup, which runs the Rust toolchain that $(RUST)/rust-toolchain.toml pins: run make bootstrap, which installs both." >&2; \
		exit 1; }

.PHONY: rust-toolchain
rust-toolchain: rustup ## Install the Rust toolchain that rust-toolchain.toml pins, with its targets, as CI does too.
	cd $(RUST) && rustup toolchain install

# The XCFramework, which git ignores, and which every target that builds
# FichaKit needs first: SwiftPM and Xcode can't resolve the package without
# it. The script says when it builds, and why.
FSRS_XCFRAMEWORK := $(PACKAGE)/Frameworks/CFichaFSRS.xcframework

.PHONY: fsrs
fsrs: ## Build fsrs-rs into the XCFramework FichaKit links, when the crate, its lock or the toolchain changed.
	@scripts/build-fsrs.sh $(RUST) $(FSRS_XCFRAMEWORK)

.PHONY: xcode-check
CHECKS += xcode-check
xcode-check: ## Fail when this Mac's Xcode isn't the one CI runs, which .xcode-version names.
	@output=$$(xcodebuild -version) || exit 1; \
	mac=$$(echo "$$output" | sed -n 's/^Xcode //p'); ci=$$(cat .xcode-version); \
	[ "$$mac" = "$$ci" ] || { \
		echo "This Mac runs Xcode $$mac and CI runs $$ci, the one .xcode-version names: update the Mac's Xcode to $$ci, or the file to $$mac, which moves CI too." >&2; \
		exit 1; }

# The render tool's own files, since its `Sources/Render/App` is a link to
# `App/`, and the import-preview tool's.
SWIFT_SOURCES := App CLI SVGDrawer Widget iPhone $(PACKAGE)/Package.swift $(PACKAGE)/Sources $(PACKAGE)/Tests \
	$(RENDER)/Package.swift $(RENDER)/Sources/Render/main.swift \
	$(IMPORT_PREVIEW)/Package.swift $(IMPORT_PREVIEW)/Sources
# The shell scripts, for shellcheck. actionlint finds the workflows on its own,
# in .github/workflows, and runs shellcheck on each step's `run:` script too.
SHELL_SCRIPTS := .claude/hooks/*.sh scripts/*.sh

.PHONY: lint
CHECKS += lint
lint: rustup ## Check the Swift code's and our crate's formatting and style, and lint the shell scripts and the workflows.
	swift format lint --strict --recursive --parallel $(SWIFT_SOURCES)
	cd $(RUST) && cargo fmt --check || { \
		echo "Our crate's Rust isn't formatted as rustfmt formats it, as the diff above shows: run make fmt and commit the result." >&2; \
		exit 1; }
	cd $(RUST) && cargo clippy --locked --quiet -- --deny warnings
	shellcheck $(SHELL_SCRIPTS)
	actionlint

.PHONY: fmt
fmt: rustup ## Format the Swift code and our crate in place.
	swift format --in-place --recursive --parallel $(SWIFT_SOURCES)
	cd $(RUST) && cargo fmt

# The tests' process, which runs them all, killed once its CPU time stops
# growing for two minutes, saying where it hung: nothing else stops a run that
# hangs on the Mac, and on CI the job's limit would, with no stacks. The script
# says why it's our own.
TEST_HANG_ADVICE := A test probably waits for something that never comes: the frames above say where, and CODING_STANDARDS.md's rule on code that blocks a thread says what usually causes it. Fix it and run make test again. A test that truly uses no CPU for that long needs a higher limit in the Makefile.

.PHONY: test
CHECKS += test
test: fsrs ## Run the package tests, and fail, saying where, when they hang.
	scripts/watch-for-hang.sh --after 120 --process swiftpm-testing-helper --advice "$(TEST_HANG_ADVICE)" -- \
		swift test --package-path $(PACKAGE) --quiet

.PHONY: project
project: fsrs ## Generate Ficha.xcodeproj from project.yml (never edit it by hand), and build the XCFramework its package links.
	xcodegen generate --quiet

# The build number, the app's CFBundleVersion: how many commits the built
# commit's history has, so each build after a merge shows a larger one. It's
# passed to xcodebuild as a build setting, which overrides project.yml's.
# Both are expanded only by the targets that build, which stop without it.
# scripts/xcodebuild.sh runs xcodebuild, waits for any other Xcode build on the
# Mac, and keeps a failed build's output short.
BUILD_NUMBER = $(or $(shell git rev-list --count HEAD),$(error No build number: git couldn't count this checkout's commits))
XCODEBUILD_MAC = scripts/xcodebuild.sh -project Ficha.xcodeproj -scheme Ficha -quiet CURRENT_PROJECT_VERSION=$(BUILD_NUMBER)
# The builds for this Mac, for Apple silicon alone, in the derived data they
# share.
XCODEBUILD = $(XCODEBUILD_MAC) -derivedDataPath $(DERIVED) -destination 'platform=macOS,arch=arm64'

# Ficha Dev, and the real Ficha that `make upload` builds, sign with Lucas's
# paid team, whose ID git ignores, in iPhone/Local.xcconfig, which
# Signing.xcconfig includes. Their iCloud and push entitlements need a
# provisioning profile, which Xcode makes and keeps through the account in its
# settings, registering the Mac with the team the first time. Without the
# team's ID, as in CI and in a new worktree, Ficha Dev's builds go unsigned:
# they check the code, but don't run in their sandbox or sync. Building
# unsigned without it is our own. The real Ficha needs it, to reach its App
# Group's folder and iCloud, so `make upload` stops without it.
TEAM := $(shell grep -qs '^DEVELOPMENT_TEAM *= *[A-Z0-9]' iPhone/Local.xcconfig && echo yes)
SIGNING := $(if $(TEAM),-allowProvisioningUpdates -allowProvisioningDeviceRegistration,CODE_SIGNING_ALLOWED=NO)

.PHONY: team
team: ## Fail unless iPhone/Local.xcconfig has the team's ID, which signs Ficha Dev and the real Ficha.
	@[ -n "$(TEAM)" ] || { \
		echo "No team: write your team's ID in iPhone/Local.xcconfig, or copy that file into this worktree from the main folder, as docs/development.md explains." >&2; \
		exit 1; }

.PHONY: build
CHECKS += build
build: project ## Build the app, signed when the team's ID is there; warnings are errors.
	$(XCODEBUILD) -configuration Debug build $(SIGNING)

# The iPhone app, which stage 1 builds only as Ficha Dev, in the Debug
# configuration (#97).
XCODEBUILD_IPHONE = scripts/xcodebuild.sh -project Ficha.xcodeproj -scheme iPhone -configuration Debug \
	-derivedDataPath $(DERIVED) -quiet CURRENT_PROJECT_VERSION=$(BUILD_NUMBER)

.PHONY: build-iphone
CHECKS += build-iphone
build-iphone: project ## Build the iPhone app for the simulator, unsigned, as CI does; warnings are errors.
	$(XCODEBUILD_IPHONE) -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build

# The String Catalogs, one for each app, one for the Mac's widget and Apple's
# one for the Mac's App Shortcuts, which the builds compile but never fill.
# Xcode's export fills them all from the code: it adds the UI's new
# texts, and drops the ones the code no longer has, or marks them stale when
# they hold a value of their own, such as plural variations. Whatever the
# scheme, it builds both apps on the way, the iPhone's for an iPhone and
# unsigned, so it takes the build's derived data, build number and signing,
# and writes its own copy of the texts to a scratch folder. It builds the
# Mac's for Intel too, and Xcode then processes Ficha Dev's CLI's Info.plist
# for Apple silicon alone, so its link for Intel can't find it: the export,
# which only reads the code, leaves it out. FichaKit's StringCatalogsTests
# lists them too, to keep each in English alone, with no stale text: a new
# catalog goes in both.
CATALOGS := App/Localizable.xcstrings App/AppShortcuts.xcstrings Widget/Localizable.xcstrings \
	iPhone/Localizable.xcstrings
STRINGS := .build/strings
EXPORT_STRINGS = $(XCODEBUILD) -exportLocalizations -localizationPath $(STRINGS) -exportLanguage en \
	$(SIGNING) CREATE_INFOPLIST_SECTION_IN_BINARY=NO

.PHONY: strings
strings: project ## Sync the String Catalogs with the code's UI texts.
	$(EXPORT_STRINGS)

# Where the check keeps the shell's `$catalog` as it was, named after its path:
# `.build/strings/App-Localizable.xcstrings` for `App/Localizable.xcstrings`.
BEFORE = $(STRINGS)/$$(echo $$catalog | tr / -)

.PHONY: strings-check
CHECKS += strings-check
strings-check: project ## Fail when a String Catalog is out of date, showing how, and leave each as it was.
	@mkdir -p $(STRINGS)
	@for catalog in $(CATALOGS); do cp $$catalog $(BEFORE); done
	$(EXPORT_STRINGS) || { for catalog in $(CATALOGS); do cp $(BEFORE) $$catalog; done; exit 1; }
	@stale=0; for catalog in $(CATALOGS); do cmp -s $(BEFORE) $$catalog || { diff -u $(BEFORE) $$catalog; \
		cp $(BEFORE) $$catalog; stale=1; \
		echo "$$catalog is out of date with the code's UI texts: run make strings and commit the catalog." >&2; }; \
		done; exit $$stale

.PHONY: time-and-ids-check
CHECKS += time-and-ids-check
time-and-ids-check: ## Fail on Date(), Date.now or a UUID() in FichaCore outside TimeSource and IDSource, naming each line.
	@scripts/check-time-and-ids.sh

.PHONY: hooks-test
CHECKS += hooks-test
hooks-test: ## Test the Claude Code hooks.
	scripts/test-hooks.sh

.PHONY: clean-merged-test
CHECKS += clean-merged-test
clean-merged-test: ## Test make clean-merged on a scratch repo, with a fake gh.
	scripts/test-clean-merged.sh

.PHONY: data-changes-test
CHECKS += data-changes-test
data-changes-test: ## Test the list make upload leaves of the changes to the cards' data, on a scratch repo.
	scripts/test-data-changes.sh

.PHONY: english-alone-test
CHECKS += english-alone-test
english-alone-test: ## Test the check make upload runs that the archive's app holds English alone, on apps made by hand, and that make upload runs it before the export.
	scripts/test-english-alone.sh

.PHONY: unregister-other-copies-test
CHECKS += unregister-other-copies-test
unregister-other-copies-test: ## Test what make run and make upload run to unregister an app's other copies, with a fake lsregister that refuses as Spotlight's race made the real one.
	scripts/test-unregister-other-copies.sh

.PHONY: last-crash-test
CHECKS += last-crash-test
last-crash-test: ## Test make last-crash on a crash report written by hand.
	scripts/test-last-crash.sh

.PHONY: watch-for-hang-test
CHECKS += watch-for-hang-test
watch-for-hang-test: ## Test the watchdog make test runs under, on small programs of its own that hang.
	scripts/test-watch-for-hang.sh

.PHONY: render-build
CHECKS += render-build
render-build: fsrs ## Build the render tool, so a change to the app's views can't break it unnoticed.
	swift build --package-path $(RENDER) --quiet -Xswiftc -warnings-as-errors

.PHONY: preview-import-build
CHECKS += preview-import-build
preview-import-build: fsrs ## Build the import-preview tool, so a change to the engine can't break it unnoticed.
	swift build --package-path $(IMPORT_PREVIEW) --quiet -Xswiftc -warnings-as-errors

.PHONY: preview-import
preview-import: fsrs ## Time the engine's reading of decks' .ficha files, or dump one's cards, in an engine in memory: make preview-import ARGS="[--at <commit>] [--dump <output>] <file>...".
	@scripts/preview-import.sh $(ARGS)

.PHONY: run
run: team build ## Build and open Ficha Dev, in its sandbox, restarting it, with every other copy unregistered from LaunchServices, and on a scratch folder when FICHA_DEV_SCRATCH is set; the real Ficha keeps running.
	@pkill -x "Ficha Dev" || true
	@scripts/unregister-other-copies.sh "Ficha Dev.app" "$(CURDIR)/$(DERIVED)/Build/Products/Debug/Ficha Dev.app"
	open $(if $(FICHA_DEV_SCRATCH),--env "FICHA_DEV_SCRATCH=$(FICHA_DEV_SCRATCH)") "$(DERIVED)/Build/Products/Debug/Ficha Dev.app"

# make try opens this checkout's Ficha Dev as someone new finds the real Ficha,
# to try a build before its upload (ADR 0053): on the scratch run "try",
# started over each time. It quits Ficha Dev, waiting until it's gone, so the
# new one isn't handed to the old; deletes the run's zones in iCloud, as
# --delete-scratch-zones does; and opens it with --start-over, which empties
# the run's folder and preferences and opens on the Welcome page. Ficha Dev's
# own cards and the real Ficha's stay. The wait and the run's name are our own.
TRY_SCRATCH := try

.PHONY: try
try: team build ## Open Ficha Dev from scratch, as someone new, to try a build before make upload: no cards, a new install's settings, nothing in iCloud, and the Welcome page; Ficha Dev's own cards stay.
	@pkill -x "Ficha Dev" || true
	@for _ in $$(seq 50); do pgrep -x "Ficha Dev" >/dev/null || exit 0; sleep 0.2; done; \
		echo "Ficha Dev is still running 10 seconds after it was asked to quit: quit it, and run make try again." >&2; \
		exit 1
	@scripts/unregister-other-copies.sh "Ficha Dev.app" "$(CURDIR)/$(DERIVED)/Build/Products/Debug/Ficha Dev.app"
	FICHA_DEV_SCRATCH=$(TRY_SCRATCH) scripts/ficha-dev.sh --delete-scratch-zones
	open --env "FICHA_DEV_SCRATCH=$(TRY_SCRATCH)" "$(DERIVED)/Build/Products/Debug/Ficha Dev.app" --args --start-over

.PHONY: last-crash
last-crash: ## Say where Ficha Dev's last crash stopped: make last-crash ARGS="<report>" reads another report.
	@scripts/last-crash.sh $(if $(ARGS),"$(ARGS)")

.PHONY: render
render: fsrs ## Draw an app window as a PNG, offscreen: make render ARGS="cards --dark".
	CFFIXED_USER_HOME=$(CURDIR)/.build/render/home swift run --package-path $(RENDER) --quiet Render $(ARGS)

.PHONY: render-iphone
render-iphone: build-iphone ## Take the iPhone app's pictures, light and dark, in a simulator of its own: make render-iphone ARGS="[--out <path>]".
	scripts/render-iphone.sh "$(DERIVED)/Build/Products/Debug-iphonesimulator/Ficha Dev.app" $(ARGS)

# `make upload` sends the real Ficha to TestFlight from main alone, as GitHub
# has it, with nothing uncommitted: each build is then one of main's commits,
# and its number, main's count of commits, grows with each merge, as App Store
# Connect needs. That check is our own.
.PHONY: on-main
on-main: ## Fail unless this checkout is on main, with nothing uncommitted, as GitHub has it.
	@branch=$$(git branch --show-current); [ "$$branch" = main ] || { \
		echo "make upload runs from main alone, and this checkout is on $${branch:-a detached HEAD}: run it from the main folder, on main, once the pull request merged." >&2; \
		exit 1; }
	@[ -z "$$(git status --porcelain)" ] || { \
		git status --short >&2; \
		echo "make upload builds main's last commit alone, and this checkout has the changes above: commit them through a pull request, or remove them, and try again." >&2; \
		exit 1; }
	@git fetch --quiet origin main || { \
		echo "make upload couldn't fetch main from GitHub to check that this checkout has all of it: check the connection, and try again." >&2; \
		exit 1; }
	@[ "$$(git rev-parse HEAD)" = "$$(git rev-parse FETCH_HEAD)" ] || { \
		echo "This checkout's main isn't GitHub's: run git pull --ff-only, and try again." >&2; \
		exit 1; }

# The real Ficha for TestFlight (#310): an archive for Intel and Apple
# silicon, signed with Apple Development as the other builds are, which the
# export signs again with Apple Distribution and uploads to App Store Connect,
# as Xcode's Organizer does, through the account in Xcode's settings, so
# neither the repo nor CI holds a secret. ExportOptions.plist keeps the build's
# number as the Makefile sets it, and lets the build reach TestFlight's external
# testers as well as its internal ones (ADR 0048), but the App Store only once
# Lucas submits a version there.
# Archiving and exporting with xcodebuild is Apple's documented way. The archive
# builds the app and its packages again, with the XCFramework `make fsrs` keeps,
# in derived data of its own inside $(UPLOAD), which each upload deletes first:
# the derived data the other builds share can keep what an earlier build left
# there, such as the folders of languages Ficha no longer comes in, which an
# archive built from it could carry (#518). The archive holds a Ficha.app, which
# a widget's click or a ficha:// link must never open in place of the installed
# one, on Lucas's cards, so the other copies go. Then, before the export,
# scripts/english-alone.sh checks that the archive's app holds English alone,
# and stops the upload when it doesn't; that check is our own.
# Once the build is up, it lists what changed the cards' data since the last
# upload, which reaches Lucas's cards when he installs this one, and tags the
# build's commit with its version and build number, which the next upload
# compares with, on GitHub too (ADR 0030). The list and the tag are our own.
UPLOAD := .build/upload
# The version TestFlight shows beside the build number, as project.yml sets
# it. Make expands a recipe whole before its first line runs, so without it
# make upload stops before it archives.
APP_VERSION = $(or $(shell sed -n 's/^[[:space:]]*MARKETING_VERSION:[[:space:]]*"\([^"]*\)".*/\1/p' project.yml | head -n 1),$(error No version: project.yml sets no MARKETING_VERSION))
UPLOAD_TAG = v$(APP_VERSION)-$(BUILD_NUMBER)

.PHONY: upload
upload: on-main team project ## From main: archive the real Ficha in derived data of its own, stop unless it holds English alone, upload it to TestFlight, for its internal and external testers, list what changed the cards' data since the last upload, and tag its commit.
	rm -rf $(UPLOAD)
	$(XCODEBUILD_MAC) -derivedDataPath $(UPLOAD)/DerivedData -configuration Release \
		-destination 'generic/platform=macOS' -archivePath $(UPLOAD)/Ficha.xcarchive $(SIGNING) archive
	@scripts/unregister-other-copies.sh Ficha.app /Applications/Ficha.app
	@scripts/english-alone.sh $(UPLOAD)/Ficha.xcarchive/Products/Applications/Ficha.app
	xcodebuild -exportArchive -archivePath $(UPLOAD)/Ficha.xcarchive -exportOptionsPlist ExportOptions.plist \
		-exportPath $(UPLOAD)/export -allowProvisioningUpdates || { \
		echo "The export to App Store Connect failed, as the lines above say. \"No Accounts\" means xcodebuild can't reach your account: open Xcode › Settings › Accounts, sign in again if it asks, and run make upload again." >&2; \
		exit 1; }
	@scripts/data-changes.sh || { \
		echo "Build $(BUILD_NUMBER) is uploaded, but listing what changed the cards' data since the last upload failed, as the lines above say: fix it and run scripts/data-changes.sh, then tag the build's commit $(UPLOAD_TAG) and push the tag." >&2; \
		exit 1; }
	@git rev-parse --quiet --verify refs/tags/$(UPLOAD_TAG) >/dev/null || \
		git tag --annotate $(UPLOAD_TAG) --message "Version $(APP_VERSION), build $(BUILD_NUMBER), uploaded to TestFlight" || { \
		echo "Build $(BUILD_NUMBER) is uploaded, but tagging its commit $(UPLOAD_TAG) failed, as the lines above say: fix it, tag the commit and push the tag, so the next upload lists what changed since this one." >&2; \
		exit 1; }
	@git push --quiet origin refs/tags/$(UPLOAD_TAG) || { \
		echo "Build $(BUILD_NUMBER) is uploaded, and its commit tagged $(UPLOAD_TAG) in this folder, but the tag didn't reach GitHub, as the lines above say: run git push origin $(UPLOAD_TAG), so GitHub and every other clone have it." >&2; \
		exit 1; }

# The iPhones paired with the Mac, the connected ones first, as devicectl lists
# them: a JSON file is the only output it supports for scripts. A paired iPhone
# is reachable on the cable or the Mac's Wi-Fi even before devicectl connects.
IPHONES := .build/iphones.json
PAIRED_IPHONE := hardwareProperties.deviceType == 'iPhone' AND hardwareProperties.reality == 'physical' \
	AND connectionProperties.pairingState == 'paired'

.PHONY: install-iphone
install-iphone: team project ## Build Ficha Dev for the connected iPhone, signed with your team, and install it.
	@mkdir -p .build
	@xcrun devicectl list devices --quiet --json-output $(IPHONES) --sort-by connectionProperties.tunnelState \
		--filter "$(PAIRED_IPHONE)"
	@udid=$$(plutil -extract result.devices.0.hardwareProperties.udid raw -o - $(IPHONES) 2>/dev/null) || { \
		echo "No iPhone paired with this Mac: connect it with a cable, unlock it and trust this Mac." >&2; exit 1; } && \
	$(XCODEBUILD_IPHONE) -destination "id=$$udid" -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
		build && \
	xcrun devicectl device install app --device "$$udid" "$(DERIVED)/Build/Products/Debug-iphoneos/Ficha Dev.app"

.PHONY: clean-merged
clean-merged: ## From the main folder, on main: remove the worktrees whose work merged, with their branches, list the others, and update main.
	@scripts/clean-merged.sh

# Every check above, in the order of their `CHECKS +=` lines. It comes last:
# make expands a rule's prerequisites when it reads the rule, and here CHECKS
# holds them all.
.PHONY: check
check: $(CHECKS) ## Everything CI runs, on CI's Xcode.
