#!/bin/sh
# For a scripts/test_engine.sh that lets two runs into one simulator at once,
# keeps a run waiting for one that is gone, passes a run whose tests failed,
# does not say which, or the steps it took, or what the simulator logged of a
# drag, or builds in the folder that `make build-app` builds in; and for a test
# target of the app that `make test-engine` and `make test-ui` leave out, or
# both run. The script runs as it is, in two folders that stand for two
# checkouts, with an xcodebuild and a list of simulators that are made up, so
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

# leg <target>: what `make <target>` asks of the script.
leg() {
	make -n -C "$root" "$1" | sed -n 's|^scripts/test_engine.sh ||p'
}
engine=$(leg test-engine)
touch=$(leg test-ui)

# start <folder> <leg>: starts the script there, as the process `started`.
start() {
	(cd "$scratch/$1" && PATH="$scratch/bin:$PATH" exec "$root/scripts/test_engine.sh" "$2") > "$scratch/$1.out" 2>&1 &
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

start first "$engine"
first=$started
holds 'first starts' "$log" || true
start second "$touch"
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

# once <project>: passes when each test target of the Xcode project runs in one
# of the two runs above and not in both, by what each asked of xcodebuild and
# whether the scheme runs the target at all.
once() {
	plutil -convert json -o "$scratch/project.json" "$1/project.pbxproj"
	xcrun python3 -I -c '
import json, sys, xml.etree.ElementTree as xml
project, scheme, *runs = sys.argv[1:]
targets = {one["name"] for one in json.load(open(project))["objects"].values()
           if one.get("productType", "").endswith((".unit-test", ".ui-testing"))}
listed = {one.find("BuildableReference").get("BlueprintName")
          for one in xml.parse(scheme).iter("TestableReference") if one.get("skipped") == "NO"}
def named(run, option):
    return {word.split(":", 1)[1] for word in open(run).read().split() if word.startswith(option)}
wrong = []
for target in sorted(targets):
    count = sum(target in listed and target not in named(run, "-skip-testing:")
                and target in (named(run, "-only-testing:") or listed) for run in runs)
    if count != 1: wrong.append("%s runs in %d of the two" % (target, count))
print("\n".join(wrong))
sys.exit(bool(wrong) or not targets)' "$scratch/project.json" "$1/xcshareddata/xcschemes/Operand.xcscheme" \
		"$scratch/first.asked" "$scratch/second.asked" > "$scratch/once.out" 2>&1
}
status=0
once "$root/App/Operand.xcodeproj" || status=1
verdict "$status" "each test target of the app runs in make test-engine or in make test-ui"
cp -R "$root/App/Operand.xcodeproj" "$scratch/planted.xcodeproj"
sed -i '' '/TestableReference/,/>/s/skipped = "NO"/skipped = "YES"/' "$scratch/planted.xcodeproj/xcshareddata/xcschemes/Operand.xcscheme"
status=1
once "$scratch/planted.xcodeproj" || status=0
grep -Fq 'SymPyEngineTests runs in 0 of the two' "$scratch/once.out" || status=1
verdict "$status" "a test target the scheme skips is refused"

for signal in TERM KILL; do
	rm -f "$scratch/go"
	: > "$log"
	start first "$touch"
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
	start second "$engine"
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
start first "$touch"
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
