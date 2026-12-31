#!/bin/sh
# Run by the app's build phase in Xcode, after `make app-engine`. With the
# build script that comes in the interpreter's archive, copies the standard
# library of the Python.xcframework in .build/python into the app's `python`
# folder, turns each binary module into a framework and signs it; then copies
# SymPy, mpmath and the bridge as the app's site-packages. It leaves out test
# code, by the names scripts/check_engine_bundle.sh refuses, such as the
# _testcapi module, idle_test and sympy/testing, which SymPy imports only
# for its own tests; and idlelib, tkinter, ensurepip and _remote_debugging.
# Each source goes in with its bytecode (scripts/engine_bytecode.sh): the
# standard library's, SymPy's and mpmath's as `make app-engine` made it, or
# made here where it is not, and the bridge's made in every build from the
# copy in the app, so a change to the bridge is never run from old bytecode.
# It puts in the app's privacy manifest and the interpreter's, which has none of
# its own (docs/release.md). Into the app's
# Acknowledgements folder it copies the licences of CPython, SymPy and mpmath
# from what was installed, docs/python-licences.md with the notices in
# SymPyEngine/Notices of the code built into CPython, the app's own LICENSE,
# and the list of them all that the Licences screen reads
# (scripts/carried.py). Then the bundle check fails the build on a bundle that
# carries what it refuses.
set -eu

scripts="$PROJECT_DIR/../scripts"
install=../.build/python
framework=$install/python/Python.xcframework
# The script is in the archive python.lock pins, verified before it was
# unpacked.
# shellcheck source=/dev/null
. "$PROJECT_DIR/$framework/build/utils.sh"
# leave_out <folder>: takes test code, by name, out of <folder>.
leave_out() {
	find "$1" \( -name '_test*' -o -name '_xxtest*' -o -name '*_test' -o -name '*_test.*' \
		-o -type d \( -name test -o -name tests -o -name Tests -o -name testing \) \
		-o -name 'conftest.*' -o -name 'isympy.*' \) -prune -exec rm -rf {} +
}

export ENGINE_DIR="$PROJECT_DIR/$install"
"$scripts/engine_bytecode.sh"

# The standard library, less test code and what a phone has no use for:
# pip's wheel, which ensurepip installs from, carries packages of its own.
# Taken out before its binary modules are made frameworks, and any framework
# an earlier build made of one is taken out too.
install_stdlib "$framework"
for stdlib in "$CODESIGNING_FOLDER_PATH"/python/lib/python3.*; do break; done
leave_out "$stdlib"
rm -rf "$stdlib/idlelib" "$stdlib/tkinter" "$stdlib/ensurepip" "$stdlib"/lib-dynload/_remote_debugging.* \
	"$CODESIGNING_FOLDER_PATH/Frameworks/_remote_debugging.framework"
leave_out "$CODESIGNING_FOLDER_PATH/Frameworks"
process_dylibs "$framework" "python/lib/${stdlib##*/}/lib-dynload"

# Each manifest is beside the code it is of. The interpreter's is put in after
# Xcode signed its framework, so that is signed again, as utils.sh signs one.
python="$CODESIGNING_FOLDER_PATH/Frameworks/Python.framework"
cp "$PROJECT_DIR/PrivacyInfo.xcprivacy" "$CODESIGNING_FOLDER_PATH/"
cp "$PROJECT_DIR/Python.xcprivacy" "$python/PrivacyInfo.xcprivacy"
# shellcheck disable=SC2086 # the flags are words, as utils.sh has them
/usr/bin/codesign --force --sign "$EXPANDED_CODE_SIGN_IDENTITY" ${OTHER_CODE_SIGN_FLAGS:-} -o runtime \
	--timestamp=none --preserve-metadata=identifier,entitlements,flags --generate-entitlement-der "$python"

packages="$CODESIGNING_FOLDER_PATH/app_packages"
rm -rf "$packages"
mkdir -p "$packages"
for package in sympy mpmath; do
	rsync -a --exclude .sha256 --exclude .bytecode "$PROJECT_DIR/$install/$package/" "$packages/"
done
rsync -a --exclude __pycache__ "$PROJECT_DIR/../bridge" "$packages/"
leave_out "$packages"
"$scripts/engine_bytecode.sh" "$packages/bridge"
install_site_packages "$framework" app_packages

notices="$CODESIGNING_FOLDER_PATH/Acknowledgements"
rm -rf "$notices"
mkdir -p "$notices"
cp "$PROJECT_DIR/$framework"/lib/python3*/LICENSE.txt "$notices/CPython-LICENSE.txt"
cp "$PROJECT_DIR/$install"/sympy/sympy-*.dist-info/licenses/LICENSE "$notices/SymPy-LICENSE"
cp "$PROJECT_DIR/$install"/mpmath/mpmath-*.dist-info/LICENSE "$notices/mpmath-LICENSE"
cp "$PROJECT_DIR/../docs/python-licences.md" "$notices/"
cp "$PROJECT_DIR"/../SymPyEngine/Notices/* "$notices/"
cp "$PROJECT_DIR/../LICENSE" "$notices/Operand-LICENSE"
xcrun python3 -I "$scripts/carried.py" list > "$notices/carried.json"

"$scripts/check_engine_bundle.sh" "$CODESIGNING_FOLDER_PATH"
