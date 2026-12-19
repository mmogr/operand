#!/bin/sh
# What the tool scripts know about each tool in tools.lock: where its release
# archive is, where its binary sits in the archive, and how to read the
# version a binary reports. Sourced by install_tools.sh, pin_tool.sh and
# check_tools.sh. The archives are the macOS arm64 builds, the architecture
# of the development Mac and of the xcode-27 runner.

tools_root=$(cd "$(dirname "$0")/.." && pwd)
tools_lock="$tools_root/tools.lock"

# tool_url <tool> <version>
tool_url() {
	case "$1" in
	actionlint) echo "https://github.com/rhysd/actionlint/releases/download/v$2/actionlint_$2_darwin_arm64.tar.gz" ;;
	shellcheck) echo "https://github.com/koalaman/shellcheck/releases/download/v$2/shellcheck-v$2.darwin.aarch64.tar.gz" ;;
	swiftlint) echo "https://github.com/realm/SwiftLint/releases/download/$2/portable_swiftlint.zip" ;;
	xcodegen) echo "https://github.com/yonaskolb/XcodeGen/releases/download/$2/xcodegen.zip" ;;
	*) return 1 ;;
	esac
}

# tool_binary <tool> <version>: the binary's path inside the unpacked archive.
tool_binary() {
	case "$1" in
	actionlint) echo actionlint ;;
	shellcheck) echo "shellcheck-v$2/shellcheck" ;;
	swiftlint) echo swiftlint ;;
	xcodegen) echo xcodegen/bin/xcodegen ;;
	*) return 1 ;;
	esac
}

# tool_version <tool> <binary>: the version the binary reports.
tool_version() {
	case "$1" in
	actionlint) "$2" -version | sed -n 1p ;;
	shellcheck) "$2" --version | sed -n 's/^version: //p' ;;
	swiftlint) "$2" version ;;
	xcodegen) "$2" --version | sed -n 's/^Version: //p' ;;
	*) return 1 ;;
	esac
}

# tools_pins: prints each pin in tools.lock as `tool version sha256`, and
# fails on a line that is not a pin of a known tool, or on a checksum that is
# not 64 hexadecimal digits or is all zeros.
tools_pins() {
	pins_status=0
	while read -r pin_tool pin_version pin_sha256 pin_extra; do
		case "$pin_tool" in '' | '#'*) continue ;; esac
		if [ -n "$pin_extra" ] || [ -z "$pin_sha256" ] || ! tool_url "$pin_tool" "$pin_version" > /dev/null; then
			echo "tools.lock: cannot read the line for ${pin_tool}" >&2
			pins_status=1
		elif ! printf '%s' "$pin_sha256" | grep -Eq '^[0-9a-f]{64}$'; then
			echo "tools.lock: the checksum for $pin_tool is not a SHA-256" >&2
			pins_status=1
		elif ! printf '%s' "$pin_sha256" | grep -q '[1-9a-f]'; then
			echo "tools.lock: the checksum for $pin_tool is zeros, which pins nothing" >&2
			pins_status=1
		else
			echo "$pin_tool $pin_version $pin_sha256"
		fi
	done < "$tools_lock"
	return "$pins_status"
}
