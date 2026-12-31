#!/bin/sh
# For a `make check-switches` that passes a switch of the tests' in a release
# build, or passes with none to read; or that takes one in debug code, or a
# comment, for one. Each plant changes the fixture scripts/selftest_fixture.sh
# builds. The plants are Swift's literal text.
set -eu

selftest=check_test_switches_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

dir=Sources/ExpressionCore

expect $dir/Bare.swift ':1: OPERAND_A outside' 'let planted = "OPERAND_A"'
expect $dir/Else.swift ':3: OPERAND_A outside' '#if DEBUG
#else
let planted = "OPERAND_A"
#endif'
expect $dir/ElseIf.swift ':3: OPERAND_A outside' '#if DEBUG
#elseif os(iOS)
let planted = "OPERAND_A"
#endif'
expect $dir/After.swift ':3: OPERAND_A outside' '#if DEBUG
#endif
let planted = "OPERAND_A"'
expect $dir/Not.swift ':2: OPERAND_A outside' '#if !DEBUG
let planted = "OPERAND_A"
#endif'
expect $dir/Or.swift ':2: OPERAND_A outside' '#if DEBUG || os(iOS)
let planted = "OPERAND_A"
#endif'
expect $dir/Read.swift ':1: processInfo.environment outside' 'let planted = ProcessInfo.processInfo.environment[name]'
expect $dir/Get.swift ':1: getenv outside' 'let planted = getenv(name)'
expect App/Operand/OperandApp.swift ':11: OPERAND_A outside' 'let planted = "OPERAND_A"'
refuses check-switches

# In debug code, within another condition or with one, and in a comment.
passes check-switches "a switch in debug code" $dir/Planted.swift '// "OPERAND_A" and ProcessInfo.processInfo.environment
#if DEBUG && os(iOS)
#if canImport(UIKit)
let planted = ProcessInfo.processInfo.environment["OPERAND_A"]
#else
let planted = "OPERAND_A"
#endif
#endif'

# Nothing to read: the fixture has no switch.
judge check-switches "check_test_switches: no Swift file names an OPERAND_ switch" "no switch"

# Through make enforce.
expect $dir/Planted.swift ':1: OPERAND_A outside' 'let planted = "OPERAND_A"'
refuses enforce

finish
