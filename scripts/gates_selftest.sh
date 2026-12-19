#!/bin/sh
# For a `make` check that passes the violation it exists to refuse. A
# configuration that no longer reaches a folder, or a build setting that no
# longer makes a warning an error, leaves `make ci` green on a clean tree, so
# only a planted violation shows it.
#
# Each check first runs on an unplanted copy of the working tree, where it
# must pass, so a check that fails on everything cannot pass here either. Then
# each runs on a copy of its own with lines planted in one file, and must fail
# naming that file.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

# The tracked files and the untracked ones git does not ignore, as they are in
# the working tree, in a repository of their own: actionlint finds the
# workflows and its configuration from the repository's root.
copy_tree() {
	mkdir -p "$1"
	(cd "$root" && git ls-files -z --cached --others --exclude-standard | tar --null -T - -cf -) | tar -xf - -C "$1"
	git -C "$1" init -q
}

failed=0

clean="$scratch/clean"
copy_tree "$clean"
if ! make -C "$clean" -s fmt-check lint build build-app test > "$clean.log" 2>&1; then
	echo "gates_selftest: the checks fail on the unplanted tree, so a planted failure would prove nothing:" >&2
	cat "$clean.log" >&2
	exit 1
fi

# expect_refused <check> <file> <lines>: appends <lines> to <file>, which it
# creates if need be, in a copy of its own, and expects `make <check>` to fail
# naming the file. A Swift file new to App/Operand would not be compiled until
# the project is regenerated, so the app's planted lines go in its one file.
plants=0
expect_refused() {
	plants=$((plants + 1))
	dir="$scratch/$plants-$1"
	copy_tree "$dir"
	printf '%s\n' "$3" >> "$dir/$2"
	if make -C "$dir" -s "$1" > "$dir.log" 2>&1; then
		echo "gates_selftest: make $1 passed $2, which it exists to refuse" >&2
		failed=1
	elif ! grep -q "$(basename "$2")" "$dir.log"; then
		echo "gates_selftest: make $1 failed, but not on $2:" >&2
		cat "$dir.log" >&2
		failed=1
	else
		echo "make $1 refuses $2"
	fi
}

expect_refused fmt-check Sources/ExpressionCore/Planted.swift 'public let   planted=1'

expect_refused lint Sources/ExpressionCore/Planted.swift 'public func planted() -> String { ("" as Any) as! String }'

expect_refused lint .github/workflows/planted.yml 'on: push
jobs:
  planted:
    runs-on: xcode-99
    steps:
      - run: "true"'

expect_refused build Sources/ExpressionCore/Planted.swift 'public func planted() {
    let unused = 1
}'

expect_refused build-app App/Operand/OperandApp.swift '
func planted() {
    let unused = 1
}'

expect_refused test Tests/ExpressionCoreTests/PlantedTests.swift 'import Testing

@Test func planted() {
    Issue.record("planted")
}'

exit "$failed"
