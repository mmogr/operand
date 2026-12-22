#!/bin/sh
# For a scripts/check_engine_bundle.sh that passes a bundle carrying what it
# exists to refuse, or refuses one it exists to pass. Each plant changes a
# made-up bundle that holds only what the check reads: the standard library's
# folder with its site-packages, a Frameworks folder, and the Acknowledgements
# folder with each notice, the licences copied from what `make app-engine`
# installs, which runs first. Nothing is built.
set -eu

selftest=check_engine_bundle_selftest
root=$(cd "$(dirname "$0")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
bundle="$scratch/Operand.app"
install="$root/.build/python"
failed=0
make -C "$root" -s app-engine > "$scratch/install" 2>&1 || { cat "$scratch/install" >&2; exit 1; }

make_bundle() {
	rm -rf "$bundle"
	lib="$bundle/python/lib/python3.15"
	mkdir -p "$lib/site-packages/sympy/utilities" "$lib/site-packages/mpmath" "$lib/site-packages/bridge" \
		"$lib/json" "$lib/lib-dynload" "$bundle/Frameworks/_blake2.framework" "$bundle/Acknowledgements"
	# SymPy's own module of that name is not the tool.
	printf 'planted\n' > "$lib/site-packages/sympy/utilities/pytest.py"
	notices="$bundle/Acknowledgements"
	cp "$install"/python/Python.xcframework/lib/python3*/LICENSE.txt "$notices/CPython-LICENSE.txt"
	cp "$install"/sympy/sympy-*.dist-info/licenses/LICENSE "$notices/SymPy-LICENSE"
	cp "$install"/mpmath/mpmath-*.dist-info/LICENSE "$notices/mpmath-LICENSE"
	cp "$root/docs/python-licences.md" "$notices/"
	cp "$root"/SymPyEngine/Notices/* "$notices/"
}

# judge <expected> <what>: expects the check to fail on the bundle with a
# line holding <expected>, then makes the bundle afresh.
judge() {
	if "$root/scripts/check_engine_bundle.sh" "$bundle" > "$scratch/log" 2>&1; then
		echo "$selftest: the bundle check passed $2" >&2
		failed=1
	elif grep -Fq -- "$1" "$scratch/log"; then
		echo "the bundle check refuses $2"
	else
		echo "$selftest: the bundle check failed on $2 without a line holding: $1" >&2
		cat "$scratch/log" >&2
		failed=1
	fi
	make_bundle
}

make_bundle
if "$root/scripts/check_engine_bundle.sh" "$bundle" > "$scratch/log" 2>&1; then
	echo "the bundle check passes a bundle with SymPy's own sympy/utilities/pytest.py and every notice"
else
	echo "$selftest: the bundle check refused a bundle it is to pass:" >&2
	cat "$scratch/log" >&2
	failed=1
fi
lib="$bundle/python/lib/python3.15"
site="$lib/site-packages"

for tool in pytest _pytest pluggy hypothesis sortedcontainers; do
	mkdir -p "$site/$tool"
	judge "site-packages/$tool is a development tool" "the $tool package"
done
touch "$site/py.py"
judge "site-packages/py.py is a development tool" "pytest's py.py"
mkdir -p "$site/pytest-9.0.1.dist-info"
judge "pytest-9.0.1.dist-info is a development tool" "pytest's metadata alone"

# Test code, by its name.
for module in _testcapi _testinternalcapi _testbuffer _testclinic _testmultiphase _testimportmultiple _xxtestfuzz \
	_ctypes_test; do
	mkdir -p "$bundle/Frameworks/$module.framework"
	judge "Frameworks/$module.framework is test code" "the $module framework"
done
touch "$lib/lib-dynload/_testcapi.cpython-315-iphoneos.fwork"
judge "_testcapi.cpython-315-iphoneos.fwork is test code" "the stub of a test module"
for folder in test tests Tests testing idle_test; do
	mkdir -p "$lib/json/$folder"
	judge "json/$folder is test code" "a folder named $folder"
done
mkdir -p "$site/sympy/testing"
judge "site-packages/sympy/testing is test code" "sympy/testing"
mkdir -p "$site/bridge/tests"
judge "site-packages/bridge/tests is test code" "the bridge's tests"
for file in conftest.py isympy.py; do
	touch "$site/$file"
	judge "site-packages/$file is test code" "$file"
done

# What a phone has no use for.
for folder in idlelib tkinter ensurepip; do
	mkdir -p "$lib/$folder"
	judge "python3.15/$folder is what a phone has no use for" "$folder"
done
mkdir -p "$bundle/Frameworks/_socket.framework"
judge "_socket.framework is what a phone has no use for" "the _socket module"
touch "$lib/lib-dynload/_ssl.cpython-315-iphoneos.so"
judge "_ssl.cpython-315-iphoneos.so is what a phone has no use for" "the _ssl module"
rm -rf "$site"
judge "holds no python/lib/python3.*/site-packages" "no site-packages"

# The licences, compared whole.
rm "$bundle/Acknowledgements/SymPy-LICENSE"
judge "Acknowledgements/SymPy-LICENSE is not .build/python/sympy" "SymPy's licence left out"
printf 'planted\n' >> "$bundle/Acknowledgements/CPython-LICENSE.txt"
judge "Acknowledgements/CPython-LICENSE.txt is not .build/python/python" "CPython's licence with a line added"
sed -i '' '$d' "$bundle/Acknowledgements/mpmath-LICENSE"
judge "Acknowledgements/mpmath-LICENSE is not .build/python/mpmath" "mpmath's licence missing its last line"
printf 'planted\n' > "$bundle/Acknowledgements/python-licences.md"
judge "Acknowledgements/python-licences.md is not docs/python-licences.md whole" "the list of code built into CPython replaced"
rm "$bundle/Acknowledgements/OpenSSL-LICENSE.txt"
judge "Acknowledgements/OpenSSL-LICENSE.txt is not SymPyEngine/Notices/OpenSSL-LICENSE.txt" "OpenSSL's licence left out"
printf 'planted\n' >> "$bundle/Acknowledgements/Expat-COPYING"
judge "Acknowledgements/Expat-COPYING is not SymPyEngine/Notices/Expat-COPYING" "Expat's licence changed in the bundle"

# A committed notice that is not the file as fetched: the check reads the
# notices beside it, so the plant is in a copy of the scripts, the notices,
# the doc and the install's licences.
copy="$scratch/copy"
mkdir -p "$copy/scripts" "$copy/SymPyEngine" "$copy/docs" "$copy/.build"
cp "$root/scripts/check_engine_bundle.sh" "$copy/scripts/"
cp -R "$root/SymPyEngine/Notices" "$copy/SymPyEngine/"
cp "$root/docs/python-licences.md" "$copy/docs/"
ln -s "$install" "$copy/.build/python"
printf 'planted\n' >> "$copy/SymPyEngine/Notices/libffi-LICENSE"
cp "$copy/SymPyEngine/Notices/libffi-LICENSE" "$bundle/Acknowledgements/"
if "$copy/scripts/check_engine_bundle.sh" "$bundle" > "$scratch/log" 2>&1; then
	echo "$selftest: the bundle check passed a committed notice changed from the file as fetched" >&2
	failed=1
elif grep -Fq "SymPyEngine/Notices/libffi-LICENSE is not the file sources.txt records as fetched" "$scratch/log"; then
	echo "the bundle check refuses a committed notice changed from the file as fetched"
else
	echo "$selftest: the bundle check failed on a changed committed notice without naming it:" >&2
	cat "$scratch/log" >&2
	failed=1
fi

if [ "$failed" = 0 ]; then
	echo "$selftest: every plant was judged as it is to be"
fi
exit "$failed"
