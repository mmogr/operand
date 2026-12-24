#!/bin/sh
# For a `make check-markers` that passes a file with a marker of an
# unresolved merge in it, in Swift, Python, Markdown, JSON or plain text;
# that refuses a longer run of `=`, a marker that does not start its line,
# or a file that is not text; or a `make enforce` that does not run it. Each
# plant changes the fixture scripts/selftest_fixture.sh builds. The markers
# are built here, so that no line of this file is one.
set -eu

selftest=check_conflict_markers_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

seven() { printf '%s%s%s%s%s%s%s' "$1" "$1" "$1" "$1" "$1" "$1" "$1"; }
ours=$(seven '<')
base=$(seven '|')
between=$(seven '=')
theirs=$(seven '>')
found=': a marker of an unresolved merge'

expect docs/what-is-true-today.md ":[0-9]+$found" "$ours HEAD"
expect Sources/ExpressionCore/Planted.swift ":2$found" "let planted = 1
$between"
expect bridge/planted.py ":1$found" "$theirs b1b90f2 (a change)"
expect fixtures/planted.json ":1$found" "$base merged common ancestors"
expect docs/planted.txt ":2$found" "planted
$between  "
refuses check-markers

# What is not a marker as git writes one.
passes check-markers 'a longer run of equals signs' docs/planted.rst "$between$between"
passes check-markers 'a marker that does not start its line' docs/planted.md "    $ours HEAD"
passes check-markers 'seven of a kind with no space after' docs/planted.txt "$ours""HEAD"
printf '%s HEAD\n\000' "$ours" > "$fixture/docs/planted.bin"
passes check-markers 'a file with a NUL in it' docs/other.md 'planted'

# Through make enforce: this check runs, and runs after one that fails.
expect Sources/ExpressionCore/Comment.swift ':1: a block comment that does not end' '/* planted'
expect docs/planted.md ":1$found" "$theirs main"
refuses enforce

finish
