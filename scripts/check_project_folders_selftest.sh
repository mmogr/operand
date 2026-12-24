#!/bin/sh
# For a `make check-folders` that passes a file Xcode does not compile, or that
# refuses one the spec excludes. Each plant changes
# the fixture scripts/selftest_fixture.sh builds.
set -eu

selftest=check_project_folders_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

c='check_project_folders: '
copied=': Xcode does not compile it, and copies it into the bundle'

expect App/Operand/README.md "$copied" planted
expect App/Operand/swift "$copied" planted
expect SymPyEngine/Sources/planted.py "$copied" planted
expect SymPyEngine/CPython/planted.json "$copied" '{}'
expect Tests/SymPyEngineTests/Planted.swift.orig "$copied" planted
expect Tests/TouchTests/planted/planted.txt "$copied" planted
refuses check-folders

passes check-folders "a header in a folder" SymPyEngine/Sources/planted.h '// planted'
passes check-folders "a README outside every folder a project names" SymPyEngine/README.md planted

# One the spec excludes is neither built nor copied, in its own folder alone.
excludes='^(      - path: Operand\n        type: syncedFolder)$'
edit App/project.yml "$excludes" '\1\n        excludes: [README.md]'
echo planted > "$fixture/App/Operand/README.md"
make -C "$fixture" -s project > /dev/null
if make -C "$fixture" -s check-folders check-project > "$scratch/log" 2>&1; then
	echo "make check-folders passes a README the spec excludes"
else
	echo "$selftest: make check-folders failed on a README the spec excludes:" >&2
	cat "$scratch/log" >&2
	failed=1
fi
echo planted > "$fixture/Tests/TouchTests/README.md"
judge check-folders "${c}Tests/TouchTests/README\.md$copied" "a README excluded in another folder"

git -C "$fixture" rm -rq --cached App/Operand
rm -r "$fixture/App/Operand"
judge check-folders "${c}App/Operand: App/Operand\.xcodeproj/project\.pbxproj names it, and git lists no file in it" "a named folder with no file"
rm -r "$fixture/App/Operand.xcodeproj"
judge check-folders "${c}no project names a folder" "no project that names a folder"

# Through make enforce: this check runs, and runs after another that fails.
expect App/Operand/README.md "$copied" planted
expect Sources/ExpressionCore/Import.swift ':1: ExpressionCore imports SwiftUI' 'import SwiftUI'
refuses enforce

finish
