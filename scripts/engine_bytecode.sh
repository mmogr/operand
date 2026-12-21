#!/bin/sh
# For an engine trial that compiles what it imports of SymPy on every launch:
# the wheels hold no bytecode, and the app cannot write into its own bundle.
# Compiles SymPy, mpmath and the standard library that `make
# engine-bootstrap` installed, beside their sources in .build/engine, before
# the app is built. The standard library comes with bytecode that counts only
# while each source keeps its date; that is replaced, for the reason below.
#
# An interpreter takes only bytecode of its own version, and no Python on the
# Mac is known to be the one python.lock pins. So the compiler is the pinned
# interpreter itself, run as scripts/engine_python.sh says. The device half of
# the XCframework has the same version.
#
# The files are marked unchecked-hash: the interpreter takes them without
# comparing the source's date, which an install could change, and they hold
# no date, so the same archives give the same bytes. Each folder records what
# its bytecode was made from, and is compiled again when that changes.
set -eu

# shellcheck source=scripts/engine_python.sh
. "$(dirname "$0")/engine_python.sh"
made_from=$(cat "$engine"/*/.sha256 scripts/engine_bytecode.sh scripts/engine_python.sh scripts/engine_python.c | shasum -a 256 | cut -d' ' -f1)

current() {
	for name in $python_known; do
		[ "$(cat "$engine/$name/.bytecode" 2> /dev/null)" = "$made_from" ] || return 1
	done
}
if current; then
	echo "engine_bytecode: the bytecode is made"
	exit 0
fi

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
python_build "$scratch/python"
for folder in "$python_library" "$engine/sympy" "$engine/mpmath"; do
	python_run -m compileall -q -f --invalidation-mode unchecked-hash -s "$folder" -x '/(tests|benchmarks)/' "$folder" > "$scratch/log" 2>&1 ||
		{ cat "$scratch/log" >&2; echo "engine_bytecode: could not compile $folder" >&2; exit 1; }
done
for name in $python_known; do
	echo "$made_from" > "$engine/$name/.bytecode"
done
echo "engine_bytecode: the standard library, SymPy and mpmath are compiled"
