#!/bin/sh
# For a check run with a tool other than the one tools.lock pins: a tool in
# $TOOLS_DIR/bin (.build/tools/bin unless set) that is missing or reports
# another version fails, naming the tool and both versions. Each version is
# printed, so a CI log records what ran.
set -eu

# shellcheck source=scripts/tools.sh
. "$(dirname "$0")/tools.sh"
dir=${TOOLS_DIR:-$tools_root/.build/tools}
case "$dir" in /*) ;; *) dir="$tools_root/$dir" ;; esac

pins=$(tools_pins) || exit 1
status=0
for tool in $(printf '%s\n' "$pins" | cut -d' ' -f1); do
	pinned=$(printf '%s\n' "$pins" | awk -v tool="$tool" '$1 == tool { print $2 }')
	if [ ! -x "$dir/bin/$tool" ]; then
		echo "check_tools: $tool is not installed in $dir/bin; make bootstrap installs $pinned" >&2
		status=1
		continue
	fi
	actual=$(tool_version "$tool" "$dir/bin/$tool" 2> /dev/null || true)
	if [ "$actual" != "$pinned" ]; then
		echo "check_tools: $tool reads ${actual:-no version}, and tools.lock pins $pinned" >&2
		status=1
	else
		echo "$tool $actual"
	fi
done
exit "$status"
