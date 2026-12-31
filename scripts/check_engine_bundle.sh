#!/bin/sh
# For an app bundle that carries what the engine must not ship, or lacks a
# notice the licences of what it carries ask for. Run on the built bundle by
# scripts/embed_engine.sh, so the build fails. It fails on:
#
# - a development tool python.lock pins for SymPy's own tests, at the top of
#   the site-packages: pytest, pluggy, iniconfig, packaging, pygments,
#   hypothesis or sortedcontainers;
# - test code, by its name anywhere in the bundle: a module or framework
#   whose name, up to its first dot, starts `_test` or `_xxtest` or ends
#   `_test`, such as _testcapi or _ctypes_test; a folder named test, tests,
#   Tests, testing or idle_test; conftest.py or isympy.py;
# - what a phone has no use for: idlelib, tkinter, ensurepip (whose wheel
#   carries packages of its own), the _remote_debugging module, and the
#   _socket and _ssl modules, which ADR 0001's install leaves out;
# - an Acknowledgements folder whose licences of CPython, SymPy and mpmath,
#   or docs/python-licences.md, are not those files whole, as `make
#   app-engine` installed them in .build/python; or that lacks a notice of
#   SymPyEngine/Notices, or holds one that differs from it; or a notice there
#   that is not the file sources.txt records as fetched;
# - a licence, package, font or framework the app carries that is not in the
#   list its Licences screen shows, or a list that does not give the pinned
#   versions, as scripts/carried.py says;
# - a program or library that uses an API Apple asks a reason for with none in
#   the privacy manifest beside it, or a manifest that says more than is so, as
#   scripts/privacy.py says;
# - a source of Python with no bytecode of its own that the interpreter takes,
#   or bytecode it never reads, as scripts/engine_bytecode.py says. The pinned
#   interpreter is asked, in a simulator, so one must be installed.
set -eu

bundle=${1:?usage: scripts/check_engine_bundle.sh <app bundle>}
case "$bundle" in /*) ;; *) bundle="$PWD/$bundle" ;; esac
root=$(cd "$(dirname "$0")/.." && pwd)
install=$root/.build/python
c='check_engine_bundle: '
status=0
scratch=$(mktemp -d)
found=$scratch/found
trap 'rm -rf "$scratch"' EXIT
fail() {
	echo "$c$1" >&2
	status=1
}

site=$(find "$bundle/python/lib" -maxdepth 2 -type d -name site-packages 2> /dev/null | head -1)
[ -n "$site" ] || fail "$bundle holds no python/lib/python3.*/site-packages"
# A package installs at the top of the site-packages, where SymPy's own
# sympy/utilities/pytest.py is not.
for tool in pytest _pytest py pluggy iniconfig packaging pygments hypothesis _hypothesis_pytestplugin sortedcontainers; do
	[ -n "$site" ] || break
	path=$(find "$site" -maxdepth 1 \( -name "$tool" -o -name "$tool.py" -o -name "$tool-*.dist-info" \) | head -1)
	[ -z "$path" ] || fail "${path#"$bundle"/} is a development tool, which no build carries"
done
find "$bundle" \( -name '_test*' -o -name '_xxtest*' -o -name '*_test' -o -name '*_test.*' \
	-o -type d \( -name test -o -name tests -o -name Tests -o -name testing \) \
	-o -name conftest.py -o -name isympy.py \) -print > "$found"
while read -r path; do
	fail "${path#"$bundle"/} is test code, which no build carries"
done < "$found"
find "$bundle" \( -type d \( -name idlelib -o -name tkinter -o -name ensurepip \) \
	-o -name '_remote_debugging.*' -o -name '_socket.*' -o -name '_ssl.*' \) -print > "$found"
while read -r path; do
	fail "${path#"$bundle"/} is what a phone has no use for, which no build carries"
done < "$found"

notices="$bundle/Acknowledgements"
# Each licence the install carries, by its name in the folder and where
# `make app-engine` put it.
for pair in "CPython-LICENSE.txt:$install/python/Python.xcframework/lib/python3*/LICENSE.txt" \
	"SymPy-LICENSE:$install/sympy/sympy-*.dist-info/licenses/LICENSE" \
	"mpmath-LICENSE:$install/mpmath/mpmath-*.dist-info/LICENSE" \
	"python-licences.md:$root/docs/python-licences.md"; do
	name=${pair%%:*}
	# The pattern names one file of the install, and is expanded here.
	# shellcheck disable=SC2086
	for source in ${pair#*:}; do break; done
	if [ ! -f "$source" ]; then
		fail "nothing to compare Acknowledgements/$name with: run make app-engine"
	elif ! cmp -s "$source" "$notices/$name"; then
		fail "Acknowledgements/$name is not ${source#"$root"/} whole"
	fi
done
committed=$root/SymPyEngine/Notices
while read -r file _ sha256 _; do
	actual=$(shasum -a 256 "$committed/$file" 2> /dev/null | cut -d' ' -f1)
	[ "$actual" = "$sha256" ] || fail "SymPyEngine/Notices/$file is not the file sources.txt records as fetched"
	cmp -s "$committed/$file" "$notices/$file" || fail "Acknowledgements/$file is not SymPyEngine/Notices/$file"
done << SOURCES
$(grep -v '^#' "$committed/sources.txt")
SOURCES
xcrun python3 -I "$root/scripts/carried.py" check "$bundle" || status=1
xcrun python3 -I "$root/scripts/privacy.py" bundle "$bundle" || status=1
ENGINE_DIR=$install
# shellcheck source=scripts/engine_python.sh
. "$root/scripts/engine_python.sh"
if python_build "$scratch/python"; then
	python_run "$root/scripts/engine_bytecode.py" "$bundle" || status=1
else
	status=1
fi
[ "$status" = 0 ] && echo "${c}the bundle carries no tool, test code or module a phone has no use for, bytecode for each source of Python, and the notices of what it carries, whole and listed"
exit "$status"
