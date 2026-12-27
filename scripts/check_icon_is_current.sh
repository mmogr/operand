#!/bin/sh
# For an App/AppIcon.icon that is not what `make icon` draws: the drawing in
# Tests/IconWriter changed without `make icon`, or the icon changed by hand,
# as by saving it from Icon Composer.
#
# It runs the package's IconWriter, as `make icon` does, twice in a scratch
# folder: over a copy of the icon, which must come out byte for byte as it
# went in, so `make icon` leaves the tree as it is; and into an empty one,
# which must come to hold the same files, so nothing else is in the icon.
#
# The writer leaves a picture alone where it holds the pixels drawn, so the
# pictures are compared by their pixels, each of them exactly, and icon.json
# by its bytes. How a PNG packs its pixels is macOS's to choose, and another
# version of it may choose otherwise. The pixels are not: the writer works
# each out with arithmetic whose result IEEE 754 fixes, and strokes no path.
# So a picture packed another way, with its pixels unchanged, passes.
#
# The tree is only read, but for the build under .build. A writer that fails
# fails the check. swift is the one on PATH.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
c='check_icon_is_current: '
icon=App/AppIcon.icon
scratch=$(mktemp -d)
trap 'rm -rf "${scratch:?}"' EXIT
mkdir "$scratch/copy" "$scratch/new"

(cd "$root" && git ls-files --cached --others --exclude-standard -- "$icon") | sort | while read -r file; do
	[ ! -f "$root/$file" ] || echo "${file#"$icon"/}"
done > "$scratch/held"
if [ ! -s "$scratch/held" ]; then
	echo "${c}$icon is not in the tree, and make icon writes it" >&2
	exit 1
fi
while read -r file; do
	mkdir -p "$(dirname "$scratch/copy/$file")"
	cp "$root/$icon/$file" "$scratch/copy/$file"
done < "$scratch/held"
for folder in copy new; do
	if ! swift run --package-path "$root" -q -c release IconWriter "$scratch/$folder" > "$scratch/log" 2>&1; then
		cat "$scratch/log" >&2
		echo "${c}make icon failed, so $icon was not compared" >&2
		exit 1
	fi
done
(cd "$scratch/new" && find . -type f) | sed 's|^\./||' | sort > "$scratch/written"

status=0
while read -r file; do
	if ! grep -Fxq -- "$file" "$scratch/written"; then
		echo "${c}$icon/$file: make icon does not write it" >&2
		status=1
	elif ! cmp -s "$root/$icon/$file" "$scratch/copy/$file"; then
		echo "${c}$icon/$file: differs from what make icon writes; run make icon" >&2
		status=1
	fi
done < "$scratch/held"
while read -r file; do
	if ! grep -Fxq -- "$file" "$scratch/held"; then
		echo "${c}$icon/$file: is not in the tree, and make icon writes it" >&2
		status=1
	fi
done < "$scratch/written"
[ "$status" = 0 ] && echo "${c}$icon is what make icon writes"
exit "$status"
