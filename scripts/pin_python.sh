#!/bin/sh
# For a pin of an archive nobody verified: a checksum written from a failed
# or wrong download, or a python.lock left half written. Pins <name> (python,
# sympy or mpmath) at <version>: downloads its archive, unpacks it and finds
# the file scripts/python.sh names for it, and only then writes the line in
# python.lock, with the version, the archive's SHA-256 and the licence,
# through a file moved into place. A name new to python.lock needs its
# licence as a third argument; an existing line keeps its own. The only
# writer of those lines; `make engine-bootstrap` then installs the archive.
set -eu

[ "$#" = 2 ] || [ "$#" = 3 ] || { echo "usage: scripts/pin_python.sh <name> <version> [licence]" >&2; exit 1; }
name=$1
version=$2
licence=${3:-}
# shellcheck source=scripts/python.sh
. "$(dirname "$0")/python.sh"
url=$(python_url "$name" "$version") || { echo "pin_python: scripts/python.sh does not know $name" >&2; exit 1; }
[ -n "$licence" ] || licence=$(awk -v name="$name" '$1 == name { print $4 }' "$python_lock")
[ -n "$licence" ] || { echo "pin_python: $name is new to python.lock; give its licence as a third argument" >&2; exit 1; }

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"; rm -f "$python_lock.new"' EXIT
archive="$scratch/$(basename "$url")"
tool_download "$url" "$archive" || { echo "pin_python: could not download $url" >&2; exit 1; }
mkdir "$scratch/unpacked"
tool_unpack "$archive" "$scratch/unpacked" > /dev/null 2>&1 || { echo "pin_python: $url is not an archive" >&2; exit 1; }
member=$(python_member "$name")
[ -f "$scratch/unpacked/$member" ] || { echo "pin_python: $url holds no $member" >&2; exit 1; }
sha256=$(shasum -a 256 "$archive" | cut -d' ' -f1)

pins_write "$python_lock" python_url "$name $version $sha256 $licence"
echo "pin_python: $name $version $sha256 $licence"
