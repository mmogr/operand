#!/bin/sh
# For an engine trial built from an archive nobody verified. Installs each
# archive python.lock pins into $ENGINE_DIR (.build/engine unless set), each
# in a folder named for it and not for its version, so the trial's project
# names the same paths whatever the pins. The checksum is verified before
# anything is unpacked; for an archive whose checksum is not the one pinned,
# a failed or empty download, or a python.lock that does not pin each name
# scripts/python.sh lists, nothing more is installed and the script fails.
# An archive already downloaded to $ENGINE_DIR/archives is checked, not
# downloaded again. From the interpreter it leaves out what the trial does
# not run: CPython's testbed project, the standard library's test suite, and
# the _socket and _ssl binary modules, without which its socket and ssl
# modules cannot be imported; and it fails when one of those is not where it
# expects it. A pin changed after an install is installed afresh: each
# folder records the checksum it was installed from. With PYTHON_NAMES set,
# only the archives it names are installed, as the app's install leaves out
# the development tools.
set -eu

# shellcheck source=scripts/python.sh
. "$(dirname "$0")/python.sh"
dir=${ENGINE_DIR:-$tools_root/.build/engine}
case "$dir" in /*) ;; *) dir="$tools_root/$dir" ;; esac

# leave_out <home>: removes from the unpacked interpreter what the trial does
# not run, and fails, naming it, when one of them is not where python.org's
# 3.15 XCframework has it, or when a file named for _socket or _ssl is left
# anywhere in the install after, so a change of layout in a later archive,
# whole or partial, fails the install rather than leaving either in.
leave_out() {
	for found in "testbed:$1/testbed" "the test suite:$(echo "$1"/Python.xcframework/lib/python3*/test)" \
		"_socket:$(find "$1/Python.xcframework" -path '*/lib-dynload/*' -name '_socket.*' | head -1)" \
		"_ssl:$(find "$1/Python.xcframework" -path '*/lib-dynload/*' -name '_ssl.*' | head -1)"; do
		[ -e "${found#*:}" ] || { echo "install_python: the interpreter's archive holds no ${found%%:*} where it is expected, to leave out" >&2; return 1; }
	done
	rm -rf "$1/testbed" "$1"/Python.xcframework/lib/python3*/test
	find "$1/Python.xcframework" -path '*/lib-dynload/*' \( -name '_socket.*' -o -name '_ssl.*' \) -exec rm -f {} +
	# By name alone, wherever it is: a second copy outside lib-dynload fails.
	left=$(find "$1" \( -name '_socket.*' -o -name '_ssl.*' \))
	[ -z "$left" ] || { echo "install_python: a _socket or _ssl module is still in the install: $left" >&2; return 1; }
}

pins=$(tools_pins "$python_lock" python_url) || exit 1
for name in $python_known; do
	printf '%s\n' "$pins" | cut -d' ' -f1 | grep -qx "$name" ||
		{ echo "install_python: scripts/python.sh lists $name, and python.lock pins no version of it" >&2; exit 1; }
done
for name in ${PYTHON_NAMES:-}; do
	case " $python_known " in *" $name "*) ;; *)
		echo "install_python: PYTHON_NAMES names $name, which scripts/python.sh does not list" >&2
		exit 1
		;;
	esac
done
mkdir -p "$dir/archives"
printf '%s\n' "$pins" | while read -r name version sha256; do
	case " ${PYTHON_NAMES:-$python_known} " in *" $name "*) ;; *) continue ;; esac
	home="$dir/$name"
	member=$(python_member "$name")
	if [ -f "$home/$member" ] && [ "$(cat "$home/.sha256" 2> /dev/null)" = "$sha256" ]; then
		echo "install_python: $name $version is installed"
		continue
	fi
	url=$(python_url "$name" "$version")
	archive="$dir/archives/$(basename "$url")"
	if [ ! -f "$archive" ] && ! tool_download "$url" "$archive"; then
		echo "install_python: could not download $url" >&2
		exit 1
	fi
	actual=$(shasum -a 256 "$archive" | cut -d' ' -f1)
	if [ "$actual" != "$sha256" ]; then
		echo "install_python: $archive has checksum $actual, and python.lock pins $sha256 for $name $version; delete it to download it again" >&2
		exit 1
	fi
	rm -rf "$home"
	mkdir -p "$home"
	tool_unpack "$archive" "$home"
	[ -f "$home/$member" ] || { echo "install_python: $url holds no $member" >&2; exit 1; }
	if [ "$name" = python ]; then
		leave_out "$home"
	fi
	echo "$sha256" > "$home/.sha256"
	echo "install_python: $name $version installed"
done
