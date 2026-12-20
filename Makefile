# HabitPanda command-line workflow. `make help` lists the targets.
# The Xcode project is generated from project.yml; targets that need it regenerate it when stale.
#
# Written for the GNU Make 3.81 that ships with macOS: no .ONESHELL or .SHELLFLAGS, so every
# multi-step recipe is one shell line that starts with $(STRICT). Without pipefail, a failed
# xcodebuild piped through xcbeautify would exit 0.

SHELL := /bin/bash
.DEFAULT_GOAL := help

PROJECT   := HabitPandaSwiftUI.xcodeproj
SCHEME    := HabitPandaSwiftUI
BUNDLE_ID := nyc.tmn.HabitPandaSwiftUI
SWIFT_PATHS := HabitPandaSwiftUI HabitPandaSwiftUITests Benchmarks

# Simulator model, created on the newest iOS runtime if missing. Same 402 x 874 pt screen as the owner's
# iPhone 16 Pro, but a simulator of its own, so it stays free while WorkoutPanda uses the iPhone 16 Pro one.
SIM ?= iPhone 17 Pro
# Physical device UDID. Empty means the first connected iPhone.
DEVICE ?=

STRICT := set -euo pipefail;
XCODEBUILD := xcodebuild -project $(PROJECT) -scheme $(SCHEME)
PRETTY := $(if $(shell command -v xcbeautify),| xcbeautify --quiet,)

# Where `make backup` keeps its copies of the phone's store. Gitignored: it is the owner's habit history.
BACKUPS ?= Backups

# Years of synthetic data `make bench` measures, and the name its report gets in Benchmarks/Results.
BENCH_YEARS ?= 1 10
BENCH_LABEL ?= $(shell git rev-parse --short HEAD)
# The name of the folder `make screens` writes in Design/Screens: the commit, marked when the app's code differs.
SCREENS_LABEL ?= $(shell git rev-parse --short HEAD)$(if $(shell git status --porcelain -- HabitPandaSwiftUI),-changed,)

# Apple's skills for Claude that `make skills` takes from Xcode. Gitignored: they are Apple's files, not this repo's.
SKILLS := swiftui-specialist swiftui-whats-new-27

.PHONY: help project open lsp build test bench screens run device backup feedback format lint skills check clean

help: ## List the targets
	@$(STRICT) grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*## "} {printf "  make %-10s %s\n", $$1, $$2}'

$(PROJECT)/project.pbxproj: project.yml
	xcodegen generate --quiet
	touch $@

project: ## Regenerate HabitPandaSwiftUI.xcodeproj from project.yml
	xcodegen generate --quiet
	touch $(PROJECT)/project.pbxproj

open: $(PROJECT)/project.pbxproj ## Open the project in Xcode
	open $(PROJECT)

lsp: $(PROJECT)/project.pbxproj ## Write buildServer.json so VS Code's Swift extension indexes the app (build once first)
	xcode-build-server config -project $(PROJECT) -scheme $(SCHEME)

build: $(PROJECT)/project.pbxproj ## Build the app for the simulator
	$(STRICT) udid=$$(scripts/sim-udid.sh "$(SIM)"); \
	$(XCODEBUILD) -destination "id=$$udid" build $(PRETTY)

# The tests run inside the app, which launches on the simulator against the simulator's own store.
test: $(PROJECT)/project.pbxproj ## Run the tests on the simulator
	$(STRICT) udid=$$(scripts/sim-udid.sh "$(SIM)"); \
	$(XCODEBUILD) -destination "id=$$udid" test $(PRETTY)

# Replaces the simulator app's data with synthetic data and measures it; the phone is never touched. Takes about
# 15 minutes. Compare runs made on the same Mac, ideally the same day (Benchmarks/Results).
bench: $(PROJECT)/project.pbxproj ## Measure SQL, CPU time and memory per action on 1 and 10 years of synthetic data
	$(STRICT) scripts/bench.sh "$(SIM)" "$(BENCH_YEARS)" "$(BENCH_LABEL)"

