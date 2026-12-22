#!/bin/sh
# Runs SymPyEngine's tests, the engine's contract against SymPy in the
# embedded CPython, in the app on an iOS simulator: an iPhone of the newest
# runtime installed. The app's build phase copies in what `make app-engine`
# installed, and fails on a bundle scripts/check_engine_bundle.sh refuses.
# It then prints the readings the tests kept in the result bundle, each named
# reading, such as how long 1,000 points of a curve take; none is a limit.
set -eu

device=$(xcrun simctl list devices available -j | xcrun python3 -I -c '
import json, sys
found = json.load(sys.stdin)["devices"]
print(next((one["udid"] for runtime in sorted(found, reverse=True) if ".iOS-" in runtime
            for one in found[runtime] if one["name"].startswith("iPhone")), ""))')
[ -n "$device" ] || { echo "test_engine: no iPhone simulator is installed, and the engine's tests run in one" >&2; exit 1; }
results=.build/test-engine.xcresult
readings=$(mktemp -d)
trap 'rm -rf "$readings"' EXIT
rm -rf "$results"
xcodebuild test -project App/Operand.xcodeproj -scheme Operand -destination "platform=iOS Simulator,id=$device" \
	-derivedDataPath .build/xcode -resultBundlePath "$results" -quiet
xcrun xcresulttool export attachments --path "$results" --output-path "$readings" --filter 'reading*' > /dev/null
echo "Read through the engine in an iPhone simulator on this Mac:"
find "$readings" -name '*.txt' -exec cat {} + | sort
