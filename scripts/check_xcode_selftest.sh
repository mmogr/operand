#!/bin/sh
# Runs scripts/check_xcode.sh against a made-up xcodebuild, put first on PATH,
# for each way the reading can differ from the pin, and fails unless the check
# refuses each one and passes the pinned one.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

version=$(tr -d '[:space:]' < "$root/.xcode-version")
build=$(sed -n 's/^build=//p' "$root/scripts/check_xcode.sh")
failed=0

# check <expect> <what> <xcodebuild -version output>
check() {
	mkdir -p "$scratch/bin"
	printf '#!/bin/sh\nprintf "%%s\\n" "%s"\n' "$3" > "$scratch/bin/xcodebuild"
	chmod +x "$scratch/bin/xcodebuild"
	if PATH="$scratch/bin:$PATH" "$root/scripts/check_xcode.sh" > "$scratch/log" 2>&1; then
		got=pass
	else
		got=fail
	fi
	if [ "$got" = "$1" ]; then
		echo "check_xcode: $1 on $2"
	else
		echo "check_xcode_selftest: expected $1 on $2, got $got:" >&2
		cat "$scratch/log" >&2
		failed=1
	fi
}

check pass "the pinned version and build" "$(printf 'Xcode %s\nBuild version %s' "$version" "$build")"
check fail "another build of the pinned version" "$(printf 'Xcode %s\nBuild version 0X000' "$version")"
check fail "another version with the pinned build" "$(printf 'Xcode %s.9\nBuild version %s' "$version" "$build")"
check fail "a version the pinned one is a prefix of" "$(printf 'Xcode %s0\nBuild version %s' "$version" "$build")"
check fail "no output" ""

exit "$failed"
