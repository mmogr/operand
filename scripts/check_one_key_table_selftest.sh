#!/bin/sh
# For a `make check-one-key-table` that passes a key's text written in the
# Keypad module outside the table, or passes with nothing to read; or that
# takes a comment, the table itself or another module for a violation. Each
# plant changes the fixture scripts/selftest_fixture.sh builds.
# shellcheck disable=SC2016
set -eu

selftest=check_one_key_table_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

dir=Sources/Keypad
c='check_one_key_table: '

expect $dir/View.swift ':1: a string literal' 'let planted = "7"'
expect $dir/Lines.swift ':2: a string literal' 'let planted =
    """
    EXE
    """'
expect $dir/Raw.swift ':1: a string literal' 'let planted = #"ans"#'
expect $dir/Interpolated.swift ':1: a string literal' 'let planted = "\(1)"'
refuses check-one-key-table

passes check-one-key-table "a label in the table" $dir/KeyTable.swift 'let planted = "7"'
passes check-one-key-table "a label in a comment" $dir/View.swift '// The "7" key.'
passes check-one-key-table "a string in another module" Sources/ExpressionCore/Planted.swift 'let planted = "7"'
passes check-one-key-table "a string in the module's tests" Tests/KeypadTests/Planted.swift 'let planted = "7"'

rm "$fixture/$dir/Fixture.swift"
judge check-one-key-table "${c}git lists no Swift file under $dir/" "no Swift file in the module"

# Through make enforce: this check runs, and runs after another that fails.
expect $dir/Planted.swift ':1: a string literal' 'let planted = "7"'
expect Sources/ExpressionCore/Import.swift ':1: ExpressionCore imports SwiftUI' 'import SwiftUI'
refuses enforce

finish
