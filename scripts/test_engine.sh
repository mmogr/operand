#!/bin/sh
# Runs the app's tests on an iOS simulator, an iPhone of the newest runtime
# installed: SymPyEngine's, the engine's contract against SymPy in the
# embedded CPython, in the app, and TouchTests, which touch the app from
# outside it. With an argument it runs the test target of that name alone.
# The app's build phase copies in what `make app-engine`
# installed, and fails on a bundle scripts/check_engine_bundle.sh refuses.
# It builds in a folder no other build uses; `build-app` in the Makefile says
# why.
# It then prints the readings the tests kept in the result bundle, each named
# reading, such as how long 1,000 points of a curve take; none is a limit.
#
# Two runs in one simulator end each other's app, so a run holds a lock on
# the simulator from before its build to its last reading, and a second run,
# from this checkout or another, says what it waits for and waits. The lock is
# the system's own, on a file every checkout on this Mac opens: this script
# and what it starts hold it, and it goes when they do, so a run that is
# killed leaves none. A run that is told to stop stops its xcodebuild too.
set -eu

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

results=.build/test-engine.xcresult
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
trap 'rm -rf "$readings"' EXIT
trap stop INT TERM HUP
rm -rf "$results"
xcodebuild test -project App/Operand.xcodeproj -scheme Operand -destination "platform=iOS Simulator,id=$device" \
	-derivedDataPath .build/xcode-test -resultBundlePath "$results" -quiet -collect-test-diagnostics never ${1:+"-only-testing:$1"} &
runner=$!
echo "process $runner, from $PWD" > "$lock"
status=0
wait "$runner" || status=$?
runner=
if [ "$status" != 0 ]; then
	failures || echo "test_engine: no test's failure can be read from $results" >&2
	exit "$status"
fi
xcrun xcresulttool export attachments --path "$results" --output-path "$readings" --filter 'reading*' > /dev/null
[ -n "$(find "$readings" -name '*.txt')" ] || exit 0
echo "Read through the engine in an iPhone simulator on this Mac:"
find "$readings" -name '*.txt' -exec cat {} + | sort
