#!/bin/sh
# For a scripts/test_engine.sh that lets two runs into one simulator at once,
# keeps a run waiting for one that is gone, passes a run whose tests failed,
# does not say which, or the steps it took, or what the app had on screen, or
# what the simulator logged of a drag, does not say how long a test of touch
# took, does not open the app before the first test of touch, tests an app it
# could not install, does not go on with the tests of touch when the app was
# not started, or not ended, or when they stall, runs one again that passed,
# goes on after any other failure or too often, or does not say on the page of
# the run which test was cut short and how the last run failed, does not show
# what there is to see of an app that was not ended, does not say when each
# test of touch begins and ends, which touch one waited for or where they
# stalled, stops one that is slow and still takes steps, or builds in the
# folder that `make build-app` builds in; and for a test of touch that opens the test runner in place of the app,
# and one of the app that none of `make test-engine`, `make test-ui` and `make
# test-ui-graph` runs, or more than one, or that none of the legs of `make ci`
# does, or more than one, or a leg that names a class of tests that is not
# there; and for one that runs in another simulator than the one it is told,
# or in one that is not installed, and for a `make ci` without its one leg in
# an iPhone that does not fold, or whose leg there names a test that is not
# there, or none. The script runs as it is, in folders
# that stand for checkouts, with an xcodebuild and a list of simulators that
# are made up, so nothing is built and no simulator is started. The made-up
# xcodebuild notes when it starts and ends, and stays until it is let go.
set -eu

selftest=test_engine_selftest
root=$(cd "$(dirname "$0")/.." && pwd)
scratch=$(mktemp -d)
# No simulator has this name, so the lock is this self-test's own. `ordinary`
# and `older` are the two made-up simulators named iPhone 17.
device="selftest-$$"
ordinary="$device-17"
older="$device-17-older"
lock="$(getconf DARWIN_USER_TEMP_DIR)operand-test-engine-$device.lock"
trap 'touch "$scratch/go"; rm -rf "$scratch" "$lock" "${lock%.lock}-17.lock" "${lock%.lock}-17-older.lock"' EXIT
# A simulator named where this is run is not the self-test's.
unset OPERAND_SIMULATOR
mkdir -p "$scratch/bin" "$scratch/first/.build" "$scratch/second/.build" "$scratch/third/.build" "$scratch/legs"
log="$scratch/log"
: > "$log"
failed=0

cat > "$scratch/bin/xcrun" <<STUB
#!/bin/sh
case "\$1" in
simctl)
	[ "\$2" != spawn ] || { echo "0000-00-00 11:05:49.000 planted drag \$3"; exit; }
	[ "\$2" = list ] || { echo "\$2" >> "$scratch/simctl"; [ "\$2" != install ] || [ ! -e "$scratch/no-room" ]; exit; }
	# As ADR 0007 read on GitHub's machine, the newest runtime has an iPhone
	# Duo alone and the one before it an iPhone 17. Here an iPad is listed
	# before that one, and an older runtime has an iPhone 17 too.
	echo '{"devices": {"com.apple.CoreSimulator.SimRuntime.iOS-27-0": [{"udid": "$older", "name": "iPhone 17"}],
		"com.apple.CoreSimulator.SimRuntime.iOS-27-2": [{"udid": "$device-pad", "name": "iPad (A16)"}, {"udid": "$ordinary", "name": "iPhone 17"}],
		"com.apple.CoreSimulator.SimRuntime.iOS-27-2-iPhone19-4": [{"udid": "$device", "name": "iPhone Duo"}]}}' ;;
xcresulttool)
	case "\$2 \$4" in
	"get summary") [ ! -e "$scratch/failures" ] || { cat "$scratch/failures"; exit; } ;;
	"get activities") [ ! -e "$scratch/steps" ] || { cat "$scratch/steps"; exit; } ;;
	esac
	case "\$2 \$4" in
	"export "*)
		# As the real one does, it gives no second result into a folder.
		[ ! -e "\$7/manifest.json" ] || { echo "Error: Failed to generate manifest.json: file already exists." >&2; exit 1; }
		echo '[]' > "\$7/manifest.json"
		[ "\$9" != 'App UI hierarchy*' ] || printf '%s\n' "  Other, 0x1a2, {{0.0, 0.0}, {9.0, 9.0}} <AX element pid: 1>" \
			"    Button, 0x1a3, {{1.0, 2.0}, {3.0, 4.0}}, label: 'Planted' <AX element pid: 1>" > "\$7/planted.txt" ;;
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
results="\$PWD/\$(echo "\$*" | sed 's/.*-resultBundlePath \([^ ]*\).*/\1/')"
mkdir -p "\$results"
echo "\$name starts" >> "$log"
# What one run of several says and how it ends, where the test gives it.
run="$scratch/run-\$(grep -c "\$name starts" "$log")"
if [ -e "\$run" ]; then
	grep -v '^ends ' "\$run"
	if grep -Fqx 'ends stalled' "\$run"; then touch "$scratch/stall"; fi
	if grep -Fqx 'ends failed' "\$run"; then touch "\$results/Info.plist"; exit 1; fi
