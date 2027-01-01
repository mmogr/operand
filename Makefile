# `make ci` runs every check, in order. Each check below says what failure it
# exists for.

SWIFT_SOURCES := Package.swift Sources Tests App/Operand SymPyEngine/Sources Trial/EngineTrial

# The tools tools.lock pins, as `make bootstrap` installs them. Each is run by
# its path here, so a missing tool fails the check that needs it rather than
# another copy on PATH running in its place.
export TOOLS_DIR := .build/tools
TOOLS := $(TOOLS_DIR)/bin

# The scripts' Python writes no bytecode beside them, so none can be committed;
# .gitignore leaves out what Python run another way writes.
export PYTHONDONTWRITEBYTECODE := 1

.PHONY: bootstrap engine-bootstrap project workflow toolchain fmt fmt-check lint check-workflows check-trial enforce check-reads check-boundaries check-network check-print check-switches check-clock check-one-key-table check-size check-project check-folders check-fixtures check-icon check-bridge check-claims check-adrs check-version check-markers build build-app build-trial test unused selftest ci

# Installs each tool at the version and checksum tools.lock pins.
bootstrap:
	scripts/install_tools.sh

# Installs the interpreter, SymPy and mpmath the engine trial is built from,
# each at the version and checksum python.lock pins, into .build/engine.
engine-bootstrap:
	scripts/install_python.sh

# Installs the interpreter, SymPy and mpmath the app embeds, at the versions
# and checksums python.lock pins, into .build/python: the same install as the
# trial's, apart from it, and with no development tool. Then compiles them to
# bytecode with that interpreter, which needs a simulator installed; the app's
# build phase does so too where this has not, and compiles the bridge.
.PHONY: app-engine
app-engine:
	ENGINE_DIR=.build/python PYTHON_NAMES="python sympy mpmath" scripts/install_python.sh
	ENGINE_DIR=.build/python scripts/engine_bytecode.sh

# Compiles the trial's to bytecode with the pinned interpreter itself, so the trial
# does not compile what it imports on every launch.
.PHONY: engine-bytecode
engine-bytecode: engine-bootstrap
	scripts/engine_bytecode.sh

# Writes App/Operand.xcodeproj from App/project.yml, and
# Trial/EngineTrial.xcodeproj from Trial/project.yml; both are committed.
# xcodegen names the package's entry in the project after the last component
# of the package's path, which would be the name of the folder the
# repository is cloned into. The spec is read through a link named Operand,
# so the project is the same in every clone.
project:
	mkdir -p .build/project
	ln -sfn ../.. .build/project/Operand
	$(TOOLS)/xcodegen generate --quiet --spec .build/project/Operand/App/project.yml
	$(TOOLS)/xcodegen generate --quiet --spec Trial/project.yml

# For a build made with an Xcode other than the one ADR 0007 pins, or a check
# run with a tool other than the one tools.lock pins. The selected Xcode must
# read the version .xcode-version names and the build scripts/check_xcode.sh
# holds, and each tool the version tools.lock pins. Each version is printed.
toolchain:
	@status=0; \
	scripts/check_xcode.sh || status=1; \
	scripts/check_tools.sh || status=1; \
	exit $$status

# Writes fixtures/expressions.json, the encoded form's cases that the Swift
# tests and the engine's tests read, from the Swift definitions; it is
# committed, and `make check-fixtures` fails when it is not what this writes.
.PHONY: fixtures
fixtures:
	swift run -q FixtureWriter fixtures/expressions.json

# Writes App/AppIcon.icon, the app's icon, from the drawing in
# Tests/IconWriter, which is its one source; it is committed, and `make
# check-icon` fails when it is not what this writes. In Release, as unoptimised
# it takes 20 seconds.
.PHONY: icon
icon:
	swift run -q -c release IconWriter App/AppIcon.icon

# Writes .github/workflows/ci.yml and the toolchain action from the legs of
# `ci`; both are committed, and `make lint` fails when either differs.
workflow:
	xcrun python3 -I scripts/render_workflow.py

fmt:
	swift format format --in-place --recursive $(SWIFT_SOURCES)

# For a Swift file that is not as swift-format writes it, so a diff holds only
# the change and never a reflow of what was there.
fmt-check:
	swift format lint --strict --recursive $(SWIFT_SOURCES)

