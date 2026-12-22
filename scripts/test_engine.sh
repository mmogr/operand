#!/bin/sh
# Runs SymPyEngine's tests, the engine's contract against SymPy in the
# embedded CPython, in the app on an iOS simulator: an iPhone of the newest
# runtime installed. The app's build phase copies in what `make app-engine`
# installed, and fails on a bundle scripts/check_engine_bundle.sh refuses.
set -eu

device=$(xcrun simctl list devices available -j | xcrun python3 -I -c '
import json, sys
found = json.load(sys.stdin)["devices"]
print(next((one["udid"] for runtime in sorted(found, reverse=True) if ".iOS-" in runtime
            for one in found[runtime] if one["name"].startswith("iPhone")), ""))')
[ -n "$device" ] || { echo "test_engine: no iPhone simulator is installed, and the engine's tests run in one" >&2; exit 1; }
exec xcodebuild test -project App/Operand.xcodeproj -scheme Operand -destination "platform=iOS Simulator,id=$device" \
	-derivedDataPath .build/xcode -quiet