fi
[ ! -e "$scratch/says" ] || cat "$scratch/says"
if [ -e "$scratch/slow" ]; then
	for at in 0 1 2 3 4 5 6 7 8 9; do sleep 0.4; echo "    t =     \$at.00s     Wait for the app to idle"; done
fi
if [ -e "$scratch/stall" ]; then
	[ ! -e "$scratch/stall-once" ] || rm "$scratch/stall"
	# A run that hangs may not end when it is told to.
	[ ! -e "$scratch/deaf" ] || trap '' TERM
	echo "\$\$" > "$scratch/stalled"
	while :; do sleep 0.2; done
fi
tries=0
while [ ! -e "$scratch/go" ] && [ "\$tries" -lt 600 ]; do sleep 0.1; tries=\$((tries + 1)); done
echo "\$name ends" >> "$log"
# A run that was not stopped leaves results that can be read.
touch "\$results/Info.plist"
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
grep -Eq "id=$device -quiet\$" "$scratch/first.asked" && grep -Eq "id=$device\$" "$scratch/second.asked" &&
	grep -Fqx "test_engine: the simulator is iPhone Duo of iOS-27-2-iPhone19-4, $device" "$scratch/second.out" || status=1
verdict "$status" "with no simulator named, a run is in the first iPhone of the newest runtime, and says so"

status=0
[ "$(tr '\n' ' ' < "$scratch/simctl")" = 'build-for-testing boot bootstatus install launch terminate test-without-building shutdown ' ] || status=1
! grep -Fq Operand.app "$scratch/second/.build/xcode-test/Build/Products/touch.xctestrun" || status=1
verdict "$status" "after the build a simulator starts, and the app is installed and opened before the first test of touch, and not in it"

status=0
grep -Fqx '    9.5 s planted()' "$scratch/second.out" && grep -Fqx '        2.5 s Set Up' "$scratch/second.out" &&
	grep -Fqx '        0.2 s Tap' "$scratch/second.out" || status=1
verdict "$status" "it gives how long each test of touch took, and its longest steps"

