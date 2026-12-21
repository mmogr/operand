#!/bin/sh
# For a `make check-print` that passes a print in the shipped code, or passes
# with nothing to read; or that takes a comment, a string, a member or a
# declaration of the same name for a print. Each plant changes the fixture
# scripts/selftest_fixture.sh builds. The plants are Swift's literal text.
# shellcheck disable=SC2016
set -eu

selftest=check_no_print_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

dir=Sources/ExpressionCore
app=App/Operand/OperandApp.swift
c='check_no_print: '

expect $dir/Print.swift ':1: print$' 'let planted: Void = print(1)'
expect $dir/Debug.swift ':1: debugPrint$' 'let planted: Void = debugPrint(1)'
expect $dir/Swift.swift ':1: print$' 'let planted: Void = Swift.print(1)'
expect $dir/Spaced.swift ':1: print$' 'let planted: Void = Swift . print(1)'
expect $dir/Lines.swift ':2: print$' 'let planted: Void = Swift
    .print(1)'
expect $dir/Backticks.swift ':1: print$' 'let planted: Void = `Swift`.`print`(1)'
expect $dir/Pattern.swift ':2: print$' 'switch planted {
    case print("x"): return true
}'
expect $dir/PatternList.swift ':2: print$' 'switch planted {
    case copy, print: return true
}'
expect $dir/Uncalled.swift ':1: print$' 'let planted = print'
expect $dir/Ternary.swift ':1: print$' 'let planted = flag ? print : debugPrint'
expect $dir/Split.swift ':2: print$' 'func planted() {
    print (
        1
    )
}'
expect $dir/Condition.swift ':2: print$' '#if DEBUG
let planted: Void = print(1)
#endif'
expect $dir/Interpolated.swift ':1: print$' 'let planted = "\(print(1))"'
expect $app ':11: print$' 'let planted: Void = print(1)'
refuses check-print

# A refusal of the reader is this check's own failure when it is run alone.
plant check-print "$c$dir/Comment\.swift:1: a string that does not end on its line" $dir/Comment.swift 'let planted = "print(1)'

# Comments, strings, members and declarations of the same name, labels and
# longer names are not prints; the tests are outside the rule.
passes check-print "print in comments, strings, members, declarations, labels and longer names" $dir/Planted.swift '// print(1)
/* debugPrint(1) */
let plantedString = "print(\(1))"
let plantedBlock = """
    print(1)
    """
let plantedMember = printer . print(page)
let plantedMemberOnTheNextLine = printer
    .print(page)
let plantedLonger = blueprint + printed + debugPrinter
let plantedLabel = planted(1, print: 2)
enum Planted {
    case draw, print(Int)
    case copy,
        paste,
        print
    func debugPrint(_ value: Int) {}
    func planted(print value: Int, debugPrint other: Int) {}
}
enum MenuItem { case copy, print }'
passes check-print "print in a test" Tests/ExpressionCoreTests/Planted.swift 'let planted: Void = print(1)'

# Nothing to read.
rm -r "$fixture/App"
judge check-print "${c}App does not exist" "no App folder"
rm -r "$fixture/Sources"
judge check-print "${c}Sources does not exist" "no Sources folder"
rm "$fixture"/Sources/*/Fixture.swift
judge check-print "${c}git lists no Swift file under Sources" "no Swift file under Sources"
rm "$fixture/$app"
judge check-print "${c}git lists no Swift file under App" "no Swift file under App"

# Through make enforce: this check runs, and runs after another that fails.
expect $dir/Planted.swift ':1: print$' 'let planted: Void = print(1)'
expect $dir/Import.swift ':1: ExpressionCore imports SwiftUI' 'import SwiftUI'
refuses enforce

finish
