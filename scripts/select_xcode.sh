#!/bin/sh
# Selects the Xcode named in .xcode-version for the rest of a CI job, by its
# path on the runner image, so no job builds or checks with the image's
# default Xcode, which belongs to one image version. `make toolchain` then
# checks the version and build it reads. APPLICATIONS names the folder the
# Xcodes are in, /Applications unless set, so the self-test can run it.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
app="${APPLICATIONS:-/Applications}/Xcode_$(tr -d '[:space:]' < "$root/.xcode-version").app"
if [ ! -d "$app" ]; then
	echo "select_xcode: $app is not on this runner image" >&2
	exit 1
fi
echo "DEVELOPER_DIR=$app/Contents/Developer" >> "${GITHUB_ENV:?select_xcode: GITHUB_ENV is not set; this runs in a CI job}"
echo "select_xcode: $app"
