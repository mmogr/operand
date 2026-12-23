#!/bin/sh
# Runs SymPyEngine's tests, the engine's contract against SymPy in the
# embedded CPython, in the app on an iOS simulator: an iPhone of the newest
# runtime installed. The app's build phase copies in what `make app-engine`
# installed, and fails on a bundle scripts/check_engine_bundle.sh refuses.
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
trap 'rm -rf "$readings"' EXIT
trap stop INT TERM HUP
rm -rf "$results"
xcodebuild test -project App/Operand.xcodeproj -scheme Operand -destination "platform=iOS Simulator,id=$device" \
	-derivedDataPath .build/xcode -resultBundlePath "$results" -quiet &
runner=$!
echo "process $runner, from $PWD" > "$lock"
wait "$runner"
runner=
xcrun xcresulttool export attachments --path "$results" --output-path "$readings" --filter 'reading*' > /dev/null
echo "Read through the engine in an iPhone simulator on this Mac:"
find "$readings" -name '*.txt' -exec cat {} + | sort
