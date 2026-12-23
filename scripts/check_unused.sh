#!/bin/sh
# For Swift nothing uses: a declaration under Sources, Tests, App/Operand or
# SymPyEngine/Sources that is never used, and an import of a module of the package that its file
# does not need. periphery
# reports them from the index a compiler writes while it builds, with
# .periphery.yml's settings.
#
# An index holds what was compiled when it was written. So this builds the
# package with its tests, and the app with SymPyEngine and both its test
# targets for the simulator, into .build/unused, emptied first, and scans those two stores
# and no other. periphery finds no unused code in an empty store, so each
# folder of Sources and Tests, App/Operand, and SymPyEngine/Sources, that
# holds a Swift file must have a unit in the index that names an object file
# of its target, or the check fails before it scans. SymPyEngine's tests and
# the tests of touch are the app project's, not the package's.
#
# A declaration that only a test uses counts as used, through `@testable
# import` too: a module is built and tested before the app calls it. So does a
# property of an Encodable type, which the compiler's encoder reads. The engine trial, the folder Trial, is not
# built here and not scanned. periphery is run from $TOOLS_DIR, .build/tools
# unless set.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
tools=${TOOLS_DIR:-.build/tools}
out=.build/unused
package=$out/package/debug/index/store
app=$out/app/Index.noindex/DataStore

# indexed <store> <target> <folder>: fails if <folder> holds a Swift file git
# lists and <store> has no unit that names an object file of <target>.
indexed() {
	[ -n "$(git ls-files --cached --others --exclude-standard -- "$3/*.swift")" ] || return 0
	grep -arqE "/$2(-[a-z])?\.build/Objects-normal/[^/]+/[^/]+\.o" "$1/v5/units" 2> /dev/null ||
		{ echo "check_unused: $3: the build wrote no index of $2, so there is nothing to scan" >&2; exit 1; }
}

rm -rf "$out"
swift build --quiet --build-tests --enable-index-store --scratch-path "$out/package"
for folder in Sources/* Tests/*; do
	[ "$folder" = Tests/SymPyEngineTests ] || [ "$folder" = Tests/TouchTests ] || indexed "$package" "$(basename "$folder")" "$folder"
done
xcodebuild build-for-testing -project App/Operand.xcodeproj -scheme Operand -configuration Debug \
	-destination 'generic/platform=iOS Simulator' -derivedDataPath "$out/app" -quiet COMPILER_INDEX_STORE_ENABLE=YES
indexed "$app" Operand App/Operand
indexed "$app" SymPyEngine SymPyEngine/Sources
indexed "$app" SymPyEngineTests Tests/SymPyEngineTests
indexed "$app" TouchTests Tests/TouchTests
"$tools/bin/periphery" scan --strict --quiet --index-store-path "$package" "$app"
