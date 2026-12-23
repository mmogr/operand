#!/bin/sh
# Runs the app's tests on an iOS simulator, an iPhone of the newest runtime
# installed. With `ui` it runs TouchTests, which touch the app from outside
# it, but for those of the graph, which run with `ui-graph`: one job for both
# would be near its limit of time. With `engine` it runs every other test target of the app's scheme, so one
# added there is run: SymPyEngine's, the engine's contract against SymPy in the
# embedded CPython, in the app.
# The app's build phase copies in what `make app-engine`
# installed, and fails on a bundle scripts/check_engine_bundle.sh refuses.
# It builds in a folder no other build uses; `build-app` in the Makefile says
# why.
# It then prints the readings the tests kept in the result bundle, each named
# reading, such as how long 1,000 points of a curve take; none is a limit.
# For the tests of touch it prints how long each took and its longest steps.
#
# XCTest limits how long an app may take to launch. A simulator that has just
# started is slow, and the app holds some 3,700 files, most of them Python, so
# installing it there takes much of that. For the tests of touch both are done
# before the first test (`ready`). When the app or the test runner still did not start, and
# that is all that failed, the tests of touch run once more, and the output says
# so (`unstarted`). No other failure is run again.
#
# Two runs in one simulator end each other's app, so a run holds a lock on
# the simulator from before its build to its last reading, and a second run,
# from this checkout or another, says what it waits for and waits. The lock is
# the system's own, on a file every checkout on this Mac opens: this script
# and what it starts hold it, and it goes when they do, so a run that is
# killed leaves none. A run that is told to stop stops its xcodebuild too.
set -eu

leg=${1:-}
case "$leg" in
engine) set -- -skip-testing:TouchTests ;;
ui) set -- -only-testing:TouchTests -skip-testing:TouchTests/GraphTouchTests ;;
ui-graph) set -- -only-testing:TouchTests/GraphTouchTests ;;
*) echo "usage: scripts/test_engine.sh engine|ui|ui-graph" >&2; exit 64 ;;
esac

device=$(xcrun simctl list devices available -j | xcrun python3 -I -c '
import json, sys
found = json.load(sys.stdin)["devices"]
print(next((one["udid"] for runtime in sorted(found, reverse=True) if ".iOS-" in runtime
            for one in found[runtime] if one["name"].startswith("iPhone")), ""))')
[ -n "$device" ] || { echo "test_engine: no iPhone simulator is installed, and the engine's tests run in one" >&2; exit 1; }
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
runner=
stop() {
	[ -z "$runner" ] || { kill "$runner" 2> /dev/null; wait "$runner"; } || true
	exit 143
}
# failures: prints each test that failed and what it said, which -quiet leaves
# out, then its steps, each with the seconds since its first. A test of touch
# keeps what was on screen in the result bundle too.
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
' "$results" >&2
}
# unstarted: passes when all that failed is that the app or the test runner was
# not started. Each failure says so in one of the four ways XCTest is known to,
# and either its last step is the launch or, where the runner itself did not
# start, it has none. The words alone could come from a later launch in a test,
# and the steps alone are those of an app that crashes as it starts, which XCTest
# says in other words. The fourth is a runner that XCTest itself ends, as it waits
# too long before any test: one that crashes in any other place is not taken.
unstarted() {
	xcrun python3 -I -c '
import json, re, subprocess, sys
def read(*what):
    return json.loads(subprocess.run(["xcrun", "xcresulttool", "get", "test-results", *what, "--path", sys.argv[1]],
                                     check=True, capture_output=True).stdout)
launch = re.compile(r"Failed to launch <.*> via Xcode: Timed out while launching application via Xcode\.?"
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
found = read("summary")["testFailures"]
sys.exit(not found or not all(
    stopped(run.get("activities", []), one["failureText"]) for one in found
    for run in read("activities", "--test-id", one["testIdentifierString"])["testRuns"]))' "$results"
}
# durations: prints how long each test of touch took, in the order they ran, and its
# three longest steps, each counted until the next step starts, with the step of
# the test it is part of.
durations() {
	echo "test_engine: how long each test of touch took, and its longest steps:"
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
' "$results"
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
	# The tests find what is wrong with an app that does not open.
	SIMCTL_CHILD_OPERAND_WORKSHEET_FOLDER="$readings/opened" xcrun simctl launch "$device" "$app" > /dev/null || true
	xcrun simctl terminate "$device" "$app" || true
	echo "test_engine: the app had been opened once after $(($(date +%s) - since)) s"
}
# tests <option>...: runs the tests.
tests() {
	rm -rf "$results"
	if [ "$leg" = engine ]; then
		run test -project App/Operand.xcodeproj -scheme Operand -derivedDataPath .build/xcode-test \
			-resultBundlePath "$results" -collect-test-diagnostics never "$@"
	else
		run test-without-building -xctestrun "$products/touch.xctestrun" \
			-resultBundlePath "$results" -collect-test-diagnostics never "$@"
	fi
}
[ "$leg" = engine ] || ready "$@"
again=
tests "$@"
if [ "$status" != 0 ] && [ "$leg" != engine ] && unstarted 2> /dev/null; then
	failures || true
	again="the tests of touch ran twice: the first time the app or the test runner was not started, before any step of a test"
	echo "test_engine: the app or the test runner was not started, and nothing else failed, so the tests of touch run once more" >&2
	rm -rf ".build/test-$leg-not-started.xcresult"
	mv "$results" ".build/test-$leg-not-started.xcresult"
	tests "$@"
fi
[ -z "$again" ] || echo "test_engine: $again" >&2
if [ "$status" != 0 ]; then
	failures || echo "test_engine: no test's failure can be read from $results" >&2
	[ "$leg" = engine ] || drags
	exit "$status"
fi
[ "$leg" = engine ] || durations || echo "test_engine: no test's time can be read from $results" >&2
xcrun xcresulttool export attachments --path "$results" --output-path "$readings" --filter 'reading*' > /dev/null
[ -n "$(find "$readings" -name '*.txt')" ] || exit 0
echo "Read through the engine in an iPhone simulator on this Mac:"
find "$readings" -name '*.txt' -exec cat {} + | sort
