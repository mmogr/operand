#!/bin/sh
# Runs scripts/select_xcode.sh against a made-up Applications folder, and
# fails unless it writes DEVELOPER_DIR for the Xcode .xcode-version names,
# and fails when that Xcode is missing or the job has no GITHUB_ENV.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
version=$(tr -d '[:space:]' < "$root/.xcode-version")
failed=0

mkdir -p "$scratch/apps/Xcode_$version.app/Contents/Developer" "$scratch/other/Xcode_0.0.app"
: > "$scratch/env"
if APPLICATIONS="$scratch/apps" GITHUB_ENV="$scratch/env" "$root/scripts/select_xcode.sh" > /dev/null 2>&1 &&
	[ "$(cat "$scratch/env")" = "DEVELOPER_DIR=$scratch/apps/Xcode_$version.app/Contents/Developer" ]; then
	echo "select_xcode: selects Xcode_$version.app"
else
	echo "select_xcode_selftest: DEVELOPER_DIR was not written for Xcode_$version.app: $(cat "$scratch/env")" >&2
	failed=1
fi

: > "$scratch/env"
if APPLICATIONS="$scratch/other" GITHUB_ENV="$scratch/env" "$root/scripts/select_xcode.sh" > /dev/null 2>&1; then
	echo "select_xcode_selftest: passed with no Xcode_$version.app" >&2
	failed=1
elif [ -s "$scratch/env" ]; then
	echo "select_xcode_selftest: wrote $(cat "$scratch/env") with no Xcode_$version.app" >&2
	failed=1
else
	echo "select_xcode: fails with no Xcode_$version.app"
fi

# The version comes from .xcode-version: a copy of the script in a made-up
# root that names another version selects that one.
mkdir -p "$scratch/root/scripts" "$scratch/apps/Xcode_99.9.app/Contents/Developer"
cp "$root/scripts/select_xcode.sh" "$scratch/root/scripts/"
echo 99.9 > "$scratch/root/.xcode-version"
: > "$scratch/env"
if APPLICATIONS="$scratch/apps" GITHUB_ENV="$scratch/env" "$scratch/root/scripts/select_xcode.sh" > /dev/null 2>&1 &&
	[ "$(cat "$scratch/env")" = "DEVELOPER_DIR=$scratch/apps/Xcode_99.9.app/Contents/Developer" ]; then
	echo "select_xcode: reads the version from .xcode-version"
else
	echo "select_xcode_selftest: .xcode-version naming 99.9 did not select Xcode_99.9.app: $(cat "$scratch/env")" >&2
	failed=1
fi

if (unset GITHUB_ENV; APPLICATIONS="$scratch/apps" "$root/scripts/select_xcode.sh") > /dev/null 2>&1; then
	echo "select_xcode_selftest: passed with no GITHUB_ENV" >&2
	failed=1
else
	echo "select_xcode: fails with no GITHUB_ENV"
fi

exit "$failed"
