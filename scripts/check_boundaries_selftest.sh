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
for module in CPython Python PythonKit; do
	expect "$dir/$module.swift" ":1: ExpressionCore imports $module, which only SymPyEngine may import" "import $module"
done
for module in FoundationModels CoreML; do
	expect "$dir/$module.swift" ":1: ExpressionCore imports $module, which only Intelligence may import" "import $module"
done
expect Tests/ExpressionCoreTests/Planted.swift ': ExpressionCoreTests imports SwiftUI, which its row does not allow \(it allows ExpressionCore, Foundation, TestSupport, Testing\)' 'import SwiftUI'
expect App/Operand/OperandApp.swift ':11: the app target imports UIKit, which its row does not allow' 'import UIKit'
# A row that allows several modules refuses every other.
expect Sources/Graph/Planted.swift ':1: Graph imports Worksheet, which its row does not allow \(it allows EngineInterface, ExpressionCore, Intervals, Observation, Plotting, SwiftUI, os\)' 'import Worksheet'
# The module of the signposts imports os and nothing else.
expect Sources/Intervals/Planted.swift ':1: Intervals imports Foundation, which its row does not allow \(it allows os\)' 'import Foundation'
# Test support is imported by a test target and by nothing that ships.
expect Sources/Operations/Planted.swift ':1: Operations imports TestSupport, which its row does not allow' 'import TestSupport'
expect App/Operand/OperandApp.swift ':12: the app target imports TestSupport, which its row does not allow' 'import TestSupport'
expect Tests/TestSupport/Planted.swift ':1: TestSupport imports SwiftUI, which its row does not allow' 'import SwiftUI'
# The fixture writer is a program: nothing imports it, and it imports only its row.
expect Tests/OperationsTests/Planted.swift ':1: OperationsTests imports FixtureWriter, which its row does not allow' 'import FixtureWriter'
expect Tests/FixtureWriter/Planted.swift ':1: FixtureWriter imports EngineInterface, which its row does not allow' 'import EngineInterface'
expect Tests/IconWriter/Planted.swift ':1: IconWriter imports SwiftUI, which its row does not allow' 'import SwiftUI'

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

# SymPyEngine, its tests, and its folder.
expect SymPyEngine/Sources/Planted.swift ':1: SymPyEngine imports SwiftUI, which its row does not allow' 'import SwiftUI'
expect Tests/TouchTests/Planted.swift ':1: TouchTests imports AppUI, which its row does not allow \(it allows XCTest\)' 'import AppUI'
expect Tests/SymPyEngineTests/Planted.swift ':1: SymPyEngineTests imports SwiftUI, which its row does not allow' 'import SwiftUI'
expect SymPyEngine/Notices/Planted.swift ': in no module' 'let planted = 0'
# SymPyEngine's C: only the files NATIVE names, each including only what it
# lists, and Python.h from shim.h alone.
expect SymPyEngine/CPython/planted.c ": not Swift, and not a C file that NATIVE names" 'void planted(void) {}'
expect SymPyEngine/CPython/interrupt.c ':[0-9]+: includes Python/Python.h, which NATIVE does not allow' '#include <Python/Python.h>'
expect SymPyEngine/Sources/planted.h ': not Swift' '#include <Python/Python.h>'
expect SymPyEngine/Planted/planted.txt ': SymPyEngine holds Sources, CPython and Notices, and nothing else' 'planted'
refuses check-boundaries
expect SymPyEngine/CPython/shim.h ':[0-9]+: an include this check does not read' '#include PLANTED'
expect SymPyEngine/CPython/module.modulemap ': a module map other than the one of shim.h, linking Python' 'module Planted { link "planted" }'
refuses check-boundaries
# Every C file in the repository, outside Trial, read once its comments are
# taken out; and nothing of SymPyEngine's runs Python given as text.
expect scripts/planted.c ": not Swift, and not a C file that NATIVE names" '#include <Python/Python.h>'
expect docs/planted.h ": not Swift, and not a C file that NATIVE names" '#include <Python/Python.h>'
expect scripts/engine_python.c ':[0-9]+: includes Python/abstract.h, which NATIVE does not allow' '#include <Python/abstract.h>'
expect SymPyEngine/CPython/interrupt.c ':[0-9]+: includes Python/Python.h' '/* a comment */ #include <Python/Python.h>'
expect SymPyEngine/CPython/shim.h ':[0-9]+: PyRun_SimpleString runs Python given as text' 'int planted(void) { return PyRun_SimpleString("1"); }'
expect SymPyEngine/Sources/Planted.swift ':[0-9]+: Py_CompileString runs Python given as text' 'let planted = Py_CompileString'
refuses check-boundaries
edit SymPyEngine/CPython/module.modulemap '^    link framework "Python"\n' ''
judge check-boundaries "${c}SymPyEngine/CPython/module\\.modulemap: a module map other than" "a module map that does not link Python"
passes check-boundaries "an include and a call in comments" SymPyEngine/CPython/interrupt.c '// #include <Python/Python.h>
/* #include <Python/Python.h>
   PyRun_SimpleString("1"); */'
passes check-boundaries "the name in a Swift comment" SymPyEngine/Sources/Planted.swift '// PyRun_SimpleString'
passes check-boundaries "a notice in SymPyEngine's Notices" SymPyEngine/Notices/planted.txt 'planted'
passes check-boundaries "the app importing SymPyEngine" App/Operand/OperandApp.swift 'import SymPyEngine'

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
edit scripts/check_boundaries.sh "$table" '    ("ExpressionCore", "Sources/ExpressionCore", ["Foundation", "CPython"]),'
judge check-boundaries "${c}the row for ExpressionCore allows CPython, which only SymPyEngine" "a row that allows the CPython API"
edit scripts/check_boundaries.sh "$table" '    ("ExpressionCore", "Sources/ExpressionCore", ["Foundation", "TestSupport"]),'
judge check-boundaries "${c}the row for ExpressionCore allows TestSupport, which only a test target may import" "a row that allows test support"
edit scripts/check_boundaries.sh "$table" '\g<0>\n    ("Intelligence", "Sources/Intelligence", ["ExpressionCore"]),'
judge check-boundaries "${c}the table names Sources/Intelligence for Intelligence, which does not exist" "a row with no folder"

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
