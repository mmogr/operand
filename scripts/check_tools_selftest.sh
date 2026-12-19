#!/bin/sh
# For a check run with a tool other than the one tools.lock pins, while
# `make toolchain` or the check passes. Each plant changes tools.lock,
# scripts/tools.sh, the Makefile or PATH in the fixture
# scripts/selftest_fixture.sh builds, and the make target must fail naming
# it. No plant downloads anything.
set -eu

selftest=check_tools_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

edit tools.lock '^swiftlint [0-9.]+ ' 'swiftlint 0.0.1 '
judge toolchain 'check_tools: swiftlint reads [0-9.]+, and tools\.lock pins 0\.0\.1' "swiftlint pinned at another version"
edit tools.lock '^(shellcheck [0-9.]+ )[0-9a-f]{64}' '\g<1>0000000000000000000000000000000000000000000000000000000000000000'
judge toolchain 'checksum for shellcheck is zeros' "a checksum of zeros"
edit tools.lock '^(swiftlint [0-9.]+ )[0-9a-f]{64}' '\g<1>1111111111111111111111111111111111111111111111111111111111111111'
judge toolchain 'check_tools: swiftlint [0-9.]+ was installed from an archive with checksum [0-9a-f]{64}, and tools\.lock pins 1{64}' "a checksum that is not the installed archive's"
edit tools.lock '^(swiftlint [0-9.]+ [0-9a-f]{64}) [A-Za-z0-9.-]+$' '\1'
judge toolchain 'cannot read the line for swiftlint' "a pin with no licence"
edit tools.lock '^swiftlint .*\n' ''
judge toolchain 'check_tools: scripts/tools.sh lists swiftlint, and tools\.lock pins no version of it' "a pin taken out of tools.lock"
edit scripts/tools.sh '^tools_known="actionlint shellcheck swiftlint xcodegen"$' 'tools_known="actionlint shellcheck xcodegen"'
judge toolchain 'check_tools: swiftlint is pinned or run by the Makefile, and scripts/tools.sh does not list it' "a tool taken out of the list"
# The plant is the Makefile's literal text $(TOOLS).
# shellcheck disable=SC2016
plant toolchain 'check_tools: periphery is pinned or run by the Makefile' Makefile '
planted:
	$(TOOLS)/periphery scan'

# A missing tool fails each target that runs it.
edit Makefile '^export TOOLS_DIR := \.build/tools$' 'export TOOLS_DIR := planted-tools'
judge toolchain 'check_tools: swiftlint is not installed' "no installed tools, through make toolchain"
for expected in 'bin/swiftlint: (No such file|not found)' 'bin/shellcheck: (No such file|not found)' \
	'bin/actionlint: (No such file|not found)' 'check_workflows: .*shellcheck could not run'; do
	edit Makefile '^export TOOLS_DIR := \.build/tools$' 'export TOOLS_DIR := planted-tools'
	judge lint "$expected" "no installed tools, through make lint, for $expected"
done
edit Makefile '^export TOOLS_DIR := \.build/tools$' 'export TOOLS_DIR := planted-tools'
judge project 'bin/xcodegen: (No such file|not found)' "no installed tools, through make project"

# A shellcheck first on PATH that finds nothing: the pinned one must still
# find each planted finding, so no check runs shellcheck from PATH.
silent_shellcheck() {
	mkdir -p "$fixture/bin"
	printf '#!/bin/sh\nexit 0\n' > "$fixture/bin/shellcheck"
	chmod +x "$fixture/bin/shellcheck"
}
# The plants are the literal text $1, for shellcheck to find unquoted.
# shellcheck disable=SC2016
{
	silent_shellcheck
	plant lint 'planted\.sh.*SC2086' scripts/planted.sh '#!/bin/sh
echo $1'
	silent_shellcheck
	plant lint 'planted\.yml.*SC2086' .github/workflows/planted.yml 'on: push
jobs:
  planted:
    runs-on: xcode-27
    steps:
      - run: echo $1'
	silent_shellcheck
	edit .github/actions/toolchain/action.yml '^      run: scripts/select_xcode\.sh$' '      run: echo $1 \&\& scripts/select_xcode.sh'
	judge lint 'action\.yml: step 1: .*SC2086' "an unquoted argument in the toolchain action, with a silent shellcheck on PATH"
}

finish
