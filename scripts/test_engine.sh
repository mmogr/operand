#!/bin/sh
# Runs the app's tests on an iOS simulator, an iPhone of the newest runtime
# installed, or the one OPERAND_SIMULATOR names, by its name or its identifier.
# It says which. With `ui` it runs TouchTests, which touch the app from outside
# it, but for those of the graph, which run with `ui-graph`: one job for both
# would be near its limit of time. Nor does it run those that take the README's
# pictures, which scripts/readme_pictures.sh alone does. With `engine` it runs every other test target of the app's scheme, so one
# added there is run: SymPyEngine's, the engine's contract against SymPy in the
# embedded CPython, in the app.
#
# `ui-1`, `ui-2` and `ui-3` are the tests of `ui` in three parts, each a leg of
# `make ci` and a job of its own there, side by side. Where the simulator
# cannot end the app, which is told of below, the tests of that job go on in
# another run some ten minutes later, and one job for all of them did not end
# within its time when that came twice. The first two parts run the classes
# named for them here, and the third every other class of `ui`, so a class that
# is added runs there with nothing to list.
#
# `ui-ordinary` runs the tests named for it here in a simulator of an iPhone
# that does not fold, the one `ordinary` names, where the others run in a
# closed iPhone Duo. It is a leg of `make ci` beside those, and takes no test
# from them: each of its tests runs in both. They are the ones that go by the
# size of the screen, by where the system puts the bars, which are across the
# top and the bottom there and down one side of a closed iPhone Duo, or by how it
# shows a sheet, which at half its height it draws smaller there, and the one
# that turns a phone that does not fold, which skips itself in an iPhone Duo.
# The app's build phase copies in what `make app-engine`
# installed, and fails on a bundle scripts/check_engine_bundle.sh refuses.
# It builds in a folder no other build uses; `build-app` in the Makefile says
# why.
# It then prints the readings the tests kept in the result bundle, each named
# reading, such as how long 1,000 points of a curve take; none is a limit.
# For the tests of touch it prints how long each took and its longest steps.
#
# XCTest limits how long an app may take to launch. A simulator that has just
# started is slow, and the app holds some 3,500 files, most of them Python, so
# installing it there takes much of that. For the tests of touch both are done
# before the first test (`ready`).
#
# Three things have stopped a run of the tests of touch on GitHub's machine that
# are no failure of a test. After each the tests go on in another run: those that
# passed are not run again, and the test that was cut short is, from its start,
# so every test passes one whole run of its own. That is done only while no check
# of any test has failed. A test that fails is never run again.
#
# - The simulator could not end the app, before a test's first step or in its
#   tear-down, where every check of the test has passed (`unstarted`,
#   `unended`). Most were right after a menu of the bar's whose animation
#   the system did not end, 29 of 366 tests, and 5 of 2,026 others; `Screen` in
#   Tests/TouchTests now opens those with no animation. Why the rest were is not
#   known. An app made to freeze is ended at once. On a very slow machine 6 of 53
#   endings took 5 to 11 s, and in two of those the app itself took 4 and 9 s to
#   exit. scripts/touch_watch.py prints what there is to see of the app. The
#   tests go on after this.
# - The app or the test runner did not start, and nothing else failed
#   (`unstarted`). They go on after this once.
# - The simulator stopped answering in the middle of a test, and xcodebuild
#   then waits for as long as the job may. So the tests are followed
#   (scripts/touch_watch.py), which prints when each begins and ends. A run in
#   which none has done either, or taken a step, for `stall` seconds is stopped.
#   They go on after this once. 300 s is four times the longest any one step
#   took in 99 runs that passed there, 73 s.
#
# They go on `most` times in all. The simulator is started afresh first, but
# where the app did not start. Each time is a warning on GitHub's page of the run, which names the test, and a run
# that fails after one is an error there.
#
# Two runs in one simulator end each other's app, so a run holds a lock on
# the simulator from before its build to its last reading, and a second run,
# from this checkout or another, says what it waits for and waits. The lock is
# the system's own, on a file every checkout on this Mac opens: this script
# and what it starts hold it, and it goes when they do, so a run that is
# killed leaves none. A run that is told to stop stops its xcodebuild too.
# Runs in two simulators hold a lock each and do not wait for each other. Two
# such from one checkout would build in one folder at once, and nothing here
# stops that.
set -eu

