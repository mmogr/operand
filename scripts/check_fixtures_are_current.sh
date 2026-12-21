#!/bin/sh
# For a fixtures/expressions.json that is not what the Swift definitions
# write: an operation, a worked example, a kind of structure or the encoded
# form changed in Swift without `make fixtures`, or the fixture changed by
# hand. The engine's own tests read the fixture, so they would go on testing
# what Swift no longer sends or reads.
#
# It runs the package's FixtureWriter, as `make fixtures` does, into a
# scratch folder, and compares what it writes with the fixture byte for
# byte, naming the first line that differs. The tree is only read, but for
# the build under .build. A writer that fails, or writes nothing, fails the
# check, and so does a fixture git does not list. As the other checks read
# the files git lists, a fixture that is there and untracked, but not
# ignored, is compared and can pass; review sees that it is added. swift is
# the one on PATH.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
c='check_fixtures_are_current: '
fixture=fixtures/expressions.json
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

if [ ! -f "$root/$fixture" ] || [ -z "$(git -C "$root" ls-files --cached --others --exclude-standard -- "$fixture")" ]; then
	echo "${c}$fixture is not in the tree, and make fixtures writes it" >&2
	exit 1
fi
if ! swift run --package-path "$root" -q FixtureWriter "$scratch/expressions.json" > "$scratch/log" 2>&1; then
	cat "$scratch/log" >&2
	echo "${c}make fixtures failed, so $fixture was not compared" >&2
	exit 1
fi
if [ ! -s "$scratch/expressions.json" ]; then
	echo "${c}make fixtures wrote nothing, so $fixture was not compared" >&2
	exit 1
fi
if ! cmp -s "$root/$fixture" "$scratch/expressions.json"; then
	# diff's first line starts with the first line of the fixture it changes.
	line=$(diff "$root/$fixture" "$scratch/expressions.json" | sed -n '1s/^\([0-9][0-9]*\).*/\1/p')
	echo "${c}$fixture:${line:-1}: differs from what make fixtures writes; run make fixtures" >&2
	exit 1
fi
echo "${c}$fixture is what make fixtures writes"
