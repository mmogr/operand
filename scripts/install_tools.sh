#!/bin/sh
# Installs each tool at the version tools.lock pins, from its release
# archive, into $TOOLS_DIR (.build/tools unless set), and puts a script in
# $TOOLS_DIR/bin, where the Makefile runs it from, that runs the binary by
# its own path: xcodegen finds its setting presets beside its binary, which
# it does not do through a link. The script finds the binary from where the
# script is, so it names no folder of the tree. For an archive whose
# checksum is not the one pinned, the tool is not installed. An archive
# already downloaded to $TOOLS_DIR/archives is checked, not downloaded again.
set -eu

# shellcheck source=scripts/tools.sh
. "$(dirname "$0")/tools.sh"
dir=${TOOLS_DIR:-$tools_root/.build/tools}
case "$dir" in /*) ;; *) dir="$tools_root/$dir" ;; esac

pins=$(tools_pins) || exit 1
mkdir -p "$dir/archives" "$dir/bin"
printf '%s\n' "$pins" | while read -r tool version sha256; do
	home="$dir/$tool-$version"
	binary=$(tool_binary "$tool" "$version")
	if [ -x "$home/$binary" ] && [ "$(cat "$home/.sha256" 2> /dev/null)" = "$sha256" ]; then
		echo "install_tools: $tool $version is installed"
	else
		url=$(tool_url "$tool" "$version")
		archive="$dir/archives/$tool-$version-$(basename "$url")"
		if [ ! -f "$archive" ]; then
			curl -fsSL --retry 3 -o "$archive.part" "$url"
			mv "$archive.part" "$archive"
		fi
		actual=$(shasum -a 256 "$archive" | cut -d' ' -f1)
		if [ "$actual" != "$sha256" ]; then
			echo "install_tools: $archive has checksum $actual, and tools.lock pins $sha256 for $tool $version; delete it to download it again" >&2
			exit 1
		fi
		rm -rf "$home"
		mkdir -p "$home"
		case "$archive" in
		*.zip) unzip -q "$archive" -d "$home" ;;
		*) tar -xzf "$archive" -C "$home" ;;
		esac
		[ -x "$home/$binary" ] || { echo "install_tools: $url holds no $binary" >&2; exit 1; }
		echo "$sha256" > "$home/.sha256"
		echo "install_tools: $tool $version installed"
	fi
	rm -f "$dir/bin/$tool"
	# The script's own $0 and $@ are written as text, for it to expand.
	# shellcheck disable=SC2016
	printf '#!/bin/sh\nexec "$(dirname "$0")/../%s" "$@"\n' "$tool-$version/$binary" > "$dir/bin/$tool"
	chmod +x "$dir/bin/$tool"
done
