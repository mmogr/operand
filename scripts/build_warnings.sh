#!/bin/sh
# For a compiler warning that a build passes, though it is told to make every
# warning an error: the compiler makes a warning of what would be an error
# where a main-actor value is read off that actor and the actor comes from a
# declaration marked @preconcurrency, as SwiftUI's View and ViewModifier are
# and onGeometryChange is, and neither -warnings-as-errors nor a -Werror for
# its group makes it an error again. Run by `make build`, `make build-app` and
# `make test` around their build:
#   scripts/build_warnings.sh <build command>
#
# It runs the command, prints what the command prints, errors with the rest,
# and ends as the command does when that fails. Where it passes, a line the
# compiler printed as `<place>:<line>:<column>: warning: ...` fails the build,
# each such line printed once more at the end. A warning with no place, such
# as xcodebuild's own of a build setting, is not the compiler's and is not
# counted.
#
# A build compiles only what has changed, and a file that is not compiled
# prints nothing. So each file a warning is in is touched, and the next build
# compiles it and fails again until it is mended. A warning in a file an
# earlier build passed is not seen until that file is compiled, which a build
# from nothing, as each of CI's is, does.
set -eu

[ $# -gt 0 ] || { echo "usage: scripts/build_warnings.sh <build command>" >&2; exit 64; }
log=$(mktemp)
trap 'rm -f "$log" "$log.status" "$log.text"' EXIT
{
	status=0
	"$@" 2>&1 || status=$?
	echo "$status" > "$log.status"
} | tee "$log"
status=$(cat "$log.status")
[ "$status" = 0 ] || exit "$status"

# The compiler colours a diagnostic even into a pipe, and makes a link of its
# group's name; both are taken out so a line matches as text.
esc=$(printf '\033')
LC_ALL=C sed -e "s/$esc\\[[0-9;]*m//g" -e "s/$esc]8;;[^$esc]*$esc\\\\//g" "$log" > "$log.text"
found=$(grep -E '^[^[:space:]].*:[0-9]+:[0-9]+: warning: ' "$log.text" | grep -Ev '^[0-9]+ \|' | sort -u) || true
[ -n "$found" ] || exit 0

# The file of each warning, and the file a macro was written in where the
# warning is in what the macro expands to, which the compiler names beneath.
{
	printf '%s\n' "$found" | sed -E 's/:[0-9]+:[0-9]+: warning: .*//'
	sed -nE 's/^`- (.*):[0-9]+:[0-9]+: note: expanded code originates here$/\1/p' "$log.text"
} | sort -u | while IFS= read -r file; do
	[ ! -f "$file" ] || touch "$file"
done
printf '%s\n' "$found" | sed 's/^/build_warnings: /' >&2
echo "build_warnings: the build passed with $(printf '%s\n' "$found" | wc -l | tr -d ' ') of the compiler's warnings, which fail it: say where each value lives or where the code runs" >&2
exit 1
