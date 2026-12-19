#!/bin/sh
# Pins <tool> at <version>: downloads its release archive and writes the
# tool's line in tools.lock with the version and the archive's SHA-256,
# adding the line for a tool new to the file. The only writer of those lines.
# `make bootstrap` then installs it.
set -eu

[ "$#" = 2 ] || { echo "usage: scripts/pin_tool.sh <tool> <version>" >&2; exit 1; }
tool=$1
version=$2
# shellcheck source=scripts/tools.sh
. "$(dirname "$0")/tools.sh"
url=$(tool_url "$tool" "$version") || { echo "pin_tool: scripts/tools.sh does not know $tool" >&2; exit 1; }

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
curl -fsSL --retry 3 -o "$scratch/archive" "$url"
sha256=$(shasum -a 256 "$scratch/archive" | cut -d' ' -f1)

awk -v tool="$tool" -v line="$tool $version $sha256" '
	$1 == tool { print line; found = 1; next }
	{ print }
	END { if (!found) print line }
' "$tools_lock" > "$scratch/lock"
cp "$scratch/lock" "$tools_lock"
tools_pins > /dev/null
echo "pin_tool: $tool $version $sha256"
