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
# interpreter itself: the simulator half of its XCframework, run on the Mac
# by `simctl spawn --standalone`, which needs a simulator to be installed and
# does not need it booted. simctl's help marks that option deprecated; without
# it the simulator would have to be booted first. The device half has the same
# version.
#
# The files are marked unchecked-hash: the interpreter takes them without
# comparing the source's date, which an install could change, and they hold
# no date, so the same archives give the same bytes. Each folder
# records what its bytecode was made from, and is compiled again when that
# changes.
set -eu

# shellcheck source=scripts/python.sh
. "$(dirname "$0")/python.sh"
cd "$tools_root"
engine=$tools_root/.build/engine
framework=$engine/python/Python.xcframework
simulator=$framework/ios-arm64_x86_64-simulator
made_from=$(cat "$engine"/*/.sha256 scripts/engine_bytecode.sh scripts/engine_bytecode.c | shasum -a 256 | cut -d' ' -f1)

current() {
	for name in $python_known; do
		[ "$(cat "$engine/$name/.bytecode" 2> /dev/null)" = "$made_from" ] || return 1
	done
}
if current; then
	echo "engine_bytecode: the bytecode is made"
	exit 0
fi

library=$(echo "$framework"/lib/python3*)
modules=$(echo "$simulator"/lib-arm64/python3*/lib-dynload)
# Any simulator will do, as nothing in it is used but its system's libraries.
device=$(xcrun simctl list devices available -j | xcrun python3 -I -c '
import json, sys
found = json.load(sys.stdin)["devices"]
print(next((one["udid"] for runtime in sorted(found, reverse=True) if ".iOS-" in runtime for one in found[runtime]), ""))')
[ -n "$device" ] || { echo "engine_bytecode: no iOS simulator is installed, and the compiler runs in one" >&2; exit 1; }

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
xcrun --sdk iphonesimulator clang -Wall -Werror -target arm64-apple-ios17.0-simulator \
	-F "$simulator" -framework Python -Wl,-rpath,"$simulator" -o "$scratch/python" scripts/engine_bytecode.c
for folder in "$library" "$engine/sympy" "$engine/mpmath"; do
	xcrun simctl spawn --standalone "$device" "$scratch/python" "$library" "$modules" \
		-m compileall -q -f --invalidation-mode unchecked-hash -s "$folder" -x '/(tests|benchmarks)/' "$folder" > "$scratch/log" 2>&1 ||
		{ cat "$scratch/log" >&2; echo "engine_bytecode: could not compile $folder" >&2; exit 1; }
done
for name in $python_known; do
	echo "$made_from" > "$engine/$name/.bytecode"
done
echo "engine_bytecode: the standard library, SymPy and mpmath are compiled"
