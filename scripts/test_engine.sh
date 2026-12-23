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
# durations: prints how long each test of touch took, in the order they ran, and its
# three longest steps, each counted until the next step starts.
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
for test in flat(read("tests")["testNodes"], "children"):
    if test.get("nodeType") != "Test Case": continue
    print("%7.1f s %s" % (test.get("durationInSeconds", 0), test["name"]))
    for run in read("activities", "--test-id", test["nodeIdentifier"])["testRuns"]:
        steps = [step for step in flat(run.get("activities", []), "childActivities") if "startTime" in step]
        long = [(after["startTime"] - step["startTime"], step["title"]) for step, after in zip(steps, steps[1:])]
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
trap 'rm -rf "$readings"' EXIT
trap stop INT TERM HUP
rm -rf "$results"
xcodebuild test -project App/Operand.xcodeproj -scheme Operand -destination "platform=iOS Simulator,id=$device" \
	-derivedDataPath .build/xcode-test -resultBundlePath "$results" -quiet -collect-test-diagnostics never "$@" &
runner=$!
echo "process $runner, from $PWD" > "$lock"
status=0
wait "$runner" || status=$?
runner=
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