leg=${1:-}
stall=${OPERAND_STALL_SECONDS:-300}
most=3
watch=$(cd "$(dirname "$0")" && pwd)/touch_watch.py
# The classes of the first and the second part of `ui`. By the times of a run on
# GitHub's machine the tests of the three parts took 16, 14 and 9 minutes, while
# each of the nine tests that open a menu of the bar's, two to four in a part,
# waited two minutes or more for its animation. The third has the least, as a
# class that is added runs there.
first="TouchTests ClearingTouchTests"
second="LicencesTouchTests ToolsTouchTests ClosingTouchTests"
# The simulator `ui-ordinary` runs in, and its tests, each by its class and its
# name: the keypad's tabs, the edited line kept in view, a touch between two keys
# or at the edge of the bar, the bubble of tools, the largest size of text, the
# bar's menu while a title is typed, Variables, a line plotted, the graph in the
# keypad's place, a slider, and the phone turned.
# In a simulator of an iPhone 17 on iOS 27.0 all but the third took 176 s. A test that is
# renamed is renamed here too, as xcodebuild runs nothing for a name no test has
# and says nothing of it; the self-test fails on such a name.
ordinary="iPhone 17"
some="TouchTests/testEachTabShowsItsKeysAndKeepsTheLine
	TouchTests/testTheEditedLineIsShownWhenAKeyIsPressedAndWhenTheLinesHaveLessRoom
	TouchTests/testATouchJustPastAKeyOrAButtonOfTheBarIsItsOwn
	ToolsTouchTests/testTheBubbleIsBeneathTheFirstLineAndGoesWithItsLineAsTheLinesScroll
	ToolsTouchTests/testAtTheLargestTextSizeEveryToolIsReached
	TitleTouchTests/testTheBarsMenuOpensWhileATitleIsTyped
	TouchTests/testATapOnANameInVariablesShowsTheLineThatDefinesIt
	GraphTouchTests/testPlotPlotsALine
	GraphTouchTests/testATabChosenWhileTheGraphHasTheKeypadsPlaceBringsTheKeypadBack
	GraphTouchTests/testADragOfASliderIsOneStepToUndo
	TurningTouchTests/testAPhoneThatDoesNotFoldKeepsTheAppUpright"
wanted=${OPERAND_SIMULATOR:-}
case "$leg" in
engine) set -- -skip-testing:TouchTests ;;
ui | ui-3) set -- -only-testing:TouchTests -skip-testing:TouchTests/GraphTouchTests \
	-skip-testing:TouchTests/ReadmePictureTests ;;
ui-1 | ui-2 | ui-ordinary) set -- ;;
ui-graph) set -- -only-testing:TouchTests/GraphTouchTests ;;
*) echo "usage: scripts/test_engine.sh engine|ui|ui-1|ui-2|ui-3|ui-graph|ui-ordinary" >&2; exit 64 ;;
esac
case "$leg" in
ui-1) for class in $first; do set -- "$@" "-only-testing:TouchTests/$class"; done ;;
ui-2) for class in $second; do set -- "$@" "-only-testing:TouchTests/$class"; done ;;
ui-3) for class in $first $second; do set -- "$@" "-skip-testing:TouchTests/$class"; done ;;
ui-ordinary)
	for one in $some; do set -- "$@" "-only-testing:TouchTests/$one"; done
	wanted=${wanted:-$ordinary}
	;;
esac

