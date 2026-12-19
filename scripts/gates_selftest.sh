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

# A repository of its own, so each plant is undone by a reset.
git -C "$fixture" init -q
git -C "$fixture" add -A
git -C "$fixture" -c user.name=selftest -c user.email=selftest@invalid -c commit.gpgsign=false \
	-c core.hooksPath=/dev/null commit -q -m fixture

failed=0
esc=$(printf '\033')

# plant <target> <expected> <file> <lines>: appends <lines> to <file> in the
# fixture and expects `make <target>` to fail with a line matching the
# extended regular expression <expected>. A file planted under bin/ is made
# executable, and bin/ comes first on PATH, so a plant can stand in for a
# tool.
plant() {
	mkdir -p "$fixture/$(dirname "$3")"
	printf '%s\n' "$4" >> "$fixture/$3"
	case "$3" in bin/*) chmod +x "$fixture/$3" ;; esac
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

exit "$failed"
