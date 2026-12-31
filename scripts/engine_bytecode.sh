#!/bin/sh
# For an app that compiles what it imports of Python on every start: the
# wheels hold no bytecode, and the app cannot write into its own bundle.
#
#   engine_bytecode.sh            compiles the standard library, SymPy and
#                                 mpmath, beside their sources in $ENGINE_DIR
#                                 (.build/engine unless set)
#   engine_bytecode.sh <folder>   compiles the sources in <folder>, always
#
# The first is run before an app is built, by `make engine-bytecode` for the
# trial and by `make app-engine` for the app. The second is how the app's
# build phase (scripts/embed_engine.sh) compiles its copy of the bridge, so
# nothing is written beside the bridge's own sources.
#
# An interpreter takes only bytecode of its own version, and no Python on the
# Mac is known to be the one python.lock pins. So the compiler is the pinned
# interpreter itself, run as scripts/engine_python.sh says, which needs a
# simulator installed, whatever the build is for, and fails without one. The
# device half of the XCframework has the same version.
#
# The files are marked unchecked-hash: the interpreter takes them without
# comparing the source's date, which a copy, an install or a signature could
# change, and without reading the source. They hold the source's hash and no
# date, so the same archives give the same bytes. A stale one would be run and
# nothing said, so scripts/check_engine_bundle.sh holds each in the app to the
# source beside it. Each folder of $ENGINE_DIR records what its bytecode was
# made from, and is compiled again when that changes.
#
# The bytecode in the interpreter's archive counts only while each source
# keeps its date, and two thirds of it is for Python's -O and -OO, which no
# app here sets. It is removed first.
set -eu

folder=${1:-}
case "$folder" in "" | /*) ;; *) folder="$PWD/$folder" ;; esac
# shellcheck source=scripts/engine_python.sh
. "$(dirname "$0")/engine_python.sh"
names="python sympy mpmath"
made_from=$(for name in $names; do cat "$engine/$name/.sha256"; done |
	cat - scripts/engine_bytecode.sh scripts/engine_python.sh scripts/engine_python.c | shasum -a 256 | cut -d' ' -f1)

current() {
	for name in $names; do
		[ "$(cat "$engine/$name/.bytecode" 2> /dev/null)" = "$made_from" ] || return 1
	done
}
if [ -z "$folder" ] && current; then
	echo "engine_bytecode: the bytecode is made"
	exit 0
fi

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
python_build "$scratch/python"
# compile <folder> <root>: compiles each source in <folder> but SymPy's and
# mpmath's tests, which no app carries or runs. A module's bytecode names its
# file from <root>, so no path of this Mac is in it.
compile() {
	find "$1" -name '*.pyc' -delete
	python_run -m compileall -q -f --invalidation-mode unchecked-hash -s "$2" -x '/tests/' "$1" > "$scratch/log" 2>&1 ||
		{ cat "$scratch/log" >&2; echo "engine_bytecode: could not compile $1" >&2; exit 1; }
}
if [ -n "$folder" ]; then
	compile "$folder" "$(dirname "$folder")"
	echo "engine_bytecode: $(basename "$folder") is compiled"
	exit 0
fi
# Each half of the XCframework has a source of its own beside its modules.
for library in "$python_library" "$python_framework"/ios-*/lib-*/python3*; do
	compile "$library" "$library"
done
for name in sympy mpmath; do
	compile "$engine/$name" "$engine/$name"
done
for name in $names; do
	echo "$made_from" > "$engine/$name/.bytecode"
done
echo "engine_bytecode: the standard library, SymPy and mpmath are compiled"
