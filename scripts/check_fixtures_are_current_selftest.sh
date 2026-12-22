#!/bin/sh
# For a `make check-fixtures` that passes a fixtures/expressions.json that is
# not what `make fixtures` writes, or a writer that fails or writes nothing,
# or a fixture git does not list; or a `make enforce` that does not run it.
# The fixture scripts/selftest_fixture.sh builds holds no Swift that writes
# the file, so each plant puts a swift of its own first on PATH, which writes
# to the path it is given last: a copy of the committed fixture, as the
# definitions would, or other bytes, as changed definitions would.
# shellcheck disable=SC2016
set -eu

selftest=check_fixtures_are_current_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

c='check_fixtures_are_current: '
file=fixtures/expressions.json
differs="$c$file:([0-9]+): differs from what make fixtures writes"
# The stand-ins write to their last argument: the fixture as the tree holds
# it, kept aside before any plant, or other bytes.
cp "$fixture/$file" "$scratch/expressions.json"
writes_the_fixture="#!/bin/sh
for out; do :; done
cp '$scratch/expressions.json' \"\$out\""
writes_other_bytes='#!/bin/sh
for out; do :; done
printf "{}\n" > "$out"'

# stand_in <script>: puts <script> first on PATH as swift, until the next
# reset of the fixture.
stand_in() {
	mkdir -p "$fixture/bin"
	printf '%s\n' "$1" > "$fixture/bin/swift"
	chmod +x "$fixture/bin/swift"
}

stand_in "$writes_the_fixture"
passes check-fixtures "a fixture that is what the writer writes" bin/swift ''

# The fixture changed by hand, at its start, in a case, and at its end.
edit $file '^\{"version":[0-9]+,' '{"version":0,'
stand_in "$writes_the_fixture"
judge check-fixtures "${c}$file:1: differs" "the fixture's version changed by hand"
edit $file '"expression":-12\}' '"expression":-13}'
stand_in "$writes_the_fixture"
judge check-fixtures "${c}$file:3: differs" "a case of the fixture changed by hand"
printf 'planted\n' >> "$fixture/$file"
stand_in "$writes_the_fixture"
judge check-fixtures "$differs" "a line added to the end of the fixture"

# The definitions changed without `make fixtures`.
stand_in "$writes_other_bytes"
judge check-fixtures "$differs" "definitions that write other bytes"

# A writer that fails or writes nothing, and no fixture at all.
stand_in '#!/bin/sh
exit 1'
judge check-fixtures "${c}make fixtures failed" "a writer that fails"
stand_in '#!/bin/sh
exit 0'
judge check-fixtures "${c}make fixtures wrote nothing" "a writer that writes nothing"
rm "$fixture/$file"
stand_in "$writes_the_fixture"
judge check-fixtures "${c}$file is not in the tree" "no fixture"

# Through make enforce: this check runs, and runs after one that fails.
expect Sources/ExpressionCore/Comment.swift ':1: a block comment that does not end' '/* planted'
expect $file ':[0-9]+: differs from what make fixtures writes' 'planted'
stand_in "$writes_the_fixture"
refuses enforce

finish
