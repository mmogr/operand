#!/bin/sh
# For a scripts/check_app_device_family.sh that passes an app for iPad too,
# for iPad alone, for no device, or with no word of what it is for. Each plant
# is a made-up app that holds only what the check reads, an Info.plist.
set -eu

selftest=check_app_device_family_selftest
root=$(cd "$(dirname "$0")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "${scratch:?}"' EXIT
failed=0
app="$scratch/Made.app"
mkdir "$app"

# made [<families>]: makes the app's Info.plist, with the JSON <families> as
# its UIDeviceFamily if it is given.
made() {
	plutil -create binary1 "$app/Info.plist"
	[ $# = 0 ] || plutil -insert UIDeviceFamily -json "$1" "$app/Info.plist"
}

# judge <expected> <what>: expects the check to fail on the app with a line
# holding <expected>.
judge() {
	if "$root/scripts/check_app_device_family.sh" "$app" > "$scratch/log" 2>&1; then
		echo "$selftest: the check passed $2" >&2
		failed=1
	elif grep -Fq -- "$1" "$scratch/log"; then
		echo "the check of the device family refuses $2"
	else
		echo "$selftest: the check failed on $2 without a line holding: $1" >&2
		cat "$scratch/log" >&2
		failed=1
	fi
}

made '[1, 2]'
judge "UIDeviceFamily holds 1 (iPhone), 2 (iPad)" "an app for iPhone and iPad"
made '[2]'
judge "UIDeviceFamily holds 2 (iPad)" "an app for iPad alone"
made '[1, 9]'
judge "UIDeviceFamily holds 1 (iPhone), 9 (not known)" "an app for iPhone and a device with no name"
made '[]'
judge "UIDeviceFamily holds nothing" "an app for no device"
made
judge "Info.plist holds no UIDeviceFamily" "an app that does not say what it is for"
made '[1]'
if "$root/scripts/check_app_device_family.sh" "$app" > "$scratch/log" 2>&1; then
	echo "the check of the device family passes an app for iPhone alone"
else
	echo "$selftest: the check refused an app for iPhone alone:" >&2
	cat "$scratch/log" >&2
	failed=1
fi
rm "$app/Info.plist"
judge "cannot read the app's Info.plist" "an app with no Info.plist"
exit "$failed"
