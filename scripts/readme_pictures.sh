#!/bin/sh
# Takes the pictures README.md shows, docs/pictures, of the app itself:
# TouchTests/ReadmePictureTests types what is in them, in a closed iPhone Duo
# simulator of its own, made here and deleted at the end, with the clock at 9:41.
# No other run has those tests, as `make test-ui` is near its limit of time on
# GitHub's machine, so what they type is worked out again only by this.
set -eu

cd "$(dirname "$0")/.."
results=.build/readme-pictures.xcresult
scratch=$(mktemp -d)
device=$(xcrun simctl create "Operand README" "iPhone Duo")
trap 'xcrun simctl shutdown "$device" 2> /dev/null || true; xcrun simctl delete "$device"; rm -rf "$scratch"' EXIT
trap 'exit 143' INT TERM HUP
xcrun simctl bootstatus "$device" -b > /dev/null
xcrun simctl status_bar "$device" override --time 9:41

rm -rf "$results"
xcodebuild test -project App/Operand.xcodeproj -scheme Operand -derivedDataPath .build/xcode-test \
	-destination "platform=iOS Simulator,id=$device" -only-testing:TouchTests/ReadmePictureTests \
	-resultBundlePath "$results" -collect-test-diagnostics never -quiet
xcrun xcresulttool export attachments --path "$results" --output-path "$scratch" > /dev/null
mkdir -p docs/pictures
xcrun python3 -I - "$scratch" <<'PY'
import json
import os
import subprocess
import sys

folder, taken = sys.argv[1], []
with open(os.path.join(folder, "manifest.json"), encoding="utf-8") as handle:
    tests = json.load(handle)
for one in (one for test in tests for one in test["attachments"]):
    name = one["suggestedHumanReadableName"].split("_")[0]
    if name.startswith("readme "):
        picture = "docs/pictures/%s.png" % name[len("readme "):]
        subprocess.run(["sips", "-Z", "1000", os.path.join(folder, one["exportedFileName"]), "--out", picture],
                       check=True, stdout=subprocess.DEVNULL)
        taken.append(picture)
if len(taken) != 3:
    sys.exit("readme_pictures: %d pictures were taken, and README.md shows 3" % len(taken))
print("readme_pictures: took " + ", ".join(sorted(taken)))
PY
