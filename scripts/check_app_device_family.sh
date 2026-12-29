#!/bin/sh
# For a built app that is for more than iPhone, or for something else: a
# project whose TARGETED_DEVICE_FAMILY is no longer 1, which Xcode builds
# without a word. The app is for iPhone alone for now (ADR 0007's amendment
# of 2026-12-29), and one that is for iPad too is asked what this one does
# not do, such as to list all four orientations. Run by `make build-app` on
# the app it built.
#
# The app's Info.plist must hold 1, an iPhone, as its UIDeviceFamily, and
# nothing else there. It does not see whether an iPad runs the app as it runs
# an iPhone's.
set -eu

app=${1:?usage: scripts/check_app_device_family.sh <app bundle>}
exec xcrun python3 -I - "$app" <<'PY'
import os
import plistlib
import sys

NAMES = {1: "iPhone", 2: "iPad", 3: "Apple TV", 4: "Apple Watch", 6: "Mac", 7: "Apple Vision"}
try:
    with open(os.path.join(sys.argv[1], "Info.plist"), "rb") as handle:
        info = plistlib.load(handle)
except (OSError, plistlib.InvalidFileException) as error:
    sys.exit("check_app_device_family: cannot read the app's Info.plist: %s" % error)
held = info.get("UIDeviceFamily")
if held == [1]:
    print("check_app_device_family: the app is for iPhone alone")
    sys.exit(0)
if held is None:
    sys.exit("check_app_device_family: Info.plist holds no UIDeviceFamily, and the app is to be for iPhone alone")
families = held if isinstance(held, list) else [held]
said = ", ".join("%s (%s)" % (one, NAMES.get(one, "not known")) for one in families) or "nothing"
sys.exit("check_app_device_family: Info.plist's UIDeviceFamily holds %s, and the app is to be for iPhone alone, 1" % said)
PY
