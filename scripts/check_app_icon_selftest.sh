#!/bin/sh
# For a scripts/check_app_icon.sh that passes an app with no icon, or with one
# that lacks a look. Each plant changes a made-up app that holds only what the
# check reads: the Info.plist and the Assets.car Xcode's own compiler makes of
# App/AppIcon.icon, as it does in the app's build.
set -eu

selftest=check_app_icon_selftest
root=$(cd "$(dirname "$0")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "${scratch:?}"' EXIT
failed=0

# compile <icon> <name>: makes the app <name>, of <icon> by that name.
compile() {
	app="$scratch/$2.app"
	mkdir "$app"
	xcrun actool "$1" --compile "$app" --app-icon "$2" --platform iphonesimulator --target-device iphone \
		--minimum-deployment-target 27.1 --output-partial-info-plist "$app/Info.plist" > "$scratch/actool" 2>&1 ||
		{ cat "$scratch/actool" >&2; exit 1; }
}

# judge <expected> <what>: expects the check to fail on the app with a line
# holding <expected>.
judge() {
	if "$root/scripts/check_app_icon.sh" "$app" > "$scratch/log" 2>&1; then
		echo "$selftest: the icon check passed $2" >&2
		failed=1
	elif grep -Fq -- "$1" "$scratch/log"; then
		echo "the icon check refuses $2"
	else
		echo "$selftest: the icon check failed on $2 without a line holding: $1" >&2
		cat "$scratch/log" >&2
		failed=1
	fi
}

cp -R "$root/App/AppIcon.icon" "$scratch/Other.icon"
compile "$scratch/Other.icon" Other
judge "Info.plist names Other as the app's icon" "an app whose icon has another name"
judge "Assets.car holds no dark look of AppIcon" "an app whose Assets.car holds another icon"
compile "$root/App/AppIcon.icon" AppIcon
if "$root/scripts/check_app_icon.sh" "$app" > "$scratch/log" 2>&1; then
	echo "the icon check passes an app with the icon"
else
	echo "$selftest: the icon check refused an app with the icon:" >&2
	cat "$scratch/log" >&2
	failed=1
fi
cp "$app/Info.plist" "$scratch/Info.plist"
plutil -remove CFBundleIcons "$app/Info.plist"
judge "Info.plist names nothing" "an app that names no icon"
cp "$scratch/Info.plist" "$app/Info.plist"
mv "$app/Assets.car" "$scratch/"
judge "Assets.car holds no light look of AppIcon" "an app with no Assets.car"
exit "$failed"
