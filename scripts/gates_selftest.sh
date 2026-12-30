#!/bin/sh
# For a `make` check that passes the violation it exists to refuse: a flag
# dropped from a command, a folder dropped from a check's reach, a build
# setting that no longer makes a warning an error, a build no longer run
# through scripts/build_warnings.sh. `make ci` on a clean tree
# passes either way, so only a planted violation shows it. The plants run on
# the fixture scripts/selftest_fixture.sh builds.
set -eu

selftest=gates_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

plant fmt-check 'Planted\.swift.*Spacing' Sources/ExpressionCore/Planted.swift 'let   planted=1'
plant fmt-check 'Planted\.swift.*Spacing' Tests/ExpressionCoreTests/Planted.swift 'let   planted=1'
plant fmt-check 'Planted\.swift.*Spacing' App/Operand/Planted.swift 'let   planted=1'
plant fmt-check 'Planted\.swift.*Spacing' Trial/EngineTrial/Planted.swift 'let   planted=1'

# A TODO is a warning, which only --strict fails.
plant lint 'Planted\.swift.*\(todo\)' Sources/ExpressionCore/Planted.swift '// TODO: planted'
plant lint 'Planted\.swift.*\(todo\)' Tests/ExpressionCoreTests/Planted.swift '// TODO: planted'
plant lint 'Planted\.swift.*\(todo\)' App/Operand/Planted.swift '// TODO: planted'
plant lint 'Planted\.swift.*\(todo\)' Trial/EngineTrial/Planted.swift '// TODO: planted'
plant lint 'Planted\.swift.*\(scale_of_one\)' Sources/ExpressionCore/Planted.swift 'struct Planted {
    @ScaledMetric(relativeTo: .title2) private var textScale = 1.0
}'
plant lint 'Planted\.swift.*\(scale_of_one\)' Sources/ExpressionCore/Planted.swift 'struct Planted {
    @ScaledMetric private var textScale: Double = 1
}'
plant lint 'Planted\.swift.*\(scale_of_one\)' Sources/ExpressionCore/Planted.swift 'struct Planted {
    @ScaledMetric(wrappedValue: 1, relativeTo: .title2) private var textScale
}'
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

# What the compiler makes no error of, though it is told to make every warning
# one: a view's own value, which is the main actor's, read where no actor is.
# scripts/build_warnings.sh fails each build for it.
offactor='struct Planted: View {
    static let space = 6.0
    var body: some View { Color.clear }
}

enum PlantedRule {
    static var twice: Double { Planted.space * 2 }
}'
refused="warning: main actor-isolated static property 'space' can not be referenced from a nonisolated context"
plant build "build_warnings: .*Planted\\.swift.*$refused" Sources/ExpressionCore/Planted.swift "import SwiftUI

$offactor"
plant build-app "build_warnings: .*OperandApp\\.swift.*$refused" App/Operand/OperandApp.swift "
$offactor"
plant test "build_warnings: .*Planted\\.swift.*$refused" Tests/ExpressionCoreTests/Planted.swift "import SwiftUI

$offactor"
# A build made again compiles only what has changed, and would pass a file it
# has warned of once. The first build here fails; the one judged is the second.
printf 'import SwiftUI\n\n%s\n' "$offactor" > "$fixture/Sources/ExpressionCore/Planted.swift"
make -C "$fixture" -s build > /dev/null 2>&1 || true
judge build "build_warnings: .*Planted\\.swift.*$refused" "Sources/ExpressionCore/Planted.swift, in a build made again"

finish