# The simulator, as its identifier and then what it is: the one wanted, of the
# newest runtime that has one of that name, or with none wanted the first
# iPhone of the newest runtime.
found=$(xcrun simctl list devices available -j | xcrun python3 -I -c '
import json, sys
found, wanted = json.load(sys.stdin)["devices"], sys.argv[1]
print(next(("%s %s of %s" % (one["udid"], one["name"], runtime.rsplit(".", 1)[-1])
            for runtime in sorted(found, reverse=True) if ".iOS-" in runtime for one in found[runtime]
            if (wanted in (one["name"], one["udid"]) if wanted else one["name"].startswith("iPhone"))), ""))' "$wanted")
device=${found%% *}
if [ -z "$device" ] && [ -n "$wanted" ]; then
	echo "test_engine: no simulator that is installed has the name or the identifier $wanted" >&2
	exit 1
fi
[ -n "$device" ] || { echo "test_engine: no iPhone simulator is installed, and the engine's tests run in one" >&2; exit 1; }
echo "test_engine: the simulator is ${found#* }, $device"
lock="$(getconf DARWIN_USER_TEMP_DIR)operand-test-engine-$device.lock"
exec 9<> "$lock"
# hold [try]: locks the file open as 9, which every program
# started from here on has open too, and so holds locked. With `try` it does
# not wait, and exits 75 when another run holds it.
hold() {
	xcrun python3 -I -c '
import fcntl, sys
try:
    fcntl.flock(9, fcntl.LOCK_EX | (fcntl.LOCK_NB if "try" in sys.argv else 0))
except BlockingIOError:
    sys.exit(75)' "$@"
}
status=0
hold try || status=$?
if [ "$status" = 75 ]; then
	echo "test_engine: waiting for the simulator $device, held by $(cat "$lock")"
	hold
elif [ "$status" != 0 ]; then
	exit "$status"
fi
echo "process $$, from $PWD" > "$lock"

results=.build/test-$leg.xcresult
began=$(date '+%Y-%m-%d %H:%M:%S')
readings=$(mktemp -d)
output=.build/test-$leg.log
runner=
watcher=
stop() {
	[ -z "$watcher" ] || kill "$watcher" 2> /dev/null || true
	[ -z "$runner" ] || { kill "$runner" 2> /dev/null; wait "$runner"; } || true
	exit 143
}
# failures: prints each test that failed and what it said, which -quiet leaves
# out, then its steps, each with the seconds since its first, and what the app
# had on screen that has a name, but for the keys of the system's keyboard, as
# XCTest kept it when a test of touch failed. Such a test keeps a picture of the
# screen in the result bundle too.
failures() {
	xcrun python3 -I -c '
import json, subprocess, sys
def read(*what):
    return json.loads(subprocess.run(["xcrun", "xcresulttool", "get", "test-results", *what, "--path", sys.argv[1]],
                                     check=True, capture_output=True).stdout)
def show(steps, start, depth):
    for step in steps:
        at = step.get("startTime", start)
        print("  %7.2f s %s%s" % (at - start, "  " * depth, step["title"]))
        if depth < 1: show(step.get("childActivities", []), start, depth + 1)
found = read("summary")["testFailures"]
for one in found:
    print("test_engine: %s failed: %s" % (one["testName"], one["failureText"]))
for name in dict.fromkeys(one["testIdentifierString"] for one in found):
    for run in read("activities", "--test-id", name)["testRuns"]:
        steps = run.get("activities", [])
        print("test_engine: the steps of %s:" % name)
        show(steps, next((step["startTime"] for step in steps if "startTime" in step), 0), 0)
' "$results" >&2 || return
	screens=$(mktemp -d)
	xcrun xcresulttool export attachments --path "$results" --output-path "$screens" --filter 'App UI hierarchy*' > /dev/null 2>&1 || true
	for screen in "$screens"/*.txt; do
		[ -e "$screen" ] || continue
		echo "test_engine: what the app had on screen as a test failed:" >&2
		sed -n -E '/^ *Key, /d; /(identifier|label|value): /{s/ <(AX|App) element .*//; s/0x[0-9a-f]+, //; p;}' "$screen" >&2
	done
	rm -rf "$screens"
}
# unstarted: passes when all that failed is that the app or the test runner was
# not started, or that the app was not ended. A failure to start says so in one
# of the six ways XCTest is known to, and either its last step is the launch
# or, where the runner itself did not start, it has none. The words alone could come from a later launch in a test,
# and the steps alone are those of an app that crashes as it starts, which XCTest
# says in other words. The last is a runner that XCTest itself ends, as it waits
# too long before any test: one that crashes in any other place is not taken.
# That the app was not ended is taken where no step of the test itself, between
# its set-up and its tear-down, holds a failure (`unended`).
unstarted() {
	xcrun python3 -I -c '
import json, re, subprocess, sys
def read(*what):
    return json.loads(subprocess.run(["xcrun", "xcresulttool", "get", "test-results", *what, "--path", sys.argv[1]],
                                     check=True, capture_output=True).stdout)
launch = re.compile(r"Failed to launch <.*> via Xcode: Timed out while launching application via Xcode\.?"
                    r"|Failed to launch [\w.]+: Timed out attempting to launch app\.?"
                    r"|Application \x27[\w.]+\x27 does not have a process ID\.?"
                    r"|The test runner exited with code 75 before finishing running tests\..*", re.DOTALL)
runner = ["The test runner failed to initialize for UI testing. "
          "(Underlying Error: Timed out waiting for AX loaded notification)",
          "Early unexpected exit, operation never finished bootstrapping - no restart will be attempted. "
          "(Underlying Error: The test runner crashed while preparing to run tests: "
          "TouchTests-Runner at -[XCTWaiter(StallHandling) handleStalledWait:])"]
def titles(steps):
    return [re.sub(r"^(Start Test at|Open|Launch) .*", r"\1", step["title"]) for step in steps
            if step["title"] != "kXCTAttachmentScreenRecording"]
def stopped(steps, said):
    if said in runner: return titles(steps) in ([], [said])
    return (bool(launch.fullmatch(said)) and titles(steps) == ["Start Test at", "Set Up", "Open"]
            and titles(steps[-1].get("childActivities", [])) == ["Launch"])
def failed(step):
    return step.get("isAssociatedWithFailure", False) or any(map(failed, step.get("childActivities", [])))
def unended(steps, said):
    names = titles(steps)
    steps = [step for step in steps if step["title"] != "kXCTAttachmentScreenRecording"]
    own = next((at for at, name in enumerate(names) if name not in ("Start Test at", "Set Up", "Open")), len(names))
    last = len(names) - (names[-1:] == ["Tear Down"])
    return (said.startswith("Failed to terminate ") and any(map(failed, steps))
            and not any(map(failed, steps[own:last])))
found = read("summary")["testFailures"]
sys.exit(not found or not all(
    stopped(run.get("activities", []), one["failureText"]) or unended(run.get("activities", []), one["failureText"])
    for one in found
    for run in read("activities", "--test-id", one["testIdentifierString"])["testRuns"]))' "$results"
}
# durations <results>: prints how long each test of touch took in that run, in the
# order they ran, and its three longest steps, each counted until the next step
# starts, with the step of the test it is part of.
durations() {
	xcrun python3 -I -c '
import json, subprocess, sys
def read(*what):
    return json.loads(subprocess.run(["xcrun", "xcresulttool", "get", "test-results", *what, "--path", sys.argv[1]],
                                     check=True, capture_output=True).stdout)
def flat(nodes, children):
    for node in nodes:
        yield node
        yield from flat(node.get(children, []), children)
def steps_of(run):
    for whole in run.get("activities", []):
        for step in flat([whole], "childActivities"):
            if "startTime" in step:
                yield step["startTime"], step["title"] + ("" if step is whole else ", in " + whole["title"])
for test in flat(read("tests")["testNodes"], "children"):
    if test.get("nodeType") != "Test Case": continue
    print("%7.1f s %s" % (test.get("durationInSeconds", 0), test["name"]))
    for run in read("activities", "--test-id", test["nodeIdentifier"])["testRuns"]:
        steps = list(steps_of(run))
        long = [(after - start, title) for (start, title), (after, _) in zip(steps, steps[1:])]
        for seconds, title in sorted(long, reverse=True)[:3]: print("%11.1f s %s" % (seconds, title))
' "$1"
}
# drags: prints what the simulator logged of each drag since the run began,
# with the time of day: when the process iOS runs a drag in was started and was
# ready, and what the app was told. No test sees that process, and a drag it is
# late for never reaches the app. xcodebuild shuts the simulator down, and its
# log is read from inside it.
drags() {
	booted=0
	xcrun simctl boot "$device" 2> /dev/null && booted=1
	echo "test_engine: the drags the simulator logged:" >&2
	xcrun simctl spawn "$device" log show --start "$began" --style compact --info --predicate '
		(process == "launchd_sim" AND subsystem CONTAINS "DragUI.druid" AND eventMessage CONTAINS "SPAWN")
		OR (subsystem == "com.apple.DragUI" AND (eventMessage CONTAINS "Warmed up"
			OR eventMessage CONTAINS "begin drag" OR eventMessage CONTAINS "setState"))
		OR (process == "Operand" AND subsystem == "com.apple.UIKit" AND category == "Dragging"
			AND (eventMessage CONTAINS "state changing" OR eventMessage CONTAINS[c] "timed out"))' 2> /dev/null |
		sed -n 's/^[0-9]*-[0-9]*-[0-9]* //p' | cut -c1-240 >&2 || true
	[ "$booted" = 0 ] || xcrun simctl shutdown "$device" || true
}
started=
trap '[ -z "$started" ] || xcrun simctl shutdown "$device" 2> /dev/null || true; rm -rf "$readings"' EXIT
trap stop INT TERM HUP
# run <action> <option>...: has xcodebuild do it, and leaves how that ended in
# `status`.
run() {
	xcodebuild "$@" -destination "platform=iOS Simulator,id=$device" -quiet &
	runner=$!
	echo "process $runner, from $PWD" > "$lock"
	status=0
	wait "$runner" || status=$?
	runner=
}
# followed <action> <option>...: the same for a run of the tests of touch, with all
# xcodebuild says kept in `output`, and leaves whether it stalled in `stalled`:
# 0 when it did not, 3 when it did, 4 when it did after a test had failed. The
# watcher does not hold the lock, so it keeps no other run waiting.
followed() {
	rm -f "$readings/ended"
	NSUnbufferedIO=YES xcodebuild "$@" -destination "platform=iOS Simulator,id=$device" > "$output" 2>&1 &
	runner=$!
	echo "process $runner, from $PWD" > "$lock"
	xcrun python3 -I "$watch" "$output" "$runner" "$stall" "$readings/ended" $$ "$device" 9>&- &
	watcher=$!
	status=0
	wait "$runner" || status=$?
	runner=
	: > "$readings/ended"
	stalled=0
	wait "$watcher" || stalled=$?
	watcher=
	case "$stalled" in 3 | 4) status=1 ;; esac
}
products=.build/xcode-test/Build/Products
app=com.mattogrady.operand
# ready: builds the tests of touch, starts the simulator, installs the app in
# it and opens it once, on a worksheet of its own. The simulator starts once
# the build has ended: on GitHub's machine, a build beside it took 12 minutes
# where it takes one. xcodebuild would install the app inside the first test,
# as it launches what the test run names as the app under test, so the run made
# here names the test runner there. The tests open the app by its identifier.
ready() {
	since=$(date +%s)
	rm -f "$products"/*.xctestrun
	run build-for-testing -project App/Operand.xcodeproj -scheme Operand -derivedDataPath .build/xcode-test "$@"
	[ "$status" = 0 ] || exit "$status"
	mv "$products"/*.xctestrun "$products/touch.xctestrun"
	plutil -replace TouchTests.UITargetAppPath -string __TESTROOT__/Debug-iphonesimulator/TouchTests-Runner.app \
		"$products/touch.xctestrun"
	plutil -replace TouchTests.DependentProductPaths -json '["__TESTROOT__/Debug-iphonesimulator/TouchTests-Runner.app",
		"__TESTROOT__/Debug-iphonesimulator/TouchTests-Runner.app/PlugIns/TouchTests.xctest"]' "$products/touch.xctestrun"
	echo "test_engine: the tests were built after $(($(date +%s) - since)) s"
	xcrun simctl boot "$device" 2> /dev/null && started=1
	xcrun simctl bootstatus "$device" -b > /dev/null
	echo "test_engine: the simulator had started after $(($(date +%s) - since)) s"
	xcrun simctl install "$device" "$products/Debug-iphonesimulator/Operand.app"
	echo "test_engine: the app was installed after $(($(date +%s) - since)) s"
	opened
}
# opened: opens the app once and closes it. The tests find what is wrong with
# an app that does not open.
opened() {
	SIMCTL_CHILD_OPERAND_WORKSHEET_FOLDER="$readings/opened" xcrun simctl launch "$device" "$app" > /dev/null || true
	xcrun simctl terminate "$device" "$app" || true
	echo "test_engine: the app had been opened once after $(($(date +%s) - since)) s"
}
# afresh: shuts the simulator down, starts it again and opens the app, which is
# still installed in it.
afresh() {
	since=$(date +%s)
	xcrun simctl shutdown "$device" 2> /dev/null || true
	xcrun simctl boot "$device" 2> /dev/null || true
	xcrun simctl bootstatus "$device" -b > /dev/null
	echo "test_engine: the simulator had started afresh after $(($(date +%s) - since)) s"
	opened
}
# tests <option>...: runs the tests.
tests() {
	rm -rf "$results"
	if [ "$leg" = engine ]; then
		run test -project App/Operand.xcodeproj -scheme Operand -derivedDataPath .build/xcode-test \
			-resultBundlePath "$results" -collect-test-diagnostics never "$@"
	else
		followed test-without-building -xctestrun "$products/touch.xctestrun" \
			-resultBundlePath "$results" -collect-test-diagnostics never "$@"
	fi
}
[ "$leg" = engine ] || ready "$@"
# kept: keeps what a run left under a name of its own.
kept() {
	for kind in xcresult log; do
		[ ! -e ".build/test-$leg.$kind" ] || mv ".build/test-$leg.$kind" ".build/test-$leg-run-$runs.$kind"
	done
}
# unended: names each test in whose run the simulator could not end the app.
unended() {
	sed -n 's/.*: error: -\[[^ ]* \([A-Za-z0-9_]*\)\] : Failed to terminate .*/\1/p' "$output" | sort -u | paste -sd ' ' -
}
# passed: names each test that passed in the run, as xcodebuild is told to skip it.
passed() {
	sed -n "s/^Test Case '-\[\([A-Za-z0-9_]*\)\.\([A-Za-z0-9_]*\) \([A-Za-z0-9_]*\)\]' passed .*/\1\/\2\/\3/p" "$output"
}
# failed_too: has GitHub's page of the run show how the last run failed, as it
# otherwise says no more than that the job did.
failed_too() {
	how="and the log says how"
	[ "$stalled" = 0 ] || how="as it stalled"
	[ -z "$(unended)" ] || how="as the simulator could not end the app of $(unended)"
	echo "::error::test_engine: run $runs of the tests of touch failed too, $how"
}
rm -rf ".build/test-$leg-run-"*
runs=1
others=0
stalled=0
tests "$@"
while [ "$leg" != engine ] && [ "$status" != 0 ]; do
	left=$(unended)
	if [ "$stalled" = 3 ]; then
		why="it stalled, and no test had failed"
		[ -z "$left" ] || why="$why, but the simulator could not end the app of $left"
	elif [ "$stalled" = 0 ] && unstarted 2> /dev/null; then
		why="the app or the test runner was not started, before any step of a test"
		[ -z "$left" ] || why="the simulator could not end the app of $left, and no check of a test had failed"
	else
		break
	fi
	[ -n "$left" ] || others=$((others + 1))
	[ "$runs" -le "$most" ] && [ "$others" -le 1 ] || break
	[ "$stalled" = 3 ] || failures || true
	for one in $(passed); do set -- "$@" "-skip-testing:$one"; done
	kept
	echo "::warning::test_engine: run $runs of the tests of touch was cut short: $why. Run $((runs + 1)) goes on from there"
	runs=$((runs + 1))
	if [ "$stalled" = 3 ] || [ -n "$left" ]; then afresh; fi
	tests "$@"
