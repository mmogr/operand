#!/bin/sh
# For a scripts/test_engine.sh that lets two runs into one simulator at once,
# keeps a run waiting for one that is gone, passes a run whose tests failed,
# does not say which, or the steps it took, or what the simulator logged of a
# drag, does not say how long a test of touch took, does not open the app
# before the first test of touch, tests an app it could not install, does not
# run the tests of touch once more when the app was not started, or runs any
# other failure again, or builds in the folder that `make build-app` builds
# in; and for a test of touch that opens the test runner in place of the app,
# and one of the app that none of `make test-engine`, `make test-ui` and `make
# test-ui-graph` runs, or more than one. The script runs as it is, in folders
# that stand for checkouts, with an xcodebuild and a list of simulators that
# are made up, so nothing is built and no simulator is started. The made-up
# xcodebuild notes when it starts and ends, and stays until it is let go.
set -eu

selftest=test_engine_selftest
root=$(cd "$(dirname "$0")/.." && pwd)
scratch=$(mktemp -d)
# No simulator has this name, so the lock is this self-test's own.
device="selftest-$$"
lock="$(getconf DARWIN_USER_TEMP_DIR)operand-test-engine-$device.lock"
trap 'touch "$scratch/go"; rm -rf "$scratch" "$lock"' EXIT
mkdir -p "$scratch/bin" "$scratch/first/.build" "$scratch/second/.build" "$scratch/third/.build"
log="$scratch/log"
: > "$log"
failed=0

cat > "$scratch/bin/xcrun" <<STUB
#!/bin/sh
case "\$1" in
simctl)
	[ "\$2" != spawn ] || { echo "0000-00-00 11:05:49.000 planted drag \$3"; exit; }
	[ "\$2" = list ] || { echo "\$2" >> "$scratch/simctl"; [ "\$2" != install ] || [ ! -e "$scratch/no-room" ]; exit; }
	echo '{"devices": {"com.apple.CoreSimulator.SimRuntime.iOS-27-1": [{"udid": "$device", "name": "iPhone"}]}}' ;;
xcresulttool)
	case "\$2 \$4" in
	"get summary") [ ! -e "$scratch/failures" ] || { cat "$scratch/failures"; exit; } ;;
	"get activities") [ ! -e "$scratch/steps" ] || { cat "$scratch/steps"; exit; } ;;
	esac
	case "\$2 \$4" in
	"get summary") echo '{"testFailures": [{"testName": "planted()", "failureText": "It did not happen", "testIdentifierString": "Planted/planted()"}]}' ;;
	"get tests") echo '{"testNodes": [{"children": [{"nodeType": "Test Case", "name": "planted()", "nodeIdentifier": "Planted/planted()", "durationInSeconds": 9.5}]}]}' ;;
	"get activities") echo '{"testRuns": [{"activities": [{"title": "Set Up", "startTime": 5}, {"title": "Tap", "startTime": 7.5, "childActivities": [{"title": "Find", "startTime": 7.75}]}]}]}' ;;
	esac ;;
*) exec /usr/bin/xcrun "\$@" ;;
esac
STUB
cat > "$scratch/bin/xcodebuild" <<STUB
#!/bin/sh
name=\$(basename "\$PWD")
echo "\$*" >> "$scratch/builds"
[ "\$1" = test ] || echo "\$1" >> "$scratch/simctl"
if [ "\$1" = build-for-testing ]; then
	mkdir -p .build/xcode-test/Build/Products
	echo '{"TouchTests": {"UITargetAppPath": "Operand.app"}}' > .build/xcode-test/Build/Products/planted.xctestrun
	exit
fi
echo "\$*" > "$scratch/\$name.asked"
mkdir -p "\$PWD/\$(echo "\$*" | sed 's/.*-resultBundlePath \([^ ]*\).*/\1/')"
echo "\$name starts" >> "$log"
tries=0
while [ ! -e "$scratch/go" ] && [ "\$tries" -lt 600 ]; do sleep 0.1; tries=\$((tries + 1)); done
echo "\$name ends" >> "$log"
[ ! -e "$scratch/fail" ] || { [ -e "$scratch/fail-once" ] && rm "$scratch/fail"; exit 1; }
STUB
chmod +x "$scratch/bin/xcrun" "$scratch/bin/xcodebuild"

# leg <target>: what `make <target>` asks of the script.
leg() {
	make -n -C "$root" "$1" | sed -n 's|^scripts/test_engine.sh ||p'
}
engine=$(leg test-engine)
touch=$(leg test-ui)
graph=$(leg test-ui-graph)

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

status=0
[ "$(tr '\n' ' ' < "$scratch/simctl")" = 'build-for-testing boot bootstatus install launch terminate test-without-building shutdown ' ] || status=1
! grep -Fq Operand.app "$scratch/second/.build/xcode-test/Build/Products/touch.xctestrun" || status=1
verdict "$status" "after the build a simulator starts, and the app is installed and opened before the first test of touch, and not in it"

