#!/bin/sh
# For a `make check-icon` that passes an App/AppIcon.icon that is not what
# `make icon` writes, or a writer that fails or writes nothing; or a `make
# enforce` that does not run it. The fixture scripts/selftest_fixture.sh
# builds holds no Swift that draws the icon, so each plant puts a swift of its
# own first on PATH, which writes to the folder it is given last: the
# committed icon, as the drawing would, or another picture, as a changed
# drawing would.
# shellcheck disable=SC2016
set -eu

selftest=check_icon_is_current_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

c='check_icon_is_current: '
icon=App/AppIcon.icon
differs=': differs from what make icon writes'
# The icon as the tree holds it, kept aside before any plant.
cp -R "$fixture/$icon" "$scratch/drawn"
writes_the_icon="#!/bin/sh
for out; do :; done
mkdir -p \"\$out\"
cp -R '$scratch/drawn/.' \"\$out\""
writes_another_picture="$writes_the_icon
printf planted > \"\$out/Assets/over.png\""

# stand_in <script>: puts <script> first on PATH as swift, until the next
# reset of the fixture.
stand_in() {
	mkdir -p "$fixture/bin"
	printf '%s\n' "$1" > "$fixture/bin/swift"
	chmod +x "$fixture/bin/swift"
}

stand_in "$writes_the_icon"
passes check-icon "an icon that is what the writer writes" bin/swift ''

# The icon changed by hand, in its description and in a picture.
printf '\n' >> "$fixture/$icon/icon.json"
stand_in "$writes_the_icon"
judge check-icon "${c}$icon/icon.json$differs" "the icon's description changed by hand"
printf planted > "$fixture/$icon/Assets/under.png"
stand_in "$writes_the_icon"
judge check-icon "${c}$icon/Assets/under.png$differs" "a picture of the icon changed by hand"
printf planted > "$fixture/$icon/Assets/planted.png"
stand_in "$writes_the_icon"
judge check-icon "${c}$icon/Assets/planted.png: make icon does not write it" "a picture the writer does not write"
rm "${fixture:?}/${icon:?}/Assets/shadow.png"
stand_in "$writes_the_icon"
judge check-icon "${c}$icon/Assets/shadow.png: is not in the tree" "a picture left out"

# The drawing changed without `make icon`.
stand_in "$writes_another_picture"
judge check-icon "${c}$icon/Assets/over.png$differs" "a drawing that gives another picture"

# A writer that fails or writes nothing, and no icon at all.
stand_in '#!/bin/sh
exit 1'
judge check-icon "${c}make icon failed" "a writer that fails"
stand_in '#!/bin/sh
exit 0'
judge check-icon "${c}$icon/icon.json: make icon does not write it" "a writer that writes nothing"
rm -r "${fixture:?}/${icon:?}"
stand_in "$writes_the_icon"
judge check-icon "${c}$icon is not in the tree" "no icon"

# Through make enforce: this check runs, and runs after one that fails.
expect Sources/ExpressionCore/Comment.swift ':1: a block comment that does not end' '/* planted'
expect $icon/icon.json "$differs" 'planted'
stand_in "$writes_the_icon"
refuses enforce

finish
