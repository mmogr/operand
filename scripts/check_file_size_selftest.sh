#!/bin/sh
# For a `make check-size` that passes a Swift file over 250 lines of code or
# 400 in all, or passes with no Swift file to measure; or that counts a
# comment or a blank line as code, or misses a line of a string. Each limit
# is tried at its value, which passes, and one over it, which fails. Each
# plant changes the fixture scripts/selftest_fixture.sh builds.
set -eu

selftest=check_file_size_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

dir=Sources/ExpressionCore
c='check_file_size: '

# code <n>: n lines of code. comments <n>: n lines that hold only a comment.
code() { seq "$1" | awk '{ printf "let planted%d = 0\n", $1 }'; }
comments() { seq "$1" | awk '{ printf "// planted %d\n", $1 }'; }
over=': 251 lines of code, over 250'
all=': 401 lines, over 400'

expect $dir/Code.swift "$over" "$(code 251)"
expect $dir/All.swift "$all" "$(code 250; comments 151)"
expect $dir/String.swift "$over" "$(code 248)
let planted = \"\"\"
    planted
    \"\"\""
expect $dir/Comment.swift "$over" "$(code 250)
let planted = 0 // planted"
expect Tests/ExpressionCoreTests/Planted.swift "$over" "$(code 251)"
expect App/Operand/OperandApp.swift ': 260 lines of code, over 250' "$(code 251)"
expect Package.swift ': [0-9]+ lines, over 400' "$(comments 400)"
code 251 | awk 'NR > 1 { printf "\n" } { printf "%s", $0 }' > "$fixture/$dir/LastCode.swift"
printf '%s\t%s\n' "$dir/LastCode.swift" "$over" >> "$scratch/expected"
{ code 250; comments 151; } | awk 'NR > 1 { printf "\n" } { printf "%s", $0 }' > "$fixture/$dir/LastAll.swift"
printf '%s\t%s\n' "$dir/LastAll.swift" "$all" >> "$scratch/expected"
refuses check-size

passes check-size "250 lines of code" $dir/Planted.swift "$(code 250)"
passes check-size "250 lines of code and 150 of comments" $dir/Planted.swift "$(code 250; comments 150)"
passes check-size "250 lines of code, blank lines in and out of a string, and a block comment over 4 lines" \
	$dir/Planted.swift "$(code 247)

let planted = \"\"\"

    planted
    \"\"\"
/* planted
   planted
   planted
   planted */"

# SwiftLint leaves the size of a file to this check.
passes lint "a file of 401 lines and a type of 251 lines of code, which check-size owns" $dir/Planted.swift \
	"enum Planted {
$(code 251 | sed 's/^/    static /')
}
$(comments 148)"

# A refusal of the reader is this check's own failure when it is run alone,
# and no Swift file is none to measure.
plant check-size "$c$dir/Comment\.swift:1: a block comment that does not end" $dir/Comment.swift '/* planted'
find "$fixture" -name '*.swift' ! -path "$fixture/.build/*" -exec rm {} +
judge check-size "${c}git lists no Swift file" "no Swift file at all"

# Through make enforce: this check runs, and runs after another that fails.
expect $dir/Planted.swift "$over" "$(code 251)"
expect $dir/Import.swift ':1: ExpressionCore imports SwiftUI' 'import SwiftUI'
refuses enforce

finish