status=0
grep -Fqx '    9.5 s planted()' "$scratch/second.out" && grep -Fqx '        2.5 s Set Up' "$scratch/second.out" &&
	grep -Fqx '        0.2 s Tap' "$scratch/second.out" || status=1
verdict "$status" "it gives how long each test of touch took, and its longest steps"

# once <project> <folder>: passes when each test target of the Xcode project
# runs in one of the three runs above and in no other, by what each asked of
# xcodebuild and whether the scheme runs the target at all. The tests of touch
# are taken class by class, from the Swift of the folder, and one in a class
# that others are made from is refused, as each of those would run it. So is
# `XCUIApplication()`, which opens the test runner and not the app
# (`Screen.operand`).
once() {
	plutil -convert json -o "$scratch/project.json" "$1/project.pbxproj"
	xcrun python3 -I -c '
import glob, json, re, sys, xml.etree.ElementTree as xml
project, scheme, folder, *runs = sys.argv[1:]
targets = {one["name"] for one in json.load(open(project))["objects"].values()
           if one.get("productType", "").endswith((".unit-test", ".ui-testing"))}
listed = {one.find("BuildableReference").get("BlueprintName")
          for one in xml.parse(scheme).iter("TestableReference") if one.get("skipped") == "NO"}
final, tested, wrong = set(), set(), []
for path in glob.glob(folder + "/*.swift"):
    owner = None
    for number, line in enumerate(open(path), 1):
        if re.search(r"XCUIApplication\s*(\.init\s*)?\(\s*\)", line.split("//")[0]):
            wrong.append("%s:%d opens the test runner, and Screen.operand the app" % (path.split("/")[-1], number))
        if found := re.search(r"^[^/]*?(final )?\b(?:class|extension) (\w+)", line):
            owner = found[2]
            if found[1]: final.add(owner)
        if re.search(r"^\s*(?:@\w+ )*func test\w", line): tested.add(owner)
def named(run, option):
    return {word.split(":", 1)[1] for word in open(run).read().split() if word.startswith(option)}
def runs_in(run, target, name):
    only = named(run, "-only-testing:")
    return (target in listed and not {target, name} & named(run, "-skip-testing:")
            and (not only or bool({target, name} & only)))
wrong += ["%s holds a test and is not final" % one for one in sorted(tested - final)]
units = [(one, one) for one in targets - {"TouchTests"}] + [("TouchTests", "TouchTests/" + one) for one in tested]
for target, name in sorted(units):
    count = sum(runs_in(run, target, name) for run in runs)
    if count != 1: wrong.append("%s runs in %d of the three" % (name, count))
print("\n".join(wrong))
sys.exit(bool(wrong) or not targets or not tested)' "$scratch/project.json" "$1/xcshareddata/xcschemes/Operand.xcscheme" \
		"$2" "$scratch/first.asked" "$scratch/second.asked" "$scratch/third.asked" > "$scratch/once.out" 2>&1
}
start third "$graph"
status=0
wait "$started" || status=1
once "$root/App/Operand.xcodeproj" "$root/Tests/TouchTests" || status=1
verdict "$status" "each test of the app runs in one of make test-engine, make test-ui and make test-ui-graph"
cp -R "$root/App/Operand.xcodeproj" "$scratch/planted.xcodeproj"
sed -i '' '/TestableReference/,/>/s/skipped = "NO"/skipped = "YES"/' "$scratch/planted.xcodeproj/xcshareddata/xcschemes/Operand.xcscheme"
status=1
once "$scratch/planted.xcodeproj" "$root/Tests/TouchTests" || status=0
grep -Fq 'SymPyEngineTests runs in 0 of the three' "$scratch/once.out" || status=1
verdict "$status" "a test target the scheme skips is refused"
cp -R "$root/Tests/TouchTests" "$scratch/touch"
printf 'extension TouchTestCase {\n    func testPlanted() {}\n}\n' > "$scratch/touch/Planted.swift"
status=1
once "$root/App/Operand.xcodeproj" "$scratch/touch" || status=0
grep -Fqx 'TouchTestCase holds a test and is not final' "$scratch/once.out" || status=1
verdict "$status" "a test in a class that others are made from is refused"
printf 'let planted = XCUIApplication()\n' > "$scratch/touch/Planted.swift"
status=1
once "$root/App/Operand.xcodeproj" "$scratch/touch" || status=0
grep -Fqx 'Planted.swift:1 opens the test runner, and Screen.operand the app' "$scratch/once.out" || status=1
[ "$(grep -c . "$scratch/once.out")" = 1 ] || status=1
verdict "$status" "a test of touch that opens the test runner in place of the app is refused"
sed 's/ -skip-testing:[^ ]*//' "$scratch/second.asked" > "$scratch/both.asked"
mv "$scratch/both.asked" "$scratch/second.asked"
status=1
once "$root/App/Operand.xcodeproj" "$root/Tests/TouchTests" || status=0
grep -Fqx 'TouchTests/GraphTouchTests runs in 2 of the three' "$scratch/once.out" || status=1
verdict "$status" "a class of tests that runs in two legs is refused"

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

