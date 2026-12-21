#!/bin/sh
# For a `make check-boundaries` that passes an import the module table does
# not allow, a second Swift file in the app target, code outside the table or
# a file it does not read, or that leaves out a folder that is not there; or
# a `make enforce` that does not run it or stops at the first check that
# fails. Each plant changes the fixture scripts/selftest_fixture.sh builds.
# The plants are Swift's literal text.
# shellcheck disable=SC2016
set -eu

selftest=check_boundaries_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

dir=Sources/ExpressionCore
c='check_boundaries: '

# Each form of import declaration, read as an import of the module it names.
row=': ExpressionCore imports SwiftUI, which its row does not allow \(it allows Foundation\)'
expect $dir/Plain.swift ":1$row" 'import SwiftUI'
expect $dir/Testable.swift ":1$row" '@testable import SwiftUI'
expect $dir/Preconcurrency.swift ":1$row" '@preconcurrency import SwiftUI'
expect $dir/Implementation.swift ":1$row" '@_implementationOnly import SwiftUI'
expect $dir/Public.swift ":1$row" 'public import SwiftUI'
expect $dir/Package.swift ":1$row" 'package import SwiftUI'
expect $dir/Internal.swift ":1$row" 'internal import SwiftUI'
expect $dir/Private.swift ":1$row" '@testable private import SwiftUI'
expect $dir/Kind.swift ":1$row" 'import struct SwiftUI.Color'
expect $dir/Path.swift ":1$row" 'import SwiftUI.View'
expect $dir/Backticks.swift ":1$row" 'import `SwiftUI`'
expect $dir/NextLine.swift ":2$row" '@preconcurrency
import SwiftUI'
expect $dir/Condition.swift ":4: ExpressionCore imports AppKit" '#if canImport(UIKit)
import Foundation
#else
import AppKit
#endif'
for module in Python PythonKit; do
	expect "$dir/$module.swift" ":1: ExpressionCore imports $module, which only SymPyEngine may import" "import $module"
done
for module in FoundationModels CoreML; do
	expect "$dir/$module.swift" ":1: ExpressionCore imports $module, which only Intelligence may import" "import $module"
done
expect Tests/ExpressionCoreTests/Planted.swift ': ExpressionCoreTests imports SwiftUI, which its row does not allow \(it allows ExpressionCore, Foundation, TestSupport, Testing\)' 'import SwiftUI'
expect App/Operand/OperandApp.swift ':11: the app target imports UIKit, which its row does not allow' 'import UIKit'
# Test support is imported by a test target and by nothing that ships.
expect Sources/Operations/Planted.swift ':1: Operations imports TestSupport, which its row does not allow' 'import TestSupport'
expect App/Operand/OperandApp.swift ':12: the app target imports TestSupport, which its row does not allow' 'import TestSupport'
expect Tests/TestSupport/Planted.swift ':1: TestSupport imports SwiftUI, which its row does not allow' 'import SwiftUI'
# The fixture writer is a program: nothing imports it, and it imports only its row.
expect Tests/OperationsTests/Planted.swift ':1: OperationsTests imports FixtureWriter, which its row does not allow' 'import FixtureWriter'
expect Tests/FixtureWriter/Planted.swift ':1: FixtureWriter imports EngineInterface, which its row does not allow' 'import EngineInterface'

# Files outside the table, and files that are not Swift in a target's folder.
expect App/Planted.swift ': in no module' 'let planted = 0'
expect Planted.swift ': in no module' 'let planted = 0'
expect scripts/Planted.swift ': in no module' 'let planted = 0'
expect Trials/Planted.swift ': in no module' 'let planted = 0'
expect App/Trial/Planted.swift ': in no module' 'let planted = 0'
for file in $dir/planted.cxx $dir/planted.h $dir/planted.metal Tests/ExpressionCoreTests/planted.c App/Operand/planted.m; do
	expect "$file" ': not Swift' 'void planted(void) {}'
