#!/bin/sh
# For a check run with a tool other than the one tools.lock pins. A tool in
# $TOOLS_DIR/bin (.build/tools/bin unless set) that is missing, reports
# another version, or was installed from an archive whose checksum is not the
# one pinned fails, naming the tool and both readings. tools.lock must pin
# exactly the tools scripts/tools.sh lists, and every tool the Makefile
# names as $(TOOLS)/<name> must be on that list. A tool run another way, by
# another path, from PATH or inside a script, is not seen. Each version is
# printed, so a CI log records what ran.
set -eu

# shellcheck source=scripts/tools.sh
. "$(dirname "$0")/tools.sh"
dir=${TOOLS_DIR:-$tools_root/.build/tools}
case "$dir" in /*) ;; *) dir="$tools_root/$dir" ;; esac

pins=$(tools_pins) || exit 1
status=0
pinned_tools=$(printf '%s\n' "$pins" | cut -d' ' -f1)
for tool in $tools_known; do
	printf '%s\n' "$pinned_tools" | grep -qx "$tool" ||
		{ echo "check_tools: scripts/tools.sh lists $tool, and tools.lock pins no version of it" >&2; status=1; }
done
# The pattern is the Makefile's literal text $(TOOLS).
# shellcheck disable=SC2016
for tool in $pinned_tools $(grep -o '\$(TOOLS)/[A-Za-z0-9_-]*' "$tools_root/Makefile" | sed 's|.*/||' | sort -u); do
	case " $tools_known " in *" $tool "*) ;; *)
		echo "check_tools: $tool is pinned or run by the Makefile, and scripts/tools.sh does not list it" >&2
		status=1
		;;
	esac
done
for tool in $pinned_tools; do
	pinned=$(printf '%s\n' "$pins" | awk -v tool="$tool" '$1 == tool { print $2 }')
	sha256=$(printf '%s\n' "$pins" | awk -v tool="$tool" '$1 == tool { print $3 }')
	if [ ! -x "$dir/bin/$tool" ]; then
		echo "check_tools: $tool is not installed in $dir/bin; make bootstrap installs $pinned" >&2
		status=1
		continue
	fi
	actual=$(tool_version "$tool" "$dir/bin/$tool" 2> /dev/null || true)
	recorded=$(cat "$dir/$tool-$pinned/.sha256" 2> /dev/null || true)
	if [ "$actual" != "$pinned" ]; then
		echo "check_tools: $tool reads ${actual:-no version}, and tools.lock pins $pinned" >&2
		status=1
	elif [ "$recorded" != "$sha256" ]; then
		echo "check_tools: $tool $pinned was installed from an archive with checksum ${recorded:-unrecorded}, and tools.lock pins $sha256; make bootstrap installs the pinned one" >&2
		status=1
	else
		echo "$tool $actual"
	fi
done
exit "$status"