# again <leg> <times> <passes or fails> <failures> <steps> <what>: runs the leg
# with tests that fail so, and holds that they run that many times and how the leg
# then ends. `failures` is what each failed test said, one to a line, and
# `steps` its steps, as xcresulttool gives them.
again() {
	printf '%s\n' "$4" | xcrun python3 -I -c '
import json, sys
print(json.dumps({"testFailures": [{"testName": "planted()", "failureText": said, "testIdentifierString": "Planted/planted()"}
                                   for said in sys.stdin.read().splitlines()]}))' > "$scratch/failures"
	printf '{"testRuns": [{"activities": [%s]}]}\n' "$5" > "$scratch/steps"
	touch "$scratch/fail"
	: > "$log"
	start first "$1"
	ended=passes
	wait "$started" || ended=fails
	status=0
	[ "$ended" = "$3" ] && [ "$(grep -c 'first starts' "$log")" = "$2" ] || status=1
	said=1
	! grep -Fq 'the tests of touch ran twice' "$scratch/first.out" || said=2
	[ "$said" = "$2" ] || status=1
	verdict "$status" "$6"
}
timeout='Failed to launch <XCUIApplicationImpl: 0x1 app at /Operand.app> via Xcode: Timed out while launching application via Xcode.'
exited="The test runner exited with code 75 before finishing running tests. This may be due to your code calling 'exit'."
runner='The test runner failed to initialize for UI testing. (Underlying Error: Timed out waiting for AX loaded notification)'
crash='Early unexpected exit, operation never finished bootstrapping - no restart will be attempted. (Underlying Error: The test runner crashed while preparing to run tests: TouchTests-Runner at '
stall="$crash-[XCTWaiter(StallHandling) handleStalledWait:])"
launch='{"title": "Start Test at 1", "startTime": 1, "childActivities": [{"title": "kXCTAttachmentScreenRecording"}]}, {"title": "Set Up"},
	{"title": "Open app", "childActivities": [{"title": "Launch app", "childActivities": [{"title": "Setting up automation session"}]}]}'
touch "$scratch/fail-once"
again "$touch" 2 passes "$timeout" "$launch" "tests of touch whose app was not started in time run once more, and it says so"
again "$graph" 2 passes "$exited" "$launch" "so do those whose runner ended at the launch"
again "$touch" 2 passes "$runner" "{\"title\": \"$runner\"}" "so do those whose runner did not start"
again "$touch" 2 passes "$stall" "{\"title\": \"$stall\", \"childActivities\": [{\"title\": \"kXCTAttachmentLegacyDiagnosticReportData\"}]}" \
	"so do those whose runner XCTest ended before any test"
again "$touch" 1 fails "${crash}Screen.init())" "{\"title\": \"${crash}Screen.init())\"}" "a runner that crashes in another place is not run again"
again "$touch" 1 fails "$stall" "$launch" "nor is one that XCTest ended in a test"
again "$touch" 1 fails "app crashed" "$launch" "an app that crashes as it starts is not run again"
again "$touch" 1 fails "$timeout" "$launch, {\"title\": \"Tap\"}" "nor is a test that had taken a step"
again "$touch" 1 fails "$timeout
It did not happen" "$launch" "nor is a run in which another test failed"
again "$engine" 1 fails "$timeout" "$launch" "nor are the engine's tests"
rm "$scratch/fail-once"
again "$touch" 2 fails "$timeout" "$launch" "an app that is not started twice fails, and is not run a third time"
rm "$scratch/failures" "$scratch/steps"

touch "$scratch/no-room"
: > "$log"
start first "$touch"
status=1
wait "$started" || status=0
! grep -Fq 'first starts' "$log" || status=1
verdict "$status" "an app that cannot be installed fails the run, and no test opens the one there before"
rm "$scratch/no-room"

# folder: each DerivedData that xcodebuild lines name.
folder() {
	tr -s '[:space:]' '\n' | sed -n '/^-derivedDataPath$/{n;p;}' | sort -u
}
tests=$(folder < "$scratch/builds")
app=$(make -n -C "$root" build-app | folder)
status=0
[ -n "$tests" ] && [ -n "$app" ] && ! printf '%s\n' "$tests" | grep -Fqx -- "$app" || status=1
verdict "$status" "the tests and make build-app each build in a folder of their own"

exit "$failed"