# once <project> <folder> [<run>...]: passes when each test target of the Xcode
# project runs in one of the runs and in no other, by what each asked of
# xcodebuild and whether the scheme runs the target at all. The runs are the
# three above where none is given. The tests of touch
# are taken class by class, from the Swift of the folder. ReadmePictureTests is to
# run in none of them, and in scripts/readme_pictures.sh. One in a class
# that others are made from is refused, as each of those would run it. So is a
# class that a run names and the folder has no test in, as the run would pass
# with none of its tests. So is
# `XCUIApplication()`, which opens the test runner and not the app
# (`Screen.operand`). And so is a tear-down that a failure stops, after which
# XCTest does not go on.
once() {
	project=$1
	folder=$2
	shift 2
	[ $# != 0 ] || set -- "$scratch/first.asked" "$scratch/second.asked" "$scratch/third.asked"
	plutil -convert json -o "$scratch/project.json" "$project/project.pbxproj"
	xcrun python3 -I -c '
import glob, json, re, sys, xml.etree.ElementTree as xml
project, scheme, folder, script, *runs = sys.argv[1:]
pictures = {"TouchTests/ReadmePictureTests"}
targets = {one["name"] for one in json.load(open(project))["objects"].values()
           if one.get("productType", "").endswith((".unit-test", ".ui-testing"))}
listed = {one.find("BuildableReference").get("BlueprintName")
          for one in xml.parse(scheme).iter("TestableReference") if one.get("skipped") == "NO"}
final, tested, wrong = set(), set(), []
for path in glob.glob(folder + "/*.swift"):
    owner, before = None, False
    for number, line in enumerate(open(path), 1):
        if re.search(r"XCUIApplication\s*(\.init\s*)?\(\s*\)", line.split("//")[0]):
            wrong.append("%s:%d opens the test runner, and Screen.operand the app" % (path.split("/")[-1], number))
        if before and "continueAfterFailure = true" not in line:
            wrong.append("%s:%d stops at a failure in a tear-down, and XCTest with it" % (path.split("/")[-1], number))
        before = bool(re.search(r"\bfunc tearDown\w*\(.*\{\s*$", line))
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
taken = named(script, "-only-testing:")
for target, name in sorted(units):
    count = sum(runs_in(run, target, name) for run in runs)
    if name in pictures:
        if count or name not in taken: wrong.append("%s is to run in readme_pictures.sh alone" % name)
    elif count != 1: wrong.append("%s runs in %d of the %d" % (name, count, len(runs)))
known = targets | {name for _, name in units}
for run in runs:
    for name in sorted((named(run, "-only-testing:") | named(run, "-skip-testing:")) - known):
        if name.count("/") < 2: wrong.append("%s is named in a run, and no test is in it" % name)
print("\n".join(dict.fromkeys(wrong)))
sys.exit(bool(wrong) or not targets or not tested)' "$scratch/project.json" "$project/xcshareddata/xcschemes/Operand.xcscheme" \
		"$folder" "$root/scripts/readme_pictures.sh" "$@" > "$scratch/once.out" 2>&1
}
start third "$graph"
status=0
wait "$started" || status=1
once "$root/App/Operand.xcodeproj" "$root/Tests/TouchTests" || status=1
verdict "$status" "each test of the app runs in one of make test-engine, make test-ui and make test-ui-graph, and the pictures' in none"
cp -R "$root/App/Operand.xcodeproj" "$scratch/planted.xcodeproj"
sed -i '' '/TestableReference/,/>/s/skipped = "NO"/skipped = "YES"/' "$scratch/planted.xcodeproj/xcshareddata/xcschemes/Operand.xcscheme"
status=1
once "$scratch/planted.xcodeproj" "$root/Tests/TouchTests" || status=0
grep -Fq 'SymPyEngineTests runs in 0 of the 3' "$scratch/once.out" || status=1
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
printf 'extension Planted {\n    override func tearDown() async throws {\n        app.terminate()\n    }\n}\n' > "$scratch/touch/Planted.swift"
status=1
once "$root/App/Operand.xcodeproj" "$scratch/touch" || status=0
grep -Fqx 'Planted.swift:3 stops at a failure in a tear-down, and XCTest with it' "$scratch/once.out" || status=1
[ "$(grep -c . "$scratch/once.out")" = 1 ] || status=1
verdict "$status" "a tear-down that a failure stops is refused"
# The legs of `make ci` that run the script, read from its line, each as make
# gives it: the tests of `make test-ui` are three of them, in parts. A run for
# each says what it asks of xcodebuild. Only a leg whose name begins with
# `test` is asked after, as make runs some of the recipe of `lint` to say it.
# A leg that runs in another simulator than the first iPhone of the newest
# runtime is `beside` the others: it takes no test from them, so each test is
# still to run in one of them.
set --
beside=
status=0
for target in $(sed -n 's/^ci: //p' "$root/Makefile" | tr ' ' '\n' | grep '^test'); do
	words=$(leg "$target")
	[ -n "$words" ] || continue
	mkdir -p "$scratch/legs/$target/.build"
	start "legs/$target" "$words"
	wait "$started" || status=1
	if grep -Eq "id=$device( -quiet)?\$" "$scratch/$target.asked"; then
		set -- "$@" "$scratch/$target.asked"
	else
		beside="$beside $scratch/$target.asked"
	fi
done
[ $# != 0 ] && once "$root/App/Operand.xcodeproj" "$root/Tests/TouchTests" "$@" || status=1
verdict "$status" "each test of the app runs in one of the $# legs of make ci that run them in the first iPhone of the newest runtime, and the pictures' in none"
status=0
for left in "$@"; do
	# The runs are words, split here.
	# shellcheck disable=SC2046
	! once "$root/App/Operand.xcodeproj" "$root/Tests/TouchTests" $(printf '%s\n' "$@" | grep -Fvx "$left") || status=1
	grep -q " runs in 0 of the $(($# - 1))\$" "$scratch/once.out" || status=1
done
verdict "$status" "a leg left off make ci is refused, whichever it is"
status=1
# With no leg there, which is refused above, there is none to run twice.
once "$root/App/Operand.xcodeproj" "$root/Tests/TouchTests" "$@" "${1:-}" || status=0
grep -q " runs in 2 of the $(($# + 1))\$" "$scratch/once.out" || status=1
verdict "$status" "a test that two legs run is refused"
printf '@MainActor final class PlantedTouchTests: TouchTestCase {\n    func testPlanted() {}\n}\n' > "$scratch/touch/Planted.swift"
status=0
once "$root/App/Operand.xcodeproj" "$scratch/touch" "$@" && once "$root/App/Operand.xcodeproj" "$scratch/touch" || status=1
verdict "$status" "a class of tests that is added runs in one leg, and in make test-ui, with nothing to list"
echo '-only-testing:TouchTests/PlantedTouchTests' > "$scratch/planted.asked"
status=1
once "$root/App/Operand.xcodeproj" "$root/Tests/TouchTests" "$@" "$scratch/planted.asked" || status=0
grep -Fqx 'TouchTests/PlantedTouchTests is named in a run, and no test is in it' "$scratch/once.out" || status=1
[ "$(grep -c . "$scratch/once.out")" = 1 ] || status=1
verdict "$status" "a leg that names a class no test is in is refused"
sed 's/ -skip-testing:[^ ]*//g' "$scratch/second.asked" > "$scratch/both.asked"
mv "$scratch/both.asked" "$scratch/second.asked"
status=1
once "$root/App/Operand.xcodeproj" "$root/Tests/TouchTests" || status=0
grep -Fqx 'TouchTests/GraphTouchTests runs in 2 of the 3' "$scratch/once.out" || status=1
verdict "$status" "a class of tests that runs in two legs is refused"
status=1
grep -Fqx 'TouchTests/ReadmePictureTests is to run in readme_pictures.sh alone' "$scratch/once.out" && status=0
verdict "$status" "the tests that take the pictures are refused in make test-ui"

# some <folder> <run>...: passes when there is one run, in the simulator
# `ordinary`, and it names tests of touch one by one, each a test the folder
# has. A run that names none would run every test, and for a name that no test
# has xcodebuild runs nothing and says nothing of it.
some() {
	folder=$1
	shift
	xcrun python3 -I -c '
import glob, re, sys
folder, ordinary, *runs = sys.argv[1:]
have, wrong = set(), []
for path in glob.glob(folder + "/*.swift"):
    owner = None
    for line in open(path):
        if found := re.search(r"^[^/]*?\b(?:class|extension) (\w+)", line): owner = found[1]
        if found := re.search(r"^\s*(?:@\w+ )*func (test\w+)\(", line): have.add("TouchTests/%s/%s" % (owner, found[1]))
if len(runs) != 1: wrong.append("%d legs of make ci run beside the others, and not one" % len(runs))
for run in runs:
    words = open(run).read().split()
    only = [word.split(":", 1)[1] for word in words if word.startswith("-only-testing:")]
    if "Simulator,id=" + ordinary not in words: wrong.append("a run beside the others is not in the iPhone 17 of the newest runtime that has one")
    if not only: wrong.append("a run beside the others names no test, and would run every one")
    wrong += ["%s is named in a run, and no test has that name" % name for name in only if name not in have]
print("\n".join(dict.fromkeys(wrong)))
sys.exit(bool(wrong))' "$folder" "$ordinary" "$@" > "$scratch/once.out" 2>&1
}
# The runs beside the others are words, split here and below. Where there is
# none, sed is given nothing to read, as it would wait for some.
status=0
# shellcheck disable=SC2086
some "$root/Tests/TouchTests" $beside || status=1
verdict "$status" "one more leg of make ci runs tests of touch in the iPhone 17 of the newest runtime that has one, and each test it names is there"
status=1
some "$root/Tests/TouchTests" || status=0
grep -Fqx '0 legs of make ci run beside the others, and not one' "$scratch/once.out" || status=1
verdict "$status" "a make ci without that leg is refused"
# shellcheck disable=SC2086
sed 's|^|-only-testing:TouchTests/GraphTouchTests/testPlanted |' $beside < /dev/null > "$scratch/planted.asked"
status=1
some "$root/Tests/TouchTests" "$scratch/planted.asked" || status=0
grep -Fqx 'TouchTests/GraphTouchTests/testPlanted is named in a run, and no test has that name' "$scratch/once.out" || status=1
[ "$(grep -c . "$scratch/once.out")" = 1 ] || status=1
verdict "$status" "a test that leg names and no class has is refused"
# shellcheck disable=SC2086
sed 's|-only-testing:[^ ]* ||g' $beside < /dev/null > "$scratch/planted.asked"
status=1
some "$root/Tests/TouchTests" "$scratch/planted.asked" || status=0
grep -Fqx 'a run beside the others names no test, and would run every one' "$scratch/once.out" || status=1
[ "$(grep -c . "$scratch/once.out")" = 1 ] || status=1
verdict "$status" "so is that leg with no test named"
# shellcheck disable=SC2086
sed "s|id=$ordinary|id=$older|" $beside < /dev/null > "$scratch/planted.asked"
status=1
some "$root/Tests/TouchTests" "$scratch/planted.asked" || status=0
grep -Fqx 'a run beside the others is not in the iPhone 17 of the newest runtime that has one' "$scratch/once.out" || status=1
[ "$(grep -c . "$scratch/once.out")" = 1 ] || status=1
verdict "$status" "and so is that leg in an iPhone 17 of an older runtime"

# in_simulator <named> <leg> <passes or fails>: runs the leg with that
# simulator named, and leaves in `status` whether it ended so.
in_simulator() {
	: > "$log"
	export OPERAND_SIMULATOR="$1"
	start first "$2"
	unset OPERAND_SIMULATOR
	ended=passes
	wait "$started" || ended=fails
	status=0
	[ "$ended" = "$3" ] || status=1
}
in_simulator "iPhone 17" "$touch" passes
grep -Eq "id=$ordinary\$" "$scratch/first.asked" &&
	grep -Fqx "test_engine: the simulator is iPhone 17 of iOS-27-2, $ordinary" "$scratch/first.out" || status=1
verdict "$status" "a run is in the simulator OPERAND_SIMULATOR names, of the newest runtime that has one of that name, and says so"
in_simulator "$older" "$engine" passes
grep -Eq "id=$older -quiet\$" "$scratch/first.asked" || status=1
verdict "$status" "and in the one it gives the identifier of, whichever its runtime"
in_simulator "iPhone 0" "$touch" fails
grep -Fqx 'test_engine: no simulator that is installed has the name or the identifier iPhone 0' "$scratch/first.out" || status=1
! grep -Fq 'first starts' "$log" || status=1
verdict "$status" "a simulator that is not installed fails the run, which names it and tests nothing"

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
	status=0
	tries=0
	while pgrep -f "touch_watch.py .* $first\$" > /dev/null; do
		tries=$((tries + 1))
		[ "$tries" -lt 100 ] || { status=1; break; }
		sleep 0.1
	done
	verdict "$status" "and what followed the first is gone"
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
grep -Fqx "    Button, {{1.0, 2.0}, {3.0, 4.0}}, label: 'Planted'" "$scratch/first.out" || status=1
! grep -Fq 'Other, ' "$scratch/first.out" || status=1
verdict "$status" "it gives what the app had on screen that has a name"
status=0
grep -Fqx "11:05:49.000 planted drag $device" "$scratch/first.out" || status=1
verdict "$status" "it gives what the simulator logged of the drags"

# told <times> <passes or fails>: whether the page of the run has a warning for
# each time the tests went on, and an error of its own just when they did and
# the last run failed.
told() {
	errors=0
	[ "$1" = 1 ] || [ "$2" = passes ] || errors=1
	[ "$(grep -c "^::error::test_engine: run $1 of the tests of touch failed too, " "$scratch/first.out")" = "$errors" ] &&
		[ "$(grep -c '^::warning::' "$scratch/first.out")" = $(($1 - 1)) ]
}
# says_how <run> <how> <what>: holds that the error says so.
says_how() {
	status=0
	grep -Fqx "::error::test_engine: run $1 of the tests of touch failed too, $2" "$scratch/first.out" || status=1
	verdict "$status" "$3"
}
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
	told "$2" "$3" || status=1
	verdict "$status" "$6"
}
timeout='Failed to launch <XCUIApplicationImpl: 0x1 app at /Operand.app> via Xcode: Timed out while launching application via Xcode.'
exited="The test runner exited with code 75 before finishing running tests. This may be due to your code calling 'exit'."
unborn="Application 'com.mattogrady.operand' does not have a process ID"
runner='The test runner failed to initialize for UI testing. (Underlying Error: Timed out waiting for AX loaded notification)'
crash='Early unexpected exit, operation never finished bootstrapping - no restart will be attempted. (Underlying Error: The test runner crashed while preparing to run tests: TouchTests-Runner at '
stall="$crash-[XCTWaiter(StallHandling) handleStalledWait:])"
launch='{"title": "Start Test at 1", "startTime": 1, "childActivities": [{"title": "kXCTAttachmentScreenRecording"}]}, {"title": "Set Up"},
	{"title": "Open app", "childActivities": [{"title": "Launch app", "childActivities": [{"title": "Setting up automation session"}]}]}'
touch "$scratch/fail-once"
again "$touch" 2 passes "$timeout" "$launch" "tests of touch whose app was not started in time go on in another run, and it says so"
again "$touch" 2 passes "Failed to launch com.mattogrady.operand: Timed out attempting to launch app." "$launch" \
	"so do those XCTest says it of in other words"
again "$graph" 2 passes "$exited" "$launch" "so do those whose runner ended at the launch"
again "$touch" 2 passes "$unborn" "$launch" "so do those whose app had no process at the launch"
again "$touch" 2 passes "$runner" "{\"title\": \"$runner\"}" "so do those whose runner did not start"
again "$touch" 2 passes "$stall" "{\"title\": \"$stall\", \"childActivities\": [{\"title\": \"kXCTAttachmentLegacyDiagnosticReportData\"}]}" \
	"so do those whose runner XCTest ended before any test"
again "$touch" 1 fails "${crash}Screen.init())" "{\"title\": \"${crash}Screen.init())\"}" "a runner that crashes in another place is not run again"
again "$touch" 1 fails "$stall" "$launch" "nor is one that XCTest ended in a test"
again "$touch" 1 fails "app crashed" "$launch" "an app that crashes as it starts is not run again"
again "$touch" 1 fails "$timeout" "$launch, {\"title\": \"Tap\"}" "nor is a test that had taken a step"
again "$touch" 1 fails "Failed to launch com.mattogrady.operand: The app crashed." "$launch" "nor is an app that did not open for another reason"
again "$touch" 1 fails "$unborn" "$launch, {\"title\": \"Tap\"}" "and nor is one whose app had none after a step"
again "$touch" 1 fails "$timeout
It did not happen" "$launch" "nor is a run in which another test failed"
again "$engine" 1 fails "$timeout" "$launch" "nor are the engine's tests"
# A failure as xcresulttool gives it, in the step it is part of.
unended='Failed to terminate com.mattogrady.operand:7: Failed to terminate com.mattogrady.operand:0'
held="\"childActivities\": [{\"title\": \"Terminate com.mattogrady.operand:7\", \"childActivities\": [{\"title\": \"$unended\", \"isAssociatedWithFailure\": true}]}]"
echo "/Planted.swift:7: error: -[TouchTests.Planted testOne] : $unended" > "$scratch/says"
again "$touch" 2 passes "$unended" "$launch, {\"title\": \"Tap\"}, {\"title\": \"Tear Down\", $held}" \
	"tests of touch go on when an app could not be ended in a tear-down"
status=0
grep -Fqx '::warning::test_engine: run 1 of the tests of touch was cut short: the simulator could not end the app of testOne, and no check of a test had failed. Run 2 goes on from there' \
	"$scratch/first.out" || status=1
verdict "$status" "it warns on the page of the run, and names the test"
again "$touch" 2 passes "$unended" "{\"title\": \"Start Test at 1\"}, {\"title\": \"Set Up\"}, {\"title\": \"Open app\", $held}, {\"title\": \"Tear Down\"}" \
	"so they do when it could not be before a test's first step"
again "$touch" 1 fails "$unended" "$launch, {\"title\": \"Tap\", $held}, {\"title\": \"Tear Down\"}" "an app that could not be ended in a step of a test is not run again"
again "$touch" 1 fails "$unended" "$launch, {\"title\": \"Open app\"}, {\"title\": \"Tap\"}, {\"title\": \"Open app\", $held}, {\"title\": \"Tear Down\"}" \
	"nor is one a test opens again after a step"
again "$touch" 1 fails "$unended
It did not happen" "$launch, {\"title\": \"Tear Down\", $held}" "nor is one in a run in which a check failed"
rm "$scratch/fail-once"
again "$touch" 4 fails "$unended" "$launch, {\"title\": \"Tear Down\", $held}" "tests that went on three times fail the leg at the next such failure"
says_how 4 "as the simulator could not end the app of testOne" "and the page of the run says so of the last run"
rm "$scratch/says"
again "$touch" 2 fails "$timeout" "$launch" "an app that is not started twice fails, and is not run a third time"
says_how 2 "and the log says how" "and the page says where to look"
rm "$scratch/failures" "$scratch/steps" "$scratch/fail"

# stalls <times> <passes or fails> <place> <what>: runs the tests of touch
# with an xcodebuild that says what `says` holds and then nothing more, and holds
# that they run that many times, how the leg then ends, that the place is
# named, and that no xcodebuild is left.
stalls() {
	touch "$scratch/stall"
	: > "$log"
	: > "$scratch/simctl"
	export OPERAND_STALL_SECONDS=2
	start first "$touch"
	unset OPERAND_STALL_SECONDS
	ended=passes
	wait "$started" || ended=fails
	status=0
	[ "$ended" = "$2" ] && [ "$(grep -c 'first starts' "$log")" = "$1" ] || status=1
	grep -Fq "test_engine: the tests stalled: no test has begun, taken a step or ended for 2 s, and $3." "$scratch/first.out" || status=1
	! kill -0 "$(cat "$scratch/stalled")" 2> /dev/null || status=1
	told "$1" "$2" || status=1
	verdict "$status" "$4"
	rm -f "$scratch/stall"
}
began="Test Case '-[TouchTests.Planted testOne]' started."
steps='    t =     0.02s Set Up
    t =     1.50s Tap the planted key'
touch "$scratch/stall-once"
printf '%s\n' "$began" "$steps" > "$scratch/says"
stalls 2 passes 'testOne had begun and not ended' "tests of touch that stall are stopped and go on, and it says where they stalled"
status=0
grep -Fqx '    t =     1.50s Tap the planted key' "$scratch/first.out" || status=1
grep -Fqx '::warning::test_engine: run 1 of the tests of touch was cut short: it stalled, and no test had failed. Run 2 goes on from there' "$scratch/first.out" || status=1
[ -s "$scratch/first/.build/test-ui-run-1.log" ] || status=1
verdict "$status" "it gives the last steps of a run that stalled, says on the page that they went on, and keeps what the first left"
status=0
[ "$(tr '\n' ' ' < "$scratch/simctl")" = 'build-for-testing boot bootstatus install launch terminate test-without-building shutdown boot bootstatus launch terminate test-without-building shutdown ' ] || status=1
verdict "$status" "the simulator is shut down and started afresh before the second run"
: > "$scratch/says"
stalls 2 passes 'no test had begun' "so do those that stall before the first test"
printf '%s\n' "$began" "Test Case '-[TouchTests.Planted testOne]' failed (3.250 seconds)." \
	"Test Case '-[TouchTests.Planted testTwo]' started." > "$scratch/says"
stalls 1 fails 'testTwo had begun and not ended' "a run that stalls after a test failed is not run again"
printf '%s\n' "$began" "/Planted.swift:7: error: -[TouchTests.Planted testOne] : It did not happen" > "$scratch/says"
stalls 1 fails 'testOne had begun and not ended' "nor is one that stalls in a test that had failed"
status=0
grep -Fqx 'test_engine: /Planted.swift:7: error: -[TouchTests.Planted testOne] : It did not happen' "$scratch/first.out" || status=1
verdict "$status" "it says what had failed when the run stalled"
unended="/Planted.swift:7: error: -[TouchTests.Planted testOne] : $unended"
printf '%s\n' "$began" "$steps" '    t =     9.00s Tear Down' '    t =     9.01s     Terminate com.mattogrady.operand:7' \
	"$unended" "Test Case '-[TouchTests.Planted testOne]' failed (9.250 seconds)." > "$scratch/says"
stalls 2 passes 'testOne had ended and no other had begun' "tests that stall go on when all that failed is that an app could not be ended in a tear-down"
status=0
grep -Fqx '::warning::test_engine: run 1 of the tests of touch was cut short: it stalled, and no test had failed, but the simulator could not end the app of testOne. Run 2 goes on from there' \
	"$scratch/first.out" || status=1
verdict "$status" "and it warns of that too"
printf '%s\n' "$began" '    t =     0.00s Start Test at 1' '    t =     0.02s Set Up' '    t =     0.03s Open com.mattogrady.operand' "$unended" > "$scratch/says"
stalls 2 passes 'testOne had begun and not ended' "so are those in which it could not be before a test's first step"
printf '%s\n' "$began" "$steps" "$unended" '    t =     9.00s Tear Down' > "$scratch/says"
stalls 1 fails 'testOne had begun and not ended' "but not those in which it could not be in a step of a test"
touch "$scratch/slow"
printf '%s\n' "$began" > "$scratch/says"
stalls 2 passes 'testOne had begun and not ended' "a slow test that stops taking steps has stalled"
rm "$scratch/stall-once"
: > "$log"
status=0
export OPERAND_STALL_SECONDS=2
start first "$touch"
unset OPERAND_STALL_SECONDS
wait "$started" || status=1
[ "$(grep -c 'first starts' "$log")" = 1 ] && ! grep -Fq 'the tests stalled' "$scratch/first.out" || status=1
verdict "$status" "a test that takes twice as long and still takes steps has not"
rm "$scratch/slow"
touch "$scratch/deaf"
printf '%s\n' "$began" 'A touch was waited for: planted' "Test Case '-[TouchTests.Planted testOne]' passed (3.250 seconds)." > "$scratch/says"
stalls 2 fails 'testOne had ended and no other had begun' "tests that stall twice fail, though xcodebuild does not end when told to, and are not run a third time"
says_how 2 "as it stalled" "and the page says that the second run stalled"
status=0
[ "$(grep -Fxc 'test_engine: testOne began' "$scratch/first.out")" = 2 ] &&
	[ "$(grep -Fxc 'test_engine: testOne passed after 3.2 s' "$scratch/first.out")" = 2 ] || status=1
verdict "$status" "it says when each test of touch begins and ends"
status=0
[ "$(grep -Fxc 'test_engine: A touch was waited for: planted' "$scratch/first.out")" = 2 ] || status=1
verdict "$status" "it says which touch a test waited for"
rm "$scratch/says" "$scratch/deaf"

# ran <test>, ended <test>, broke <test>: what a test says that passed, one
# whose app could not be ended in its tear-down, and one that failed a check.
ran() { printf '%s\n' "Test Case '-[TouchTests.Planted $1]' started." "$steps" "Test Case '-[TouchTests.Planted $1]' passed (3.250 seconds)."; }
unended() {
	printf '%s\n' "Test Case '-[TouchTests.Planted $1]' started." "$steps" '    t =     9.00s Tear Down' \
		"/Planted.swift:7: error: -[TouchTests.Planted $1] : Failed to terminate com.mattogrady.operand:7: Failed to terminate com.mattogrady.operand:0" \
		'    t =    70.00s     Tear Down' 'ends stalled'
}
broke() {
	printf '%s\n' "Test Case '-[TouchTests.Planted $1]' started." "$steps" "/Planted.swift:7: error: -[TouchTests.Planted $1] : It did not happen" \
		"Test Case '-[TouchTests.Planted $1]' failed (3.250 seconds)." 'ends failed'
}
# goes_on <times> <passes or fails> <what>: runs the tests of touch with an
# xcodebuild that says in each run what `run-1` and on hold, and holds that it
# runs so many times and how the leg ends.
goes_on() {
	: > "$log"
	: > "$scratch/builds"
	export OPERAND_HUNG_SECONDS=1
	start first "$touch"
	unset OPERAND_HUNG_SECONDS
	ended=passes
	wait "$started" || ended=fails
	status=0
	[ "$ended" = "$2" ] && [ "$(grep -c 'first starts' "$log")" = "$1" ] && told "$1" "$2" || status=1
	verdict "$status" "$3"
}
# skipped <run> <test>...: whether that run was told to skip just these.
skipped() {
	asked=$(grep -v '^build-for-testing' "$scratch/builds" | sed -n "$1p" | tr ' ' '\n' | sed -n 's|^-skip-testing:TouchTests/Planted/||p' | paste -sd ' ' -)
	shift
	[ "$asked" = "$*" ]
}
touch "$scratch/stall-once"
{ ran testOne; unended testTwo; } > "$scratch/run-1"
unended testTwo > "$scratch/run-2"
{ ran testTwo; unended testThree; } > "$scratch/run-3"
ran testThree > "$scratch/run-4"
goes_on 4 passes "tests whose app could not be ended go on three times, without the wait for a run that stalls elsewhere"
status=0
skipped 1 && skipped 2 testOne && skipped 3 testOne && skipped 4 testOne testTwo || status=1
verdict "$status" "a test that passed is not run again, and the one whose app was not ended is"
status=0
[ "$(sed -n 's/^::warning::.*the app of \([A-Za-z]*\)\. .*/\1/p' "$scratch/first.out" | paste -sd ' ' -)" = 'testTwo testTwo testThree' ] || status=1
verdict "$status" "the page of the run names the test each time"
status=0
grep -Fqx 'test_engine: the app that could not be ended is process 7. It is listed so, if it is there still:' "$scratch/first.out" &&
	grep -Fqx "  0000-00-00 11:05:49.000 planted drag $device" "$scratch/first.out" || status=1
verdict "$status" "it shows what there is to see of an app that was not ended"
{ ran testOne; broke testTwo; } > "$scratch/run-2"
goes_on 2 fails "a test that fails in a run that went on fails the leg, and is not run again"
{ ran testOne; broke testTwo; unended testThree; } > "$scratch/run-1"
goes_on 1 fails "a run in which a test failed does not go on when an app could not be ended after it"
rm "$scratch/stall-once" "$scratch"/run-*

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
