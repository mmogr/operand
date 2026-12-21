#!/bin/sh
# For a `make check-version` that passes an app whose version a release would
# not write, or has not written. Each plant changes Config/Version.xcconfig or
# release-please's configuration in the fixture scripts/selftest_fixture.sh
# builds.
set -eu

selftest=check_version_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

file=Config/Version.xcconfig
sets="check_version: $file sets .*, not once"

edit $file '^(MARKETING_VERSION = )[0-9.]+' '\g<1>9.9.9'
judge check-version "$sets" "a version changed by hand"
edit $file '^(MARKETING_VERSION = [0-9.]+) // x-release-please-version$' '\1'
judge check-version "$sets" "release-please's marker taken off"
plant check-version "$sets" $file 'MARKETING_VERSION = 9.9.9'
edit $file '^MARKETING_VERSION.*\n' ''
judge check-version "check_version: $file sets no MARKETING_VERSION" "no version"
edit .release-please-manifest.json ': "[0-9.]+"' ': "9.9.9"'
judge check-version "$sets" "a manifest at another version"
edit release-please-config.json '"Config/Version\.xcconfig"' ''
judge check-version 'check_version: release-please-config\.json does not name' "the file taken out of release-please's list"
edit release-please-config.json '"ignore-pull-request-overrides": true' '"ignore-pull-request-overrides": false'
judge check-version 'check_version: release-please-config\.json does not set ignore-pull-request-overrides' "pull request overrides read"
edit release-please-config.json '^  "ignore-pull-request-overrides": true,\n' ''
judge check-version 'check_version: release-please-config\.json does not set ignore-pull-request-overrides' "pull request overrides left at the default"
edit release-please-config.json '"extra-files"' '"planted"'
judge check-version 'check_version: cannot read the version or the files' "no list of files"

# Through make enforce: this check runs, and runs after another that fails.
edit $file '^(MARKETING_VERSION = )[0-9.]+' '\g<1>9.9.9'
printf 'import SwiftUI\n' > "$fixture/Sources/ExpressionCore/Import.swift"
judge enforce "$sets" "a version changed by hand, beside an import that fails"

finish
