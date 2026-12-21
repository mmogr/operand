#!/bin/sh
# Not a check: `make engine-sympy-tests`, SymPy's own tests on the
# interpreter python.lock pins, with pytest and hypothesis at the versions
# python.lock pins, on this Mac. Prints passed, failed, skipped, expected to
# fail, expected to fail but passed, and errors for each of SymPy's
# subpackages, then each failure and error with its first line. It takes
# some minutes, so it is not part of `make ci`.
#
# hypothesis imports unittest.mock, which imports asyncio and so socket,
# whose _socket module the installed interpreter leaves out (ADR 0001). So
# the interpreter is unpacked whole from the archive python.lock pins, its
# checksum checked first, into a scratch folder, and the tests run on that:
# the same build, with _socket and _ssl. Nothing of it is installed or kept.
set -eu

# shellcheck source=scripts/engine_python.sh
. "$(dirname "$0")/engine_python.sh"
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

version=$(awk '$1 == "python" { print $2 }' "$python_lock")
pinned=$(awk '$1 == "python" { print $3 }' "$python_lock")
archive="$engine/archives/$(basename "$(python_url python "$version")")"
[ "$(shasum -a 256 "$archive" | cut -d' ' -f1)" = "$pinned" ] ||
	{ echo "engine_sympy_tests: $archive is not the archive python.lock pins" >&2; exit 1; }
mkdir "$scratch/whole"
tar -xzf "$archive" -C "$scratch/whole"
python_framework=$scratch/whole/Python.xcframework
python_simulator=$python_framework/ios-arm64_x86_64-simulator
python_library=$(echo "$python_framework"/lib/python3*)
python_modules=$(echo "$python_simulator"/lib-arm64/python3*/lib-dynload)
[ -n "$(find "$python_modules" -name '_socket.*')" ] ||
	{ echo "engine_sympy_tests: the unpacked interpreter holds no _socket" >&2; exit 1; }

python_build "$scratch/python"
cp scripts/engine_sympy_tests_process.py "$scratch"
xcrun python3 -I -B scripts/engine_sympy_tests.py "$scratch" "$engine" xcrun simctl spawn --standalone \
	"$python_device" "$python_program" "$python_library" "$python_modules"
