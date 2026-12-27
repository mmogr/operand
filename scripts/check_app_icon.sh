#!/bin/sh
# For a built app that has no icon, or one without its dark or its tinted
# look, which Xcode builds without a word: a project that no longer names
# App/AppIcon.icon, or names it as a file to copy. Run by `make build-app` on
# the app it built.
#
# The app's Info.plist must name the icon AppIcon, and the app's Assets.car,
# as `assetutil` lists it, must hold AppIcon's layers for the light, the dark
# and the tinted looks; the system makes the clear one from the tinted. It
# does not see how a look is drawn.
set -eu

app=${1:?usage: scripts/check_app_icon.sh <app bundle>}
exec xcrun python3 -I - "$app" <<'PY'
import json
import os
import plistlib
import subprocess
import sys

app = sys.argv[1]
LOOKS = {"UIAppearanceLight": "light", "UIAppearanceDark": "dark", "ISAppearanceTintable": "tinted"}
problems = []
try:
    with open(os.path.join(app, "Info.plist"), "rb") as handle:
        info = plistlib.load(handle)
except (OSError, plistlib.InvalidFileException) as error:
    sys.exit("check_app_icon: cannot read the app's Info.plist: %s" % error)
named = info.get("CFBundleIcons", {}).get("CFBundlePrimaryIcon", {}).get("CFBundleIconName")
if named != "AppIcon":
    problems.append("Info.plist names %s as the app's icon, and not AppIcon" % (named or "nothing"))
catalogue = os.path.join(app, "Assets.car")
held = set()
if os.path.exists(catalogue):
    listed = subprocess.run(["xcrun", "assetutil", "--info", catalogue], stdout=subprocess.PIPE, check=True).stdout
    held = {entry.get("Appearance") for entry in json.loads(listed)
            if entry.get("Name") == "AppIcon" and entry.get("AssetType") == "IconImageStack"}
problems += ["Assets.car holds no %s look of AppIcon" % look for key, look in LOOKS.items() if key not in held]
for line in problems:
    print("check_app_icon: " + line, file=sys.stderr)
if problems:
    sys.exit(1)
print("check_app_icon: the app holds its icon, in the light, dark and tinted looks")
PY
