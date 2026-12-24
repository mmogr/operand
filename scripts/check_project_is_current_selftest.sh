#!/bin/sh
# For a `make check-project` that passes an Xcode project `make project` would
# not write, or that writes in the tree while it looks. Each plant changes a
# spec, a source folder, a project or the Makefile in the fixture
# scripts/selftest_fixture.sh builds, whose projects that script writes again
# for the fixture's own Swift files.
set -eu

selftest=check_project_is_current_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

c='check_project_is_current: '
app=App/Operand.xcodeproj
trial=Trial/EngineTrial.xcodeproj
differs='project\.pbxproj:[0-9]+: differs from what make project writes'

# A spec, or the trial's source folder, changed without `make project`.
edit App/project.yml '^(        PRODUCT_NAME:) Operand$' '\1 Planted'
judge check-project "$c$app/$differs" "a setting changed in the app's spec"
edit Trial/project.yml '^(        MARKETING_VERSION:) .*$' '\1 9.9.9'
judge check-project "$c$trial/$differs" "a setting changed in the trial's spec"
plant check-project "$c$trial/$differs" Trial/EngineTrial/Planted.swift 'let planted = 0'

# A project changed by hand: in the file that lists its targets, in another,
# at the end of one, with a file taken out, and with one added.
edit $app/project.pbxproj '^(\t\t\t\tPRODUCT_NAME =) Operand;$' '\1 Planted;'
judge check-project "$c$app/$differs" "a setting changed in the app's project"
edit $trial/xcshareddata/xcschemes/EngineTrial.xcscheme 'buildConfiguration = "Release"' 'buildConfiguration = "Debug"'
judge check-project "$c$trial/xcshareddata/xcschemes/EngineTrial\.xcscheme:[0-9]+: differs" "a configuration changed in the trial's scheme"
plant check-project "$c$app/project\.xcworkspace/contents\.xcworkspacedata:[0-9]+: differs" \
	$app/project.xcworkspace/contents.xcworkspacedata '<!-- planted -->'
rm "$fixture/$app/xcshareddata/xcschemes/Operand.xcscheme"
judge check-project "$c$app/xcshareddata/xcschemes/Operand\.xcscheme: make project writes it, and the tree does not hold it" "the app's scheme taken out"
plant check-project "$c$trial/xcshareddata/xcschemes/Planted\.xcscheme: make project does not write it" \
	$trial/xcshareddata/xcschemes/Planted.xcscheme '<Scheme/>'

# A `make project` that writes one project, or none, or fails.
edit Makefile '^\t\$\(TOOLS\)/xcodegen generate --quiet --spec Trial/project\.yml\n' ''
judge check-project "$c$trial/project\.pbxproj: make project does not write it" "the trial's project dropped from make project"
edit Makefile '^\t\$\(TOOLS\)/xcodegen .*/App/project\.yml\n' ''
edit Makefile '^\t\$\(TOOLS\)/xcodegen .* Trial/project\.yml\n' ''
rm -r "${fixture:?}/$app" "${fixture:?}/$trial"
judge check-project "${c}make project wrote no project" "no project written, and none in the tree"
edit Makefile '^export TOOLS_DIR := \.build/tools$' 'export TOOLS_DIR := planted-tools'
judge check-project 'bin/xcodegen: (No such file|not found)' "no installed xcodegen"

# The app's project names its folders and not their files: a file added to
# each, one taken out and one renamed leave what `make project` writes as it
# was.
for folder in App/Operand SymPyEngine/Sources SymPyEngine/CPython Tests/SymPyEngineTests Tests/TouchTests; do
	echo 'let planted = 0' > "$fixture/$folder/Planted.swift"
done
rm "$fixture/Tests/TouchTests/Fixture.swift"
mv "$fixture/Tests/SymPyEngineTests/Fixture.swift" "$fixture/Tests/SymPyEngineTests/Renamed.swift"
make -C "$fixture" -s project > "$scratch/log" 2>&1 || true
if git -C "$fixture" diff --quiet -- $app && make -C "$fixture" -s check-project >> "$scratch/log" 2>&1; then
	echo "make project writes the app's project as it was, with a file added to each of its folders"
else
	echo "$selftest: a file added to a folder of the app's project changed the project:" >&2
	{ cat "$scratch/log"; git -C "$fixture" diff --stat -- $app; } >&2
	failed=1
fi
reset_fixture

# A tree in a folder whose path holds a space.
mkdir "$scratch/a folder"
cp -Rc "$fixture" "$scratch/a folder/fixture" 2> /dev/null || cp -R "$fixture" "$scratch/a folder/fixture"
if make -C "$scratch/a folder/fixture" -s check-project > "$scratch/log" 2>&1; then
	echo "make check-project passes a tree in a folder whose path holds a space"
else
	echo "$selftest: make check-project failed on a tree in a folder whose path holds a space:" >&2
	cat "$scratch/log" >&2
	failed=1
fi

# A file git ignores in a project is not compared. git clean leaves it, so it
# is taken out by name.
state="$fixture/$app/xcuserdata/planted.xcuserdatad"
mkdir -p "$state"
echo planted > "$state/Planted.plist"
if make -C "$fixture" -s check-project > "$scratch/log" 2>&1; then
	echo "make check-project passes the fixture's projects, with Xcode's own state in the app's"
else
	echo "$selftest: make check-project failed on the fixture's projects, with Xcode's own state in the app's:" >&2
	cat "$scratch/log" >&2
	failed=1
fi
rm -r "${fixture:?}/$app/xcuserdata"

# On a stale project the check leaves the tree as it found it.
edit App/project.yml '^(        PRODUCT_NAME:) Operand$' '\1 Planted'
before=$(git -C "$fixture" status --porcelain --ignored; git -C "$fixture" diff)
make -C "$fixture" -s check-project > /dev/null 2>&1 || true
if [ "$(git -C "$fixture" status --porcelain --ignored; git -C "$fixture" diff)" = "$before" ]; then
	echo "make check-project leaves the tree as it found it"
else
	echo "$selftest: make check-project changed the tree:" >&2
	git -C "$fixture" status --porcelain --ignored >&2
	failed=1
fi
stale=0
reset_fixture

# Through make enforce: this check runs, and runs after another that fails.
expect $app/project.pbxproj 'differs from what make project writes' '// planted'
expect Sources/ExpressionCore/Import.swift ':1: ExpressionCore imports SwiftUI' 'import SwiftUI'
refuses enforce

finish
