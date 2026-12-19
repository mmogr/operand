#!/bin/sh
# For a `make` check that passes the violation it exists to refuse: a flag
# dropped from a command, a folder dropped from a check's reach, a build
# setting that no longer makes a warning an error. `make ci` on a clean tree
# passes either way, so only a planted violation shows it.
#
# The checks run on a fixture: a copy of the working tree in which every Swift
# file under Sources and Tests is replaced by one file that declares a
# constant, and the app's one file by an app that shows an empty window. The
# configuration, the Makefile and the scripts are the tree's
# own, and what is wrong in the tree's Swift cannot reach a plant, so a
# violation fails its own check's job and not this one too. Each plant adds
# lines to the fixture, runs one `make` target through the Makefile, and
# expects it to fail with a line naming the plant and the finding the plant
# exists to raise. The fixture is then reset, and the next plant reuses its
# build.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
fixture="$scratch/fixture"
mkdir -p "$fixture"

# The tracked files and the untracked ones git does not ignore.
(cd "$root" && git ls-files -z --cached --others --exclude-standard | tar --null -T - -cf -) | tar -xf - -C "$fixture"

# One Swift file in each folder of Sources and Tests that held any.
find "$fixture/Sources" "$fixture/Tests" -name '*.swift' -exec dirname {} \; | sort -u > "$scratch/folders"
find "$fixture/Sources" "$fixture/Tests" -name '*.swift' -exec rm {} +
while read -r folder; do
	printf 'let fixture = 0\n' > "$folder/Fixture.swift"
done < "$scratch/folders"

# The project lists the app's file by name, so the app keeps its file name.
cat > "$fixture/App/Operand/OperandApp.swift" <<'APP'
import SwiftUI

@main
struct FixtureApp: App {
    var body: some Scene {
        WindowGroup {
            Color.clear
        }
    }
}
APP

# A copy of the installed tools, cloned where the file system allows, so
# nothing run in the fixture can change the tree's own.
if [ -d "$root/.build/tools" ]; then
	mkdir -p "$fixture/.build"
	cp -Rc "$root/.build/tools" "$fixture/.build/tools" 2> /dev/null || cp -R "$root/.build/tools" "$fixture/.build/tools"
fi

# A repository of its own, so each plant is undone by a reset.
git -C "$fixture" init -q
git -C "$fixture" add -A
git -C "$fixture" -c user.name=selftest -c user.email=selftest@invalid -c commit.gpgsign=false \
	-c core.hooksPath=/dev/null commit -q -m fixture

failed=0
stale=0
esc=$(printf '\033')

# judge <target> <expected> <what>: expects `make <target>` to fail on the
# fixture with a line matching the extended regular expression <expected>,
# then resets the fixture. bin/ in the fixture comes first on PATH, so a plant
# can stand in for a tool.
judge() {
	if [ "$stale" = 1 ]; then
		stale=0
		judge_stale "$@"
		return
	fi
	status=0
	PATH="$fixture/bin:$PATH" make -C "$fixture" -s "$1" > "$scratch/raw" 2>&1 || status=$?
	# The compiler colours its diagnostics even into a file; the colour
	# codes are taken out so a diagnostic matches as text.
	sed "s/$esc\[[0-9;]*m//g" "$scratch/raw" > "$scratch/log"
	if [ "$status" = 0 ]; then
		echo "gates_selftest: make $1 passed $3, which it exists to refuse" >&2
		failed=1
	elif ! grep -Eq -- "$2" "$scratch/log"; then
		echo "gates_selftest: make $1 failed on $3, but with no line matching $2:" >&2
		cat "$scratch/log" >&2
		failed=1
	else
		echo "make $1 refuses $3"
	fi
	git -C "$fixture" reset -q --hard
	git -C "$fixture" clean -fdq
}

# An edit that matched nothing finds the tree already changed where the plant
# would change it. If `make <target>` on the tree as it is fails with the
# expected line, the tree holds the violation, the check's own job fails on
# it, and this one does not fail as well; otherwise the plant is stale.
judge_stale() {
	if PATH="$fixture/bin:$PATH" make -C "$fixture" -s "$1" > "$scratch/raw" 2>&1; then status=0; else status=1; fi
	sed "s/$esc\[[0-9;]*m//g" "$scratch/raw" > "$scratch/log"
	if [ "$status" != 0 ] && grep -Eq -- "$2" "$scratch/log"; then
		echo "make $1 refuses $3, which the tree already holds"
	else
		echo "gates_selftest: the plant for $3 matches nothing in the tree, and make $1 does not refuse it" >&2
		failed=1
	fi
	git -C "$fixture" reset -q --hard
	git -C "$fixture" clean -fdq
}

