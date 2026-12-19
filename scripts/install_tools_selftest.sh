#!/bin/sh
# For a `make bootstrap` that installs a tool from an archive nobody verified:
# a checksum of zeros, a downloaded archive whose checksum differs, and a
# download that failed while curl exited 0. Each plant installs into an empty
# folder of the fixture scripts/selftest_fixture.sh builds, with a stand-in
# curl first on PATH where it downloads, and `make bootstrap` must fail
# naming it. No plant downloads anything.
set -eu

selftest=install_tools_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

edit tools.lock '^(shellcheck [0-9.]+ )[0-9a-f]{64}' '\g<1>0000000000000000000000000000000000000000000000000000000000000000'
judge bootstrap 'checksum for shellcheck is zeros' "a checksum of zeros"

edit Makefile '^export TOOLS_DIR := \.build/tools$' 'export TOOLS_DIR := planted-tools'
mkdir -p "$fixture/planted-tools/archives"
# shellcheck source=scripts/tools.sh
. "$root/scripts/tools.sh"
tools_pins | while read -r tool version _; do
	echo planted > "$fixture/planted-tools/archives/$tool-$version-$(basename "$(tool_url "$tool" "$version")")"
done
judge bootstrap 'install_tools: .* has checksum [0-9a-f]{64}, and tools\.lock pins' "an archive whose checksum differs"

# stand_in_curl <status> <body>: a curl that writes <body> (an empty file if
# empty) to the file it is given and exits <status>, as curl 8.14.1 does on an HTTP
# error when it is given --retry.
stand_in_curl() {
	mkdir -p "$fixture/bin"
	cat > "$fixture/bin/curl" <<CURL
#!/bin/sh
while [ \$# -gt 0 ]; do [ "\$1" = -o ] && out=\$2; shift; done
: > "\$out"
[ -z "$2" ] || printf '%s\n' '$2' > "\$out"
exit $1
CURL
	chmod +x "$fixture/bin/curl"
}
edit Makefile '^export TOOLS_DIR := \.build/tools$' 'export TOOLS_DIR := planted-tools'
stand_in_curl 0 '<html>Not Found</html>'
judge bootstrap 'install_tools: .* has checksum [0-9a-f]{64}, and tools\.lock pins' "an error page from a curl that exited 0"
edit Makefile '^export TOOLS_DIR := \.build/tools$' 'export TOOLS_DIR := planted-tools'
stand_in_curl 0 ''
judge bootstrap 'install_tools: could not download' "an empty download from a curl that exited 0"
edit Makefile '^export TOOLS_DIR := \.build/tools$' 'export TOOLS_DIR := planted-tools'
stand_in_curl 22 ''
judge bootstrap 'install_tools: could not download' "a curl that failed"

# From the archives already downloaded, `make bootstrap` installs into an
# empty folder with no download, and `make toolchain` passes on what it
# installed, which it can only do if the install recorded each checksum.
edit Makefile '^export TOOLS_DIR := \.build/tools$' 'export TOOLS_DIR := planted-tools'
mkdir -p "$fixture/planted-tools"
cp -R "$fixture/.build/tools/archives" "$fixture/planted-tools/archives"
stand_in_curl 22 ''
if PATH="$fixture/bin:$PATH" make -C "$fixture" -s bootstrap toolchain > "$scratch/log" 2>&1; then
	echo "make bootstrap installs from the archives, and make toolchain passes on what it installed"
else
	echo "$selftest: make bootstrap and make toolchain failed on an install from the archives:" >&2
	cat "$scratch/log" >&2
	failed=1
fi
git -C "$fixture" reset -q --hard
git -C "$fixture" clean -fdq

finish
