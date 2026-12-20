#!/bin/sh
# For a release whose app carries another version. release-please holds the
# last version released in .release-please-manifest.json and rewrites the line
# of Config/Version.xcconfig that carries its marker; with the marker gone it
# rewrites nothing and says nothing. So the file must set MARKETING_VERSION
# once, with the marker after it, to the version the manifest holds. That
# release-please-config.json names the file is held too, and that it sets
# ignore-pull-request-overrides: without it, a BEGIN_COMMIT_OVERRIDE section
# in a merged pull request's body, which its author can edit after the merge,
# replaces the commit's message in the changelog and the next version.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
exec xcrun python3 -I - "$root" <<'PY'
import json
import os
import re
import sys

root = sys.argv[1]
FILE = "Config/Version.xcconfig"


def read(path):
    try:
        with open(os.path.join(root, path), encoding="utf-8") as handle:
            return handle.read()
    except (OSError, UnicodeDecodeError) as error:
        sys.exit("check_version: cannot read %s: %s" % (path, error))


try:
    version = json.loads(read(".release-please-manifest.json"))["."]
    config = json.loads(read("release-please-config.json"))
    files = config["packages"]["."]["extra-files"]
except (ValueError, KeyError, TypeError) as error:
    sys.exit("check_version: cannot read the version or the files release-please rewrites: %r" % error)
if config.get("ignore-pull-request-overrides") is not True:
    sys.exit("check_version: release-please-config.json does not set ignore-pull-request-overrides to true")
if FILE not in files:
    sys.exit("check_version: release-please-config.json does not name %s, so a release leaves it" % FILE)
lines = re.findall(r"^\s*MARKETING_VERSION\b.*$", read(FILE), re.M)
if lines != ["MARKETING_VERSION = %s // x-release-please-version" % version]:
    sys.exit("check_version: %s sets %s, not once `MARKETING_VERSION = %s // x-release-please-version`"
             % (FILE, lines or "no MARKETING_VERSION", version))
print("check_version: the app's version is %s, the last release-please holds" % version)
PY