done
# A data file is allowed by its path alone, not by its kind or its folder.
expect Sources/Editor/Resources/Planted.otf ': not Swift' 'planted'
expect $dir/OFL.txt ': not Swift' 'planted'
refuses check-boundaries

# The folders against the table, both ways, and the app's one file.
expect Sources/Planted/Planted.swift ': in no module' 'let planted = 0'
expect Tests/PlantedTests/Planted.swift ': in no module' 'let planted = 0'
refuses check-boundaries
plant check-boundaries "${c}Sources/Planted: no row in the table" Sources/Planted/Planted.swift 'let planted = 0'
plant check-boundaries "${c}Tests/PlantedTests: no row in the table" Tests/PlantedTests/Planted.swift 'let planted = 0'
plant check-boundaries "${c}the app target, App/Operand, holds 2 Swift files" App/Operand/Planted.swift 'let planted = 0'
table='^    \("ExpressionCore", "Sources/ExpressionCore", \["Foundation"\]\),$'
edit scripts/check_boundaries.sh "$table" '    ("ExpressionCore", "Sources/ExpressionCore", ["Foundation", "FoundationModels"]),'
judge check-boundaries "${c}the row for ExpressionCore allows FoundationModels, which only Intelligence" "a row that allows a model framework"
edit scripts/check_boundaries.sh "$table" '    ("ExpressionCore", "Sources/ExpressionCore", ["Foundation", "TestSupport"]),'
judge check-boundaries "${c}the row for ExpressionCore allows TestSupport, which only a test target may import" "a row that allows test support"
edit scripts/check_boundaries.sh "$table" '\g<0>\n    ("Worksheet", "Sources/Worksheet", ["ExpressionCore"]),'
judge check-boundaries "${c}the table names Sources/Worksheet for Worksheet, which does not exist" "a row with no folder"

passes check-boundaries "test support imported by a test target" Tests/ExpressionCoreTests/Planted.swift 'import TestSupport'

# The engine trial is outside the table, and only while it is there.
passes check-boundaries "reserved and disallowed imports in the engine trial" Trial/Planted/Planted.swift 'import Python
import CoreML
import UIKit'
rm -r "$fixture/Trial"
judge check-boundaries "${c}the table leaves out Trial, and git lists no file under it" "an exclusion with no folder"

# Empty and missing input.
rm "$fixture/App/Operand/OperandApp.swift"
judge check-boundaries "${c}the app target, App/Operand, holds 0 Swift files" "an app target with no Swift file"
rm "$fixture/$dir/Fixture.swift"
judge check-boundaries "${c}Sources/ExpressionCore holds no Swift file" "a module with no Swift file"
rm "$fixture/Tests/ExpressionCoreTests/Fixture.swift"
judge check-boundaries "${c}Tests/ExpressionCoreTests holds no Swift file" "a test folder with no Swift file"
rm -r "$fixture/Sources"
judge check-boundaries "${c}the table names Sources/ExpressionCore for ExpressionCore, which does not exist" "no Sources folder"
find "$fixture" -name '*.swift' ! -path "$fixture/Package.swift" ! -path "$fixture/.build/*" -exec rm {} +
judge check-boundaries "${c}git lists no Swift file" "no Swift file at all"

# A refusal of the reader is this check's own failure when it is run alone.
expect $dir/Comment.swift ':1: a block comment that does not end' '/* planted'
expect $dir/Statements.swift ':1: cannot read the import' 'import Foundation; import SwiftUI'
refuses check-boundaries

passes check-boundaries "canImport and imports in comments and strings" $dir/Planted.swift '// import UIKit
let planted = "import UIKit"
#if canImport(UIKit)
#endif'

# Through make enforce: this check runs, and runs after one that fails.
plant enforce "${c}$dir/Planted\.swift:1: ExpressionCore imports SwiftUI" $dir/Planted.swift 'import SwiftUI'
expect $dir/Comment.swift ':1: a block comment that does not end' '/* planted'
expect $dir/Planted.swift ":1: ExpressionCore imports SwiftUI" 'import SwiftUI'
refuses enforce

finish
