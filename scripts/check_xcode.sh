#!/bin/sh
# For a build made with an Xcode other than the one ADR 0007 pins. The
# version is read from .xcode-version. The build is held here because a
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

actual=$(xcodebuild -version)
expected=$(printf 'Xcode %s\nBuild version %s' "$version" "$build")
if [ "$actual" != "$expected" ]; then
	echo "check_xcode: xcodebuild -version reads" >&2
	printf '%s\n' "$actual" | sed 's/^/  /' >&2
	echo "but ADR 0007 pins" >&2
	printf '%s\n' "$expected" | sed 's/^/  /' >&2
	exit 1
fi
printf '%s\n' "$actual"
