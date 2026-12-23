#!/bin/sh
# For a `make unused` that passes unused code in the package, its tests or the
# app, or that passes having scanned nothing; and for one that reports code
# that is used, or lets an exception stand over it. Each plant changes the
# fixture scripts/selftest_fixture.sh builds. A plant is a build of the
# package and one of the app, so the unused declarations are planted together.
set -eu

selftest=check_unused_selftest
fixture_in=checkout
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

core=Sources/ExpressionCore
tests=Tests/ExpressionCoreTests
app=App/Operand/OperandApp.swift

# Code in use: by the module, by a test alone, through a plain import and
# through `@testable import`, by the app alone; the properties of a type the
# encoder writes; a protocol's requirement met by a conformance; a view only
# a preview shows; and an exception over a declaration nothing uses.
used() {
	# The placeholder of every other module of the fixture is used by nothing,
	# so it carries an exception and only this self-test's plants are judged.
	for other in "$fixture"/Sources/*/Fixture.swift "$fixture"/Tests/*/Fixture.swift "$fixture"/SymPyEngine/*/Fixture.swift; do
		printf '%s\n' '// periphery:ignore - a placeholder of the fixture' 'let fixture = 0' > "$other"
	done
	cat > "$fixture/$core/Fixture.swift" <<'SWIFT'
import Foundation

public func usedByATest() -> Int { usedInside() }
public func usedByATestableTest() -> Int { 1 }
public func usedByTheApp() -> String { "" }
func usedInside() -> Int { 0 }
public struct Entry: Codable {
    public let expression: String
    public let savedAt: Double
    public init(expression: String, savedAt: Double) {
        self.expression = expression
        self.savedAt = savedAt
    }
}
public func save(_ entry: Entry) throws -> Data { try JSONEncoder().encode(entry) }
public protocol Shape { func area() -> Double }
public struct Square: Shape {
    public init() {}
    public func area() -> Double { 1 }
}
// periphery:ignore - planted, to show an exception is kept
func excepted() {}
SWIFT
	cat > "$fixture/$tests/Fixture.swift" <<'SWIFT'
import ExpressionCore
import Testing

@Test func planted() throws {
    #expect(usedByATest() == 0)
    #expect(try !save(Entry(expression: "x", savedAt: 0)).isEmpty)
    let shape: any Shape = Square()
    #expect(shape.area() == 1)
}
SWIFT
	cat > "$fixture/$tests/Testable.swift" <<'SWIFT'
@testable import ExpressionCore
import Testing

@Test func testable() { #expect(usedByATestableTest() == 1) }
SWIFT
	edit $app '^import SwiftUI$' 'import ExpressionCore\nimport SwiftUI'
	edit $app 'Color\.clear' 'Text(usedByTheApp())'
	printf '%s\n' '' 'struct PlantedView: View {' '    var body: some View { Text("") }' '}' '' '#Preview { PlantedView() }' >> "$fixture/$app"
}
used
if make -C "$fixture" -s unused > "$scratch/log" 2>&1; then
	echo "make unused passes code in use, through each way above, and an exception over code nothing uses"
else
	echo "$selftest: make unused failed on code in use, or on an exception over code nothing uses:" >&2
	cat "$scratch/log" >&2
	failed=1
fi

# The same, with unused code in each folder and an exception over used code.
expect $core/Planted.swift ":1:6: .*Unused function 'unused\(\)'" 'func unused() {}'
expect $core/Planted.swift ":2:13: .*Unused function 'unusedPublic\(\)'" 'public func unusedPublic() {}'
expect $core/Planted.swift ":3:5: .*Unused property 'unusedConstant'" 'let unusedConstant = 0'
expect $core/Planted.swift ":5:13: .*Superfluous ignore comment for function 'outside\(\)'" '// periphery:ignore - planted, over code a test uses
public func outside() {}'
expect $tests/Import.swift ":1:1: .*Unused imported module 'ExpressionCore'" 'import ExpressionCore'
expect $tests/Planted.swift ":7:6: .*Unused function 'helper\(\)'" 'import ExpressionCore
import Testing

@Test func more() {
    outside()
}
func helper() {}'
expect $app "Unused function 'unusedInTheApp\(\)'" 'func unusedInTheApp() {}'
expect $app "Unused struct 'UnseenView'" 'struct UnseenView: View {
    var body: some View { Text("") }
}'
refuses unused

# An index that holds nothing: periphery alone passes it. Each stand-in
# exits 0 and builds nothing, and a store of an earlier build is in its place.
stand_in() {
	mkdir -p "$fixture/bin"
	printf '#!/bin/sh\nexit 0\n' > "$fixture/bin/$1"
	chmod +x "$fixture/bin/$1"
}
stand_in swift
# The check names the first module folder, in the order of their names, that
# the build wrote no index of; any module will do.
judge unused 'check_unused: Sources/[A-Za-z]+: the build wrote no index of [A-Za-z]+,' "a build of the package that writes no index"
stand_in xcodebuild
judge unused 'check_unused: App/Operand: the build wrote no index of Operand,' "a build of the app that writes no index"
# The tests left out of the build of the package.
edit scripts/check_unused.sh ' --build-tests' ''
judge unused 'check_unused: Tests/[A-Za-z]+Tests: the build wrote no index of [A-Za-z]+Tests,' "a build of the package without its tests"

# The checkout in a folder named .build, where periphery reads no file and
# finds nothing unused.
mkdir "$scratch/.build"
mv "$fixture" "$scratch/.build/fixture"
fixture="$scratch/.build/fixture"
plant unused 'check_unused: .*\.swift: periphery did not read it' $core/Planted.swift 'func unused() {}'

finish