done
if [ "$runs" != 1 ]; then
	echo "test_engine: the tests of touch took $runs runs, and none that passed in one was run in the next" >&2
	[ "$status" = 0 ] || failed_too
fi
if [ "$status" != 0 ]; then
	# A run that stalled has said where, and what failed before it did.
	if [ "$stalled" = 0 ]; then
		failures || echo "test_engine: no test's failure can be read from $results" >&2
		[ "$leg" = engine ] || drags
	fi
	exit "$status"
fi
[ "$leg" = engine ] || echo "test_engine: how long each test of touch took, and its longest steps:"
for one in ".build/test-$leg-run-"*.xcresult "$results"; do
	[ -e "$one" ] || continue
	# A run that was stopped leaves results that cannot be read.
	[ "$one" = "$results" ] || [ -e "$one/Info.plist" ] || { echo "test_engine: $one was stopped, and how long its tests took is above"; continue; }
	[ "$leg" = engine ] || durations "$one" || echo "test_engine: no test's time can be read from $one" >&2
	# It gives no second result into a folder.
	into="$readings/$(basename "$one" .xcresult)"
	mkdir "$into"
	xcrun xcresulttool export attachments --path "$one" --output-path "$into" --filter 'reading*' > /dev/null || [ "$one" != "$results" ]
done
[ -n "$(find "$readings" -name '*.txt')" ] || exit 0
echo "Read through the engine in an iPhone simulator on this Mac:"
find "$readings" -name '*.txt' -exec cat {} + | sort