# Reinstalls the simulator's app, so its data is replaced: first an empty store, then BenchmarkData's synthetic year.
# The phone is never touched. Takes about 10 minutes; open the folder's index.html to see the screens side by side.
screens: $(PROJECT)/project.pbxproj ## Screenshot every screen in light, dark, and the largest text into Design/Screens/
	$(STRICT) scripts/screens.sh "$(SIM)" "$(SCREENS_LABEL)"

# The simulator keeps its own store, apart from the phone's. To fill it, use Settings > Admin (DEBUG builds).
# Xcode 27 shows simulators in DeviceHub; older Xcodes in Simulator.app. Showing the window is optional.
run: build ## Build, install and launch on the simulator
	$(STRICT) udid=$$(scripts/sim-udid.sh "$(SIM)"); \
	app=$$(scripts/app-path.sh $(PROJECT) $(SCHEME) "id=$$udid"); \
	xcrun simctl bootstatus "$$udid" -b >/dev/null; \
	xcrun simctl install "$$udid" "$$app"; \
	xcrun simctl launch --terminate-running-process "$$udid" $(BUNDLE_ID); \
	open -b com.apple.dt.Devices 2>/dev/null || open -a Simulator 2>/dev/null || true

# Installs over the app on the phone and keeps its data, which the new build then opens. If the schema changed
# since the phone's build, run `make backup` first. The build number is the time of the build
# (20261210.1532), which Settings shows, so each install can be told apart.
device: $(PROJECT)/project.pbxproj ## Build, install and launch on a connected iPhone
	$(STRICT) dev=$(or $(DEVICE),$$(scripts/device-udid.sh)); \
	build=$$(date +%Y%m%d.%H%M); \
	$(XCODEBUILD) -destination "platform=iOS,id=$$dev" -allowProvisioningUpdates \
		CURRENT_PROJECT_VERSION="$$build" build $(PRETTY); \
	app=$$(scripts/app-path.sh $(PROJECT) $(SCHEME) "platform=iOS,id=$$dev"); \
	xcrun devicectl device install app --device "$$dev" "$$app"; \
	xcrun devicectl device process launch --device "$$dev" --terminate-existing $(BUNDLE_ID); \
	echo "Installed build $$build."

# Reads the phone and writes nothing to it.
backup: ## Copy the iPhone's store and settings into Backups/, checked against the phone
	$(STRICT) scripts/backup-store.sh "$(or $(DEVICE),$$(scripts/device-udid.sh))" $(BUNDLE_ID) "$(BACKUPS)"

# Captures from the two-finger hold (SupportFiles/Feedback). The app deletes them from the phone once the copy here
# is checked; a capture made during the copy stays for the next one.
feedback: ## Copy the feedback captured on the iPhone into Feedback/
	$(STRICT) scripts/pull-feedback.sh "$(or $(DEVICE),$$(scripts/device-udid.sh))" $(BUNDLE_ID) Feedback

format: ## Format Swift sources in place (swift-format, .swift-format config)
	swift format format --in-place --recursive --parallel $(SWIFT_PATHS)

lint: ## Check formatting (swift-format) and the project's rules (scripts/lint-rules.py), changing nothing
	$(STRICT) swift format lint --strict --recursive --parallel $(SWIFT_PATHS); python3 -I scripts/lint-rules.py

# Xcode exports the files read-only, so -f is what lets a later run replace them. The export itself stays in the
# Mac's temporary folder.
skills: ## Export Apple's SwiftUI skills from the installed Xcode into .claude/skills/
	$(STRICT) export=$$(mktemp -d); xcrun agent skills export --output-dir "$$export" >/dev/null; \
	mkdir -p .claude/skills; cd "$$export"; cp -Rf $(SKILLS) "$(CURDIR)/.claude/skills/"; echo "Exported $(SKILLS)"

check: lint test ## Lint, then build and test on the simulator: run before calling a change done

clean: $(PROJECT)/project.pbxproj ## Remove build products
	$(STRICT) $(XCODEBUILD) clean $(PRETTY)
