#!/bin/sh
# For a scripts/test_engine.sh that lets two runs into one simulator at once,
# keeps a run waiting for one that is gone, passes a run whose tests failed,
# does not say which, or the steps it took, or what the simulator logged of a
# drag, or builds in the folder that `make build-app` builds in. The script
# runs as it is, in two folders that stand for two checkouts, with an
# xcodebuild and a list of simulators that are made up, so
# nothing is built and no simulator is started. The made-up xcodebuild notes
# when it starts and ends, and stays until it is let go.
set -eu

selftest=test_engine_selftest
root=$(cd "$(dirname "$0")/.." && pwd)
scratch=$(mktemp -d)
# No simulator has this name, so the lock is this self-test's own.
device="selftest-$$"
lock="$(getconf DARWIN_USER_TEMP_DIR)operand-test-engine-$device.lock"
trap 'touch "$scratch/go"; rm -rf "$scratch" "$lock"' EXIT
mkdir -p "$scratch/bin" "$scratch/first/.build" "$scratch/second/.build"
log="$scratch/log"
: > "$log"
failed=0

cat > "$scratch/bin/xcrun" <<STUB
#!/bin/sh
case "\$1" in
simctl)
	[ "\$2" != spawn ] || { echo "0000-00-00 11:05:49.000 planted drag \$3"; exit; }
	[ "\$2" = list ] || exit 0
	echo '{"devices": {"com.apple.CoreSimulator.SimRuntime.iOS-27-1": [{"udid": "$device", "name": "iPhone"}]}}' ;;
xcresulttool)
	case "\$2 \$4" in
	"get summary") echo '{"testFailures": [{"testName": "planted()", "failureText": "It did not happen", "testIdentifierString": "Planted/planted()"}]}' ;;
	"get activities") echo '{"testRuns": [{"activities": [{"title": "Set Up", "startTime": 5}, {"title": "Tap", "startTime": 7.5, "childActivities": [{"title": "Find", "startTime": 7.75}]}]}]}' ;;
	esac ;;
*) exec /usr/bin/xcrun "\$@" ;;
esac
STUB
cat > "$scratch/bin/xcodebuild" <<STUB
#!/bin/sh
name=\$(basename "\$PWD")
echo "\$*" > "$scratch/\$name.asked"
echo "\$name starts" >> "$log"
tries=0
while [ ! -e "$scratch/go" ] && [ "\$tries" -lt 600 ]; do sleep 0.1; tries=\$((tries + 1)); done
echo "\$name ends" >> "$log"
[ ! -e "$scratch/fail" ]
STUB
chmod +x "$scratch/bin/xcrun" "$scratch/bin/xcodebuild"

# start <folder>: starts the script there, as the process `started`.
start() {
	(cd "$scratch/$1" && PATH="$scratch/bin:$PATH" exec "$root/scripts/test_engine.sh") > "$scratch/$1.out" 2>&1 &
	started=$!
}

# holds <text> <file>: waits, for at most 30 s, until the file holds the text.
holds() {
	tries=0
	until grep -Fq -- "$1" "$2" 2> /dev/null; do
		tries=$((tries + 1))
		[ "$tries" -lt 300 ] || return 1
		sleep 0.1
	done
}

# verdict <status> <what>: says what held when the status is 0, or fails.
verdict() {
	if [ "$1" = 0 ]; then
		echo "$2"
	else
		echo "$selftest: it is not so that $2:" >&2
		cat "$log" "$scratch"/*.out >&2
		failed=1
	fi
}

start first
first=$started
holds 'first starts' "$log" || true
start second
second=$started
status=1
if holds 'waiting for the simulator' "$scratch/second.out" && ! grep -Fq 'second starts' "$log" &&
	grep -Eq 'held by process [0-9]+, from .*/first$' "$scratch/second.out"; then status=0; fi
verdict "$status" "a second run waits for the first, and names it"
touch "$scratch/go"
status=0
wait "$first" || status=1
wait "$second" || status=1
[ "$(tr '\n' ' ' < "$log")" = 'first starts first ends second starts second ends ' ] || status=1
verdict "$status" "the second run starts once the first has ended, and both pass"

for signal in TERM KILL; do
	rm -f "$scratch/go"
	: > "$log"
	start first
	first=$started
	holds 'first starts' "$log" || true
	runner=$(sed 's/process \([0-9]*\),.*/\1/' "$lock")
	if [ "$signal" = TERM ]; then
		# Sent to the script alone, which is to stop its xcodebuild.
		kill -TERM "$first"
	else
		kill -KILL "$first" "$runner"
	fi
	wait "$first" 2> /dev/null || true
	start second
	second=$started
	# It starts while nothing has let the first go. What the first started
	# may hold the lock for the moment it takes to end.
	status=0
	holds 'second starts' "$log" || status=1
	touch "$scratch/go"
	wait "$second" || status=1
	! grep -Fq 'first ends' "$log" || status=1
	verdict "$status" "a run after one ended by $signal goes ahead"
done

touch "$scratch/fail"
start first
status=1
wait "$started" || status=0
verdict "$status" "a run whose tests fail fails"
status=0
grep -Fqx 'test_engine: planted() failed: It did not happen' "$scratch/first.out" || status=1
verdict "$status" "it names each test that failed, with what it said"
status=0
grep -Fqx '     2.75 s   Find' "$scratch/first.out" || status=1
verdict "$status" "it gives the steps of a test that failed, with when each came"
status=0
grep -Fqx "11:05:49.000 planted drag $device" "$scratch/first.out" || status=1
verdict "$status" "it gives what the simulator logged of the drags"

# folder: the DerivedData an xcodebuild line names.
folder() {
	tr -s '[:space:]' '\n' | sed -n '/^-derivedDataPath$/{n;p;}'
}
tests=$(folder < "$scratch/first.asked")
app=$(make -n -C "$root" build-app | folder)
status=0
[ -n "$tests" ] && [ -n "$app" ] && [ "$tests" != "$app" ] || status=1
verdict "$status" "the tests and make build-app each build in a folder of their own"

exit "$failed"
