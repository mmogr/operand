#!/bin/sh
# For a `make toolchain` that passes with an Xcode other than the one ADR
# 0007 pins. A made-up xcodebuild first on PATH reads another build, another
# version, a version 27.1 is a prefix of, and nothing, and .xcode-version
# gains a digit; each must fail `make toolchain` naming what was read.
set -eu

selftest=check_xcode_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

plant toolchain 'reads version 27\.1, build 0X000' bin/xcodebuild '#!/bin/sh
echo "Xcode 27.1"
echo "Build version 0X000"'
plant toolchain 'reads version 27\.9, build 27A9275' bin/xcodebuild '#!/bin/sh
echo "Xcode 27.9"
echo "Build version 27A9275"'
plant toolchain 'reads version 27\.10, build 27A9275' bin/xcodebuild '#!/bin/sh
echo "Xcode 27.10"
echo "Build version 27A9275"'
plant toolchain 'reads version none, build none' bin/xcodebuild '#!/bin/sh'
# The version is read from .xcode-version: a digit added there is a version
# no Xcode reads.
plant toolchain 'xcode-version names version 27\.19' .xcode-version '9'
finish
