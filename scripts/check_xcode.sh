#!/bin/sh
# For a build made with an Xcode other than the one ADR 0007 pins. The
# version is read from .xcode-version. The build is held here, because a
# version names one Xcode only together with its build: a runner image can
# put a patch release at the path named for the version.
set -eu

build=27A9275

root=$(cd "$(dirname "$0")/.." && pwd)
version=$(tr -d '[:space:]' < "$root/.xcode-version")
if [ -z "$version" ]; then
	echo "check_xcode: .xcode-version is empty, so there is no version to check" >&2
	exit 1
fi

reading=$(xcodebuild -version)
read_version=$(printf '%s\n' "$reading" | sed -n 's/^Xcode //p')
read_build=$(printf '%s\n' "$reading" | sed -n 's/^Build version //p')
if [ "$read_version" != "$version" ] || [ "$read_build" != "$build" ]; then
	echo "check_xcode: the selected Xcode reads version ${read_version:-none}, build ${read_build:-none}" >&2
	echo "check_xcode: .xcode-version names version $version, and this script names build $build" >&2
	exit 1
fi
printf '%s\n' "$reading"
