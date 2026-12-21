#!/bin/sh
# Run by the engine trial's build phase in Xcode, after `make
# engine-bootstrap`. With the build script that comes in the interpreter's
# archive, copies the standard library of the Python.xcframework in
# .build/engine into the app's `python` folder, turns each binary module into
# a framework and signs it; then installs SymPy and mpmath, the trial's
# requests and the module that runs them as the app's site-packages.
set -eu

engine=../.build/engine
framework=$engine/python/Python.xcframework
# The script is in the archive python.lock pins, verified before it was
# unpacked.
# shellcheck source=/dev/null
. "$PROJECT_DIR/$framework/build/utils.sh"
install_python "$framework"
rm -rf "$CODESIGNING_FOLDER_PATH/app_packages"
for package in sympy mpmath; do
	rsync -a --exclude .sha256 --exclude .bytecode "$PROJECT_DIR/$engine/$package/" "$CODESIGNING_FOLDER_PATH/app_packages/"
done
cp "$PROJECT_DIR/Python/trial.py" "$PROJECT_DIR/../fixtures/trial.json" "$CODESIGNING_FOLDER_PATH/app_packages/"
install_site_packages "$framework" app_packages
