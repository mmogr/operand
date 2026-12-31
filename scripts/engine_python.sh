#!/bin/sh
# How the Mac runs the interpreter python.lock pins: the simulator half of its
# XCframework, through the small program scripts/engine_python.c, by `simctl
# spawn --standalone`, which needs a simulator to be installed and does not
# need it booted. simctl's help marks that option deprecated; without it the
# simulator would have to be booted first. Sourced, after `make
# engine-bootstrap`, by the scripts that run it, and by those of the app's
# build with ENGINE_DIR=.build/python, where `make app-engine` installs.

# shellcheck source=scripts/python.sh
. "$(dirname "$0")/python.sh"
cd "$tools_root" || exit 1
engine=${ENGINE_DIR:-.build/engine}
case "$engine" in /*) ;; *) engine="$tools_root/$engine" ;; esac
python_framework=$engine/python/Python.xcframework
python_simulator=$python_framework/ios-arm64_x86_64-simulator
python_library=$(echo "$python_framework"/lib/python3*)
python_modules=$(echo "$python_simulator"/lib-arm64/python3*/lib-dynload)

# python_build <file>: builds the program, and sets python_device to a
# simulator to run it in. Any will do, as nothing in it is used but its
# system's libraries.
python_build() {
	python_program=$1
	python_device=$(xcrun simctl list devices available -j | xcrun python3 -I -c '
import json, sys
found = json.load(sys.stdin)["devices"]
print(next((one["udid"] for runtime in sorted(found, reverse=True) if ".iOS-" in runtime for one in found[runtime]), ""))')
	[ -n "$python_device" ] || { echo "engine_python: no iOS simulator is installed, and the interpreter runs in one" >&2; return 1; }
	xcrun --sdk iphonesimulator clang -Wall -Werror -target arm64-apple-ios17.0-simulator \
		-F "$python_simulator" -framework Python -Wl,-rpath,"$python_simulator" -o "$python_program" scripts/engine_python.c
}

# python_run <arguments>: runs the program python_build built.
python_run() {
	xcrun simctl spawn --standalone "$python_device" "$python_program" "$python_library" "$python_modules" "$@"
}
