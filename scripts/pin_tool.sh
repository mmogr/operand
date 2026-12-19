#!/bin/sh
# For a pin of an archive nobody verified: a checksum written from a failed
# or wrong download, or a tools.lock left half written. Pins <tool> at
# <version>: downloads its release archive, unpacks it and finds the tool's
# binary in it, and only then writes the tool's line in tools.lock, with the
# version, the archive's SHA-256 and the licence, through a file moved into
# place. A tool new to tools.lock needs its licence as a third argument; an
# existing line keeps its own. The only writer of those lines; `make
# bootstrap` then installs the tool.
set -eu

[ "$#" = 2 ] || [ "$#" = 3 ] || { echo "usage: scripts/pin_tool.sh <tool> <version> [licence]" >&2; exit 1; }
tool=$1
version=$2
licence=${3:-}
# shellcheck source=scripts/tools.sh
. "$(dirname "$0")/tools.sh"
url=$(tool_url "$tool" "$version") || { echo "pin_tool: scripts/tools.sh does not know $tool" >&2; exit 1; }
[ -n "$licence" ] || licence=$(awk -v tool="$tool" '$1 == tool { print $4 }' "$tools_lock")
[ -n "$licence" ] || { echo "pin_tool: $tool is new to tools.lock; give its licence as a third argument" >&2; exit 1; }

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"; rm -f "$tools_lock.new"' EXIT
archive="$scratch/$(basename "$url")"
tool_download "$url" "$archive" || { echo "pin_tool: could not download $url" >&2; exit 1; }
mkdir "$scratch/unpacked"
tool_unpack "$archive" "$scratch/unpacked" > /dev/null 2>&1 || { echo "pin_tool: $url is not an archive" >&2; exit 1; }
binary=$(tool_binary "$tool" "$version")
[ -x "$scratch/unpacked/$binary" ] || { echo "pin_tool: $url holds no $binary" >&2; exit 1; }
sha256=$(shasum -a 256 "$archive" | cut -d' ' -f1)

awk -v tool="$tool" -v line="$tool $version $sha256 $licence" '
	$1 == tool { print line; found = 1; next }
	{ print }
	END { if (!found) print line }
' "$tools_lock" > "$tools_lock.new"
tools_pins "$tools_lock.new" > /dev/null
mv "$tools_lock.new" "$tools_lock"
echo "pin_tool: $tool $version $sha256 $licence"