# plant <target> <expected> <file> <lines>: appends <lines> to <file>, which
# is made executable if it is under bin/, and judges.
plant() {
	mkdir -p "$fixture/$(dirname "$3")"
	printf '%s\n' "$4" >> "$fixture/$3"
	case "$3" in bin/*) chmod +x "$fixture/$3" ;; esac
	judge "$1" "$2" "$3"
}

# edit <file> <pattern> <replacement>: replaces the first match of the Python
# regular expression <pattern>, in multiline mode, in <file>. An edit that
# matches nothing marks the plant for judge_stale.
edit() {
	xcrun python3 -I -c 'import re, sys
path, pattern, replacement = sys.argv[1:]
text = open(path).read()
edited = re.sub(pattern, replacement, text, count=1, flags=re.M)
if edited == text:
    sys.exit(3)
open(path, "w").write(edited)' "$fixture/$1" "$2" "$3" || stale=1
}

plant toolchain 'reads version 27\.1, build 0X000' bin/xcodebuild '#!/bin/sh
echo "Xcode 27.1"
echo "Build version 0X000"'
plant toolchain 'reads version 27\.9, build 27A9275' bin/xcodebuild '#!/bin/sh
echo "Xcode 27.9"
echo "Build version 27A9275"'
plant toolchain 'reads version 27\.10, build 27A9275' bin/xcodebuild '#!/bin/sh
echo "Xcode 27.10"
echo "Build version 27A9275"'
plant toolchain 'reads version none, build none' bin/xcodebuild '#!/bin/sh'
# The version is read from .xcode-version: a digit added there is a version
# no Xcode reads.
plant toolchain 'xcode-version names version 27\.19' .xcode-version '9'

# The tools tools.lock pins: another version, a checksum of zeros, a tool
# that is not installed, and an archive whose checksum differs. No plant
# downloads anything.
edit tools.lock '^swiftlint [0-9.]+ ' 'swiftlint 0.0.1 '
judge toolchain 'check_tools: swiftlint reads [0-9.]+, and tools\.lock pins 0\.0\.1' "swiftlint pinned at another version"
for target in toolchain bootstrap; do
	edit tools.lock '^(shellcheck [0-9.]+ )[0-9a-f]{64}$' '\g<1>0000000000000000000000000000000000000000000000000000000000000000'
	judge $target 'checksum for shellcheck is zeros' "a checksum of zeros, through make $target"
done
edit Makefile '^export TOOLS_DIR := \.build/tools$' 'export TOOLS_DIR := planted-tools'
judge toolchain 'check_tools: swiftlint is not installed' "a tool that is not installed, through make toolchain"
for expected in 'bin/swiftlint: (No such file|not found)' 'bin/shellcheck: (No such file|not found)' \
	'bin/actionlint: (No such file|not found)' 'check_workflows: .*shellcheck could not run'; do
	edit Makefile '^export TOOLS_DIR := \.build/tools$' 'export TOOLS_DIR := planted-tools'
	judge lint "$expected" "no installed tools, through make lint, for $expected"
done
edit Makefile '^export TOOLS_DIR := \.build/tools$' 'export TOOLS_DIR := planted-tools'
judge project 'bin/xcodegen: (No such file|not found)' "a tool that is not installed, through make project"
# A shellcheck first on PATH that finds nothing: the pinned one must still
# find each planted finding, so no check runs shellcheck from PATH.
silent_shellcheck() {
	mkdir -p "$fixture/bin"
	printf '#!/bin/sh\nexit 0\n' > "$fixture/bin/shellcheck"
	chmod +x "$fixture/bin/shellcheck"
}
# The plants are the literal text $1, for shellcheck to find unquoted.
# shellcheck disable=SC2016
{
	silent_shellcheck
	plant lint 'planted\.sh.*SC2086' scripts/planted.sh '#!/bin/sh
echo $1'
	silent_shellcheck
	plant lint 'planted\.yml.*SC2086' .github/workflows/planted.yml 'on: push
jobs:
  planted:
    runs-on: xcode-27
    steps:
      - run: echo $1'
	silent_shellcheck
	edit .github/actions/toolchain/action.yml '^      run: scripts/select_xcode\.sh$' '      run: echo $1 \&\& scripts/select_xcode.sh'
	judge lint 'action\.yml: step 1: .*SC2086' "an unquoted argument in the toolchain action, with a silent shellcheck on PATH"
}
edit Makefile '^export TOOLS_DIR := \.build/tools$' 'export TOOLS_DIR := planted-tools'
mkdir -p "$fixture/planted-tools/archives"
# shellcheck source=scripts/tools.sh
. "$root/scripts/tools.sh"
tools_pins | while read -r tool version _; do
	echo planted > "$fixture/planted-tools/archives/$tool-$version-$(basename "$(tool_url "$tool" "$version")")"
done
judge bootstrap 'install_tools: .* has checksum [0-9a-f]{64}, and tools\.lock pins' "an archive whose checksum differs"

plant fmt-check 'Planted\.swift.*Spacing' Sources/ExpressionCore/Planted.swift 'let   planted=1'
plant fmt-check 'Planted\.swift.*Spacing' Tests/ExpressionCoreTests/Planted.swift 'let   planted=1'
plant fmt-check 'Planted\.swift.*Spacing' App/Operand/Planted.swift 'let   planted=1'

# A TODO is a warning, which only --strict fails.
plant lint 'Planted\.swift.*\(todo\)' Sources/ExpressionCore/Planted.swift '// TODO: planted'
plant lint 'Planted\.swift.*\(todo\)' Tests/ExpressionCoreTests/Planted.swift '// TODO: planted'
plant lint 'Planted\.swift.*\(todo\)' App/Operand/Planted.swift '// TODO: planted'
# The plant is the literal text $1, for shellcheck to find unquoted.
# shellcheck disable=SC2016
plant lint 'planted\.sh.*SC2086' scripts/planted.sh '#!/bin/sh
echo $1'
plant lint 'planted\.yml.*label "xcode-99" is unknown' .github/workflows/planted.yml 'on: push
jobs:
  planted:
    runs-on: xcode-99
    steps:
      - run: "true"'
# The plant is the literal text $1, for shellcheck to find unquoted.
# shellcheck disable=SC2016
plant lint 'planted\.yml.*SC2086' .github/workflows/planted.yml 'on: push
jobs:
  planted:
    runs-on: xcode-27
    steps:
      - run: echo $1'

plant build "Planted\.swift.*error: initialization of immutable value 'unused' was never used" \
	Sources/ExpressionCore/Planted.swift 'func planted() {
    let unused = 1
}'

# A Swift file new to App/Operand is not compiled until the project is
# regenerated, so the app's plant goes in its one file.
plant build-app "OperandApp\.swift.*error: initialization of immutable value 'unused' was never used" \
	App/Operand/OperandApp.swift '
func planted() {
    let unused = 1
}'

plant test "Planted\.swift.*error: initialization of immutable value 'unused' was never used" \
	Tests/ExpressionCoreTests/Planted.swift 'func planted() {
    let unused = 1
}'
plant test 'Test planted\(\) recorded an issue at Planted\.swift' Tests/ExpressionCoreTests/Planted.swift 'import Testing

@Test func planted() {
    Issue.record("planted")
}'

# The rules scripts/check_workflows.py holds, each broken once in the
# fixture's own workflow, action or Makefile.
ci=.github/workflows/ci.yml
action=.github/actions/toolchain/action.yml
rule='check_workflows: '
edit $ci '^permissions:\n  contents: read$' 'permissions: write-all'
judge lint "$rule.*top-level permissions" "permissions: write-all"
edit $ci '^    runs-on: xcode-27$' '    runs-on: macos-latest'
judge lint "$rule.*runs-on macos-latest" "runs-on: macos-latest"
edit $ci '^    timeout-minutes: [0-9]+\n' ''
judge lint "$rule.*has no timeout-minutes" "a job with no timeout-minutes"
edit $ci 'actions/checkout@[0-9a-f]{40}' 'actions/checkout@v7'
judge lint "$rule.*actions/checkout@v7, which is not pinned" "actions/checkout@v7"
edit $ci '^  cancel-in-progress: .*$' '  cancel-in-progress: true'
judge lint "$rule.*concurrency must be" "cancel-in-progress: true"
edit $ci '^  pull_request:$' '  pull_request:\n    branches: [main]'
judge lint "$rule.*pull_request trigger has a filter" "a branch filter on pull_request"
edit $ci '^    timeout-minutes: ([0-9]+)$' '    timeout-minutes: \1\n    continue-on-error: true'
judge lint "$rule.*job [a-z-]+ has continue-on-error" "continue-on-error on a job"
edit $ci '^(      - name: Run the tests)$' '\1\n        continue-on-error: true'
judge lint "$rule.*step [0-9]+ of job test has continue-on-error" "continue-on-error on a step"
edit $ci '^(    name: Test)$' '\1\n    if: false'
judge lint "$rule.*job test has a job-level if" "a job-level if: on a leg"
edit $ci '^      - uses: \./\.github/actions/toolchain\n' ''
judge lint "$rule.*does not run \./\.github/actions/toolchain" "a job without the toolchain action"
edit $ci '^      - uses: actions/checkout@.*\n        with:\n          persist-credentials: false\n' ''
judge lint "$rule.*does not check out the commit" "a job without the checkout"
edit $action '^      run: make toolchain\n' ''
judge lint "$rule.*action\.yml: the toolchain action does not run" "the toolchain action without make toolchain"
# The edit is the literal text $1, for shellcheck to find unquoted.
# shellcheck disable=SC2016
edit $action '^      run: scripts/select_xcode\.sh$' '      run: echo $1 \&\& scripts/select_xcode.sh'
judge lint "$rule.*action\.yml: step 1: .*SC2086" "an unquoted argument in the toolchain action"
edit Makefile '^ci: toolchain ' 'ci: '
judge lint "$rule.*make toolchain is not the first leg" "make toolchain taken out of ci:"
edit $ci '^  test:\n(?:(?:    .*)?\n)*' ''
edit $ci '^      - test\n' ''
judge lint "$rule.*make test, a leg of ci:, is run by 0 jobs" "the test job taken out with its need"
edit $ci '^    if: always\(\)\n' ''
judge lint "$rule.*ci-success has no if: always\(\)" "CI Success without if: always()"
edit $ci '^      - test\n' ''
judge lint "$rule.*ci-success does not need test" "test taken out of CI Success's needs"
edit $ci '^        run: make test$' '        run: make test || true'
judge lint "$rule.*runs 'make test \|\| true', not make <target> alone" "a leg's failure swallowed by its shell"
edit $ci 'run: scripts/ci_verdict\.sh' 'run: "true"'
judge lint "$rule.*does not run scripts/ci_verdict\.sh" "CI Success without the verdict"
edit $ci '^(        run: make test)$' '        if: false\n\1'
judge lint "$rule.*step 3 of job test carries \['if'\]" "an if: on a leg's step"
edit $ci '^(      - uses: \./\.github/actions/toolchain)$' '\1\n        if: false'
judge lint "$rule.*step 2 of job [a-z-]+ carries \['if'\]" "an if: on the toolchain step"
edit $ci '^(      - name: Every other job succeeded or was skipped)$' '\1\n        if: false'
judge lint "$rule.*step 3 of job ci-success carries \['if'\]" "an if: on the verdict step"
edit $action '^(      run: make toolchain)$' '      if: false\n\1'
judge lint "$rule.*action\.yml: step [0-9]+ carries \['if'\]" "an if: on a step of the toolchain action"
edit $ci '^(jobs:)$' 'env:\n  MAKEFLAGS: -n\n\1'
judge lint "$rule.*the workflow carries \['env'\]" "MAKEFLAGS set for the workflow"
edit $ci '^(        run: make build)$' '        env:\n          MAKEFLAGS: -n\n\1'
judge lint "$rule.*step 3 of job build carries \['env'\]" "MAKEFLAGS set on a leg's step"
edit $ci '^(        run: make build-app)$' '        env:\n          DEVELOPER_DIR: /Applications/Xcode.app/Contents/Developer\n\1'
judge lint "$rule.*step 3 of job build-app carries \['env'\]" "DEVELOPER_DIR set on a leg's step"
edit $ci '^(          persist-credentials: false)$' '\1\n          ref: main'
judge lint "$rule.*step 1 of job [a-z-]+ checks out with" "a checkout of main"
edit $ci '^  pull_request:\n' ''
judge lint "$rule.*the workflow runs on .*, not exactly" "the pull_request trigger taken out"
edit $ci '^    branches: \[main\]$' '    branches: [main, release]'
judge lint "$rule.*the workflow runs on .*, not exactly" "push on another branch"
for key in '  planted: # a comment' '  "planted":' '  planted :'; do
	printf '%s\n    runs-on: xcode-27\n' "$key" >> "$fixture/$ci"
	judge lint "$rule.*ci-success does not need planted" "a job written as $key"
done
plant lint "$rule.*cannot read" $ci '  planted: &anchor'
plant lint "$rule.*cannot read '\? planted' as a key" $ci '  ? planted'

exit "$failed"
