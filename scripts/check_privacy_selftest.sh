#!/bin/sh
# For a `make check-privacy` that passes a manifest that says data is collected
# or tracked, or one Apple would not take. Each plant changes the fixture
# scripts/selftest_fixture.sh builds.
set -eu

selftest=check_privacy_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

app=$fixture/App/PrivacyInfo.xcprivacy
python=$fixture/App/Python.xcprivacy
c='privacy: App/PrivacyInfo.xcprivacy '
p='privacy: App/Python.xcprivacy '

plutil -insert NSPrivacyCollectedDataTypes.0 -json '{"NSPrivacyCollectedDataType": "NSPrivacyCollectedDataTypeCoarseLocation"}' "$app"
judge check-privacy "${c}says data is collected: NSPrivacyCollectedDataTypeCoarseLocation" "a manifest that gains a kind of data collected"
plutil -replace NSPrivacyTracking -bool true "$app"
judge check-privacy "${c}says that data is used to track" "a manifest that says the app tracks"
plutil -insert NSPrivacyTrackingDomains.0 -string planted.invalid "$python"
judge check-privacy "${p}names a domain that tracks: planted.invalid" "a domain that tracks"
plutil -remove NSPrivacyTracking "$app"
judge check-privacy "${c}lacks NSPrivacyTracking" "a manifest with nothing said of tracking"
plutil -insert Planted -bool true "$app"
judge check-privacy "${c}has a key Apple does not list, Planted" "a key Apple does not list"
plutil -replace NSPrivacyAccessedAPITypes.0.NSPrivacyAccessedAPITypeReasons.0 -string 35F9.1 "$python"
judge check-privacy "${p}gives 35F9.1 for FileTimestamp, which Apple does not list for it" "a reason of another API"
plutil -replace NSPrivacyAccessedAPITypes.0.NSPrivacyAccessedAPITypeReasons -json '[]' "$python"
judge check-privacy "${p}gives no reason for FileTimestamp" "an API with no reason"
plutil -replace NSPrivacyAccessedAPITypes.0.NSPrivacyAccessedAPIType -string Planted "$python"
judge check-privacy "${p}has a category Apple does not list: Planted" "a category Apple does not list"
printf 'planted\n' > "$app"
judge check-privacy "${c}cannot be read as a property list" "a manifest that is not a property list"
git -C "$fixture" rm -q --cached App/PrivacyInfo.xcprivacy App/Python.xcprivacy
rm "$app" "$python"
judge check-privacy "privacy: git lists no manifest" "no manifest"

finish