# For a SwiftLint rule broken in the Swift sources (--strict makes a warning
# fail as an error does), a shellcheck finding in a script, a mistake in a
# workflow, which includes a shellcheck finding in a `run:` block, and what
# check-workflows and check-trial refuse. actionlint reads
# .github/actionlint.yaml. Each runs even when one before it fails, so one
# finding does not hide another.
lint:
	@status=0; \
	$(TOOLS)/swiftlint lint --strict --quiet || status=1; \
	$(TOOLS)/shellcheck -x -f gcc scripts/*.sh || status=1; \
	$(TOOLS)/actionlint -shellcheck=$(TOOLS)/shellcheck || status=1; \
	for check in check-workflows check-trial; do $(MAKE) --no-print-directory $$check || status=1; done; \
	exit $$status

# For a workflow that breaks the rules scripts/check_workflows.py holds.
check-workflows:
	@SHELLCHECK=$(TOOLS)/shellcheck scripts/check_workflows.sh

# For an engine trial that the app's project reaches, that shares the app's
# bundle identifier, or that lets a warning pass; scripts/check_trial.py says
# what it holds and what it does not see.
check-trial:
	@scripts/check_trial.sh

# For source that breaks a rule it is held to. Each check is a target of its
# own and runs even when one before it fails. check-reads runs first and fails
# each Swift file the checks cannot read; the rest are told so with
# READS_CHECKED=1 and leave it to check-reads, so it is reported once.
CHECKS := check-boundaries check-network check-privacy check-bridge check-print check-switches check-clock check-one-key-table check-size check-project check-folders check-fixtures check-icon check-claims check-adrs check-version check-markers
enforce:
	@status=0; \
	$(MAKE) --no-print-directory check-reads || status=1; \
	for check in $(CHECKS); do READS_CHECKED=1 $(MAKE) --no-print-directory $$check || status=1; done; \
	exit $$status

# For a Swift file the checks would read other than as the compiler does.
check-reads:
	@scripts/check_swift_reads.sh

# For an import a module may not make, and for code outside the module table.
check-boundaries:
	@scripts/check_boundaries.sh

# For source that opens a network connection, which ADR 0001 rules out.
check-network:
	@scripts/check_no_network.sh

# For a privacy manifest that says data is collected or tracked.
check-privacy:
	@scripts/check_privacy.sh

# For a bridge that reads a string as an expression or as code.
check-bridge:
	@scripts/check_bridge.sh

# For a print left in the shipped code.
check-print:
	@scripts/check_no_print.sh

# For a switch of the tests' that a release build of the app has too.
check-switches:
	@scripts/check_test_switches.sh

# For a marker of an unresolved merge left in a file.
check-markers:
	@scripts/check_conflict_markers.sh

# For a clock read or a random draw outside a view.
check-clock:
	@scripts/check_time_is_an_argument.sh

# For a key's text written in the Keypad module outside its key table.
check-one-key-table:
	@scripts/check_one_key_table.sh

# For a Swift file over 250 lines of code or 400 in all.
check-size:
	@scripts/check_file_size.sh

# For a committed Xcode project that is not what `make project` writes.
check-project:
	@scripts/check_project_is_current.sh

# For a file Xcode does not compile in a folder a project names, which it would
# copy into the bundle of the app or a test.
check-folders:
	@scripts/check_project_folders.sh

# For a fixtures/expressions.json that is not what `make fixtures` writes.
check-fixtures:
	@scripts/check_fixtures_are_current.sh

# For an App/AppIcon.icon that is not what `make icon` writes.
check-icon:
	@scripts/check_icon_is_current.sh

# For a claim about what the app does whose test or check does not exist.
check-claims:
	@scripts/check_readme_claims.sh

# For a decision or a log docs/adr/README.md does not list.
check-adrs:
	@scripts/check_adr_index.sh

# For an app version that a release would not write, or has not written.
check-version:
	@scripts/check_version.sh

# For a compiler warning in a library target, which Package.swift makes an
# error, and for one the compiler makes no error of whatever it is told, such
# as a main-actor value of a view read off that actor, which
# scripts/build_warnings.sh fails the build for. The test targets compile in
# `make test`.
build:
	scripts/build_warnings.sh swift build

# For a compiler warning in the app target or SymPyEngine, which
# App/project.yml makes an error, for one in them or in the package as Xcode
# builds it that the compiler makes no error of (scripts/build_warnings.sh),
# for an app target that does not build for
# the simulator, for an app bundle scripts/check_engine_bundle.sh refuses,
# for an app without its icon, and for one that is not for iPhone alone. It
# installs what the app embeds first, which
# downloads it on the first run. Its DerivedData is kept under .build, so a copy of the tree
# builds in a folder of its own, and apart from that of `make test-engine`.
# The app built with its tests has some of the package as frameworks. Xcode
# made an app that crashed from a folder that held a build of the tests from
# an earlier commit, and failed to build the tests the other way round.
build-app: app-engine
	scripts/build_warnings.sh xcodebuild build -project App/Operand.xcodeproj -scheme Operand -configuration Debug \
		-destination 'generic/platform=iOS Simulator' -derivedDataPath .build/xcode-app -quiet
	@scripts/check_app_icon.sh .build/xcode-app/Build/Products/Debug-iphonesimulator/Operand.app
	@scripts/check_app_device_family.sh .build/xcode-app/Build/Products/Debug-iphonesimulator/Operand.app

# For an engine trial that does not build for the simulator, in Release as its
# readings are taken, with the interpreter, SymPy and mpmath python.lock pins.
# It installs them first, which
# downloads them on the first run. scripts/check_trial.sh, in `make lint`,
# holds that the trial's project makes a Swift compiler warning an error, and
# that this target names engine-bootstrap.
build-trial: engine-bootstrap engine-bytecode
	xcodebuild build -project Trial/EngineTrial.xcodeproj -scheme EngineTrial -configuration Release \
		-destination 'generic/platform=iOS Simulator' -derivedDataPath .build/xcode-trial -quiet

# Not a check: the engine trial's readings, which docs/adr/log-0003.md waits
# on, printed beside their marks. Builds the trial in Release for the device
# DEVICE names, a simulator or a paired iPhone, and for a phone signs it with
# the team TEAM identifies, as in
#   make engine-trial DEVICE='iPhone Duo'
#   make engine-trial DEVICE=<name or identifier> TEAM=<identifier>
.PHONY: engine-trial
engine-trial: engine-bytecode
	@xcrun python3 -I -B scripts/engine_trial.py

# Not a check: the signposted intervals a debug build of the app wrote to its
# log as each ended, read from the file LOG names, with no Instruments: how
# many of each there were, their median, their 95th percentile and the
# longest, and which of `First frame` and `Engine ready` ended first.
# scripts/phone_readings.py says how an app is started so that its log is in a
# file, on a phone or in a simulator.
#   make phone-readings LOG=<file>
.PHONY: phone-readings
phone-readings:
	@xcrun python3 -I -B scripts/phone_readings.py "$$LOG"

# Not a check: SymPy's own tests, with pytest and hypothesis, on the pinned
# interpreter on this Mac, which docs/adr/log-0003.md records. It prints the
# counts for each of SymPy's subpackages, and each failure with its first
# line. scripts/engine_sympy_tests.sh says how.
.PHONY: engine-sympy-tests
engine-sympy-tests: engine-bootstrap
	@scripts/engine_sympy_tests.sh

# Not part of `make ci`, as it takes some minutes: for a cancel that spoils a
# later answer, in fresh processes of the pinned interpreter on this Mac.
# scripts/engine_cancels.sh says how.
.PHONY: engine-cancels
engine-cancels: engine-bytecode
	@scripts/engine_cancels.sh

# For a bridge that does not answer as fixtures/expressions.json says, or
# lets an exception's text out: its tests, on the interpreter python.lock
# pins, in an iOS simulator, as the app runs it. It installs the archives
# first, which downloads them on the first run.
.PHONY: test-bridge
test-bridge: engine-bootstrap
	scripts/test_bridge.sh

# For a change that makes solve refuse more equations, answer more of them
# wrongly, lose a true "no solution" or make the modules of its method longer,
# and for a judge of its answers that passes a wrong one: the tests of
# solving/, and a short run of one seed on the interpreter python.lock pins.
# scripts/measure_solve.sh says how.
.PHONY: test-solve
test-solve: engine-bootstrap
	scripts/measure_solve.sh test

# Not a check: how often solve refuses an equation drawn at random from the
# class ADR 0012 gives, how often it answers wrongly, why, and how long it
# takes, by kind, in a minute or two. For example
#   make measure-solve SEED=31 COUNT=400
#   make measure-solve SET=written
#   make measure-solve BESIDE=<another checkout>    both bridges, side by side
#   make measure-solve SET=saved                    each saved reply that changed
.PHONY: measure-solve
measure-solve: engine-bootstrap
	@scripts/measure_solve.sh

# For a test that fails, and for a compiler warning in a test target, one the
# compiler makes no error of too (scripts/build_warnings.sh).
test:
	scripts/build_warnings.sh swift test

# For an engine that breaks its contract (TestSupport's EngineContract) with
# SymPy in the embedded CPython: SymPyEngine's tests, in the app, on an iOS
# simulator, and those of any test target the app's scheme gains. It installs
# what the app embeds first.
.PHONY: test-engine
test-engine: app-engine
	scripts/test_engine.sh engine

# For a touch that does not do in the app what it should: TouchTests, in the
# same build and simulator, but those of the graph, which `make test-ui-graph`
# runs.
.PHONY: test-ui
test-ui: app-engine
	scripts/test_engine.sh ui

# The legs of `make ci` that run the tests of `make test-ui`, in three parts,
# so CI runs them side by side, and a simulator that cannot end the app, after
# which the tests of a job go on some ten minutes later, costs one part its
# time and not all of them. scripts/test_engine.sh says which classes are in
# which part: one that is added is in the third, with nothing to list.
.PHONY: test-ui-1 test-ui-2 test-ui-3
test-ui-1 test-ui-2 test-ui-3: app-engine
	scripts/test_engine.sh $(@:test-%=%)

# Takes the pictures the README shows again, of the app in a simulator of its own.
.PHONY: readme-pictures
readme-pictures: app-engine
	scripts/readme_pictures.sh

.PHONY: test-ui-graph
test-ui-graph: app-engine
	scripts/test_engine.sh ui-graph

# For a touch that does not do in an iPhone that does not fold what it does in
# a closed iPhone Duo: the tests of touch scripts/test_engine.sh names for it,
# which go by the size of the screen or by how the system puts the bars and a
# sheet there, in a simulator of an iPhone 17. The legs above run them in the Duo too, and this
# one takes the place of none. OPERAND_SIMULATOR names another simulator, for
# this leg or any of those, as in
#   OPERAND_SIMULATOR='iPhone 18 Pro Max' make test-ui-ordinary
.PHONY: test-ui-ordinary
test-ui-ordinary: app-engine
	scripts/test_engine.sh ui-ordinary

# For Swift in the package, its tests or the app that nothing uses. It builds
# both afresh, for the index periphery reads, so it installs what the app
# embeds first.
unused: app-engine
	@scripts/check_unused.sh

# For a check that passes what it exists to refuse. Every scripts/*_selftest.sh
# plants violations and fails unless each check refuses its plant, printing a
# line for each. A self-test that prints nothing planted nothing, and a run
# that finds no self-test has checked nothing; both fail. The loop's own
# self-test runs first, outside the loop, because a loop that ignored a
# failure would ignore that one's too; the loop runs it again with the rest.
#
# PART=2/3 runs the second of three parts: of the self-tests in sorted order,
# the 2nd, the 5th, the 8th and so on. A self-test's part comes from its place
# alone, so each is in exactly one, whatever is added or renamed. Without PART
# there is one part, all of them. Only make's command line sets it, so a PART
# in the environment leaves none out. A PART that is not two digits with the
# first from 1 to the second fails, and so does a part with no self-test.
PART = 1/1
selftest:
	@scripts/selftest_loop_selftest.sh
	@part='$(PART)'; mine=$${part%/*}; parts=$${part#*/}; \
	case "$$part" in [1-9]/[1-9]) ;; *) mine=1; parts=0 ;; esac; \
	[ "$$mine" -le "$$parts" ] || { echo "selftest: PART is '$$part', which is no part, such as 1/3, 2/3 or 3/3" >&2; exit 1; }; \
	found=0; place=0; \
	for t in scripts/*_selftest.sh; do \
		[ -e "$$t" ] || continue; \
		place=$$((place % parts + 1)); \
		[ "$$place" = "$$mine" ] || continue; \
		found=1; \
		echo "== $$t"; \
		out=$$("$$t") || { printf '%s\n' "$$out"; exit 1; }; \
		[ -n "$$out" ] || { echo "selftest: $$t printed nothing, so it planted nothing" >&2; exit 1; }; \
		printf '%s\n' "$$out"; \
	done; \
	[ "$$found" = 1 ] || { echo "selftest: no scripts/*_selftest.sh in part $$part, so no check was tested" >&2; exit 1; }

# The legs of `make ci` that run the self-tests, a third of them each, so CI
# runs them side by side and no job is near its limit of time.
.PHONY: selftest-1 selftest-2 selftest-3
selftest-1 selftest-2 selftest-3:
	@$(MAKE) --no-print-directory selftest PART=$(@:selftest-%=%)/3

ci: toolchain fmt-check lint enforce build build-app build-trial test test-bridge test-solve test-engine test-ui-1 test-ui-2 test-ui-3 test-ui-graph test-ui-ordinary unused selftest-1 selftest-2 selftest-3
