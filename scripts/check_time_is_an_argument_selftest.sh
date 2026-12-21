#!/bin/sh
# For a `make check-clock` that passes a clock read or a random draw outside
# a view, or passes with nothing to read; or that refuses a clock or a
# generator passed in, a view, a comment or a string. The names the check
# lists are read from it, so each is planted. Each plant changes the fixture
# scripts/selftest_fixture.sh builds. The plants are Swift's literal text.
# shellcheck disable=SC2016
set -eu

selftest=check_time_is_an_argument_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

dir=Sources/ExpressionCore
app=App/Operand/OperandApp.swift
c='check_time_is_an_argument: '

# listed <name>: the entries of the list <name> in the check, one a line.
listed() {
	xcrun python3 -I -c 'import ast, re, sys
found = re.search(r"^%s = (\[.*?\])$" % re.escape(sys.argv[2]), open(sys.argv[1]).read(), re.M | re.S)
print("\n".join(ast.literal_eval(found.group(1))))' "$root/scripts/check_time_is_an_argument.sh" "$1"
}

# each <what> <form>...: plants each <form> in a file of its own and expects
# a finding of <what> on its line.
number=0
each() {
	what=$1
	shift
	for form in "$@"; do
		number=$((number + 1))
		expect "$dir/Form$number.swift" ":1: $what" "let planted = $form"
	done
}

each 'reads the clock: ' 'Date()' 'Date.init()' 'Date(timeIntervalSinceNow: 1)' \
	'Date.init(timeIntervalSinceNow: 1)' 'NSDate()' 'planted.timeIntervalSinceNow' \
	'Date.timeIntervalSinceReferenceDate' 'Date.now' 'Foundation.Date()' '`Date`()' \
	'ContinuousClock.now' 'DispatchTime.now()' 'Date . now' 'f(.now)' 'f(deadline: .now() + 1)' \
	'f(clock: .continuous)' 'f(clock: .suspending)' 'ContinuousClock()' 'SuspendingClock()' \
	'time(nil)' 'Darwin.time(nil)'
# Each name the check lists, and no other: a name added or taken out there is
# added or taken out here as well.
holds() {
	[ "$(listed "$1" | tr '\n' ' ')" = "$2 " ] && return
	echo "$selftest: $1 in scripts/check_time_is_an_argument.sh is not $2" >&2
	failed=1
}
clocks='CFAbsoluteTimeGetCurrent CACurrentMediaTime mach_absolute_time mach_continuous_time clock_gettime clock_gettime_nsec_np gettimeofday systemUptime'
random='SystemRandomNumberGenerator arc4random arc4random_uniform arc4random_buf drand48 erand48 lrand48 mrand48 SecRandomCopyBytes globallyUniqueString'
holds CLOCKS "$clocks"
holds RANDOM "$random"
for name in $clocks; do
	each 'reads the clock: ' "$name"
done
for name in $random; do
	each 'draws a random number: ' "$name"
done
each 'draws a random number: ' 'UUID()' 'UUID.init()' 'NSUUID()' 'Hasher()' 'random()' 'rand()' \
	'Int.random(in: 1...6)' 'Bool.random()' '[1].randomElement()' '[1].shuffled()' 'planted.shuffle()' \
	'Double.random(in: 0..<f(1, using: 2))'
expect $dir/Line.swift ':3: reads the clock: Date' 'import Foundation

let planted = Date()'
expect $dir/Lines.swift ':1: reads the clock: Date .now' 'let planted = Date
    .now'
refuses check-clock

# A refusal of the reader is this check's own failure when it is run alone.
expect $dir/Comment.swift ':1: a block comment that does not end' '/* Date()'
expect $dir/Statements.swift ':1: cannot read the import' 'import Foundation; import SwiftUI'
refuses check-clock

passes check-clock "a clock and a generator passed in, and the names in comments and strings" $dir/Planted.swift '// Date() .now
/* Int.random(in: 1...6) */
let plantedString = "Date() \(1) UUID()"
func planted(clock: some Clock, generator: inout some RandomNumberGenerator) {
    _ = clock.now
    _ = planted.continuous
    _ = Int.random(in: 1...6, using: &generator)
    _ = [1].shuffled(using: &generator)
    _ = Date(timeIntervalSince1970: 0)
    _ = UUID(uuidString: "")
    _ = planted.time
}'
passes check-clock "Date() in a view" $app 'let planted = Date()'
passes check-clock "Date() in a file that imports SwiftUI" $dir/Planted.swift 'import SwiftUI
let planted = Date()'
passes check-clock "Date() in a file that imports UIKit" $dir/Planted.swift 'import UIKit
let planted = Date()'
passes check-clock "Date() in a test" Tests/ExpressionCoreTests/Planted.swift 'let planted = Date()'

# Nothing to read.
rm -r "$fixture/App"
judge check-clock "${c}App does not exist" "no App folder"
rm -r "$fixture/Sources"
judge check-clock "${c}Sources does not exist" "no Sources folder"
rm "$fixture"/Sources/*/Fixture.swift
judge check-clock "${c}git lists no Swift file under Sources" "no Swift file under Sources"
rm "$fixture/$app"
judge check-clock "${c}git lists no Swift file under App" "no Swift file under App"

# Through make enforce: this check runs, and runs after another that fails.
expect $dir/Planted.swift ':1: reads the clock: Date' 'let planted = Date()'
expect $dir/Import.swift ':1: ExpressionCore imports SwiftUI' 'import SwiftUI'
refuses enforce

finish
