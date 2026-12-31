#!/bin/sh
# For a scripts/check_engine_bundle.sh that passes a bundle carrying what it
# exists to refuse, or refuses one it exists to pass. Each plant changes a
# made-up bundle that holds only what the check reads: the standard library's
# folder with its site-packages, a Frameworks folder, and the Acknowledgements
# folder with each notice, the licences copied from what `make app-engine`
# installs, which runs first, and the list of them; the editor's font; a
# program and libraries, a line of C each, that import what the app's do; and a
# module of the standard library, of SymPy and of the bridge, with its bytecode.
set -eu

selftest=check_engine_bundle_selftest
root=$(cd "$(dirname "$0")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
bundle="$scratch/Operand.app"
install="$root/.build/python"
failed=0
make -C "$root" -s app-engine > "$scratch/install" 2>&1 || { cat "$scratch/install" >&2; exit 1; }

# library <file> <functions>: a library that imports each of <functions>.
library() {
	made=$1
	shift
	for function; do
		printf 'extern void %s(void);\nvoid use_%s(void) { %s(); }\n' "$function" "$function" "$function"
	done | xcrun clang -x c -w -fno-builtin -dynamiclib -Wl,-undefined,dynamic_lookup -o "$made" -
}
library "$scratch/Operand" malloc
library "$scratch/Python" stat fstat mach_absolute_time statfs fstatfs

# The sources of the made-up bundle, compiled once, as the app's are.
python="$scratch/sources"
mkdir -p "$python/bridge" "$python/sympy/utilities" "$python/json"
for package in bridge json; do
	printf 'planted = 1\n' > "$python/$package/__init__.py"
done
printf 'planted = 1\n' > "$python/sympy/utilities/pytest.py"
ENGINE_DIR="$install" "$root/scripts/engine_bytecode.sh" "$python" > "$scratch/log" 2>&1 || { cat "$scratch/log" >&2; exit 1; }

make_bundle() {
	rm -rf "$bundle"
	lib="$bundle/python/lib/python3.15"
	mkdir -p "$lib/site-packages/mpmath" "$lib/lib-dynload" "$bundle/Frameworks/_blake2.framework" "$bundle/Acknowledgements"
	# SymPy's own module of the name pytest is not the tool.
	cp -R "$python/sympy" "$python/bridge" "$lib/site-packages/"
	cp -R "$python/json" "$lib/"
	notices="$bundle/Acknowledgements"
	cp "$install"/python/Python.xcframework/lib/python3*/LICENSE.txt "$notices/CPython-LICENSE.txt"
	cp "$install"/sympy/sympy-*.dist-info/licenses/LICENSE "$notices/SymPy-LICENSE"
	cp "$install"/mpmath/mpmath-*.dist-info/LICENSE "$notices/mpmath-LICENSE"
	cp "$root/docs/python-licences.md" "$notices/"
	cp "$root"/SymPyEngine/Notices/* "$notices/"
	cp "$root/LICENSE" "$notices/Operand-LICENSE"
	xcrun python3 -I "$root/scripts/carried.py" list > "$notices/carried.json"
	mkdir -p "$bundle/Operand_Editor.bundle" "$bundle/Frameworks/Python.framework"
	cp "$root"/Sources/Editor/Resources/* "$bundle/Operand_Editor.bundle/"
	cp "$scratch/Operand" "$bundle/"
	cp "$scratch/Python" "$bundle/Frameworks/Python.framework/"
	cp "$root/App/PrivacyInfo.xcprivacy" "$bundle/"
	cp "$root/App/Python.xcprivacy" "$bundle/Frameworks/Python.framework/PrivacyInfo.xcprivacy"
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
mkdir -p "$bundle/Frameworks/_remote_debugging.framework"
judge "_remote_debugging.framework is what a phone has no use for" "the _remote_debugging module"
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

# What is carried and not in the list the Licences screen shows.
printf 'planted\n' > "$bundle/Acknowledgements/Planted-LICENSE"
judge "Acknowledgements/Planted-LICENSE is carried and not listed" "a licence that is not listed"
mkdir -p "$site/numpy"
judge "site-packages/numpy is carried and not listed" "a package that is not listed"
mkdir -p "$site/sympy-0.0.1.dist-info"
judge "site-packages/sympy-0.0.1.dist-info is carried and not listed" "a SymPy of another version than the pin's"
mkdir -p "$bundle/Frameworks/Planted.framework"
judge "Frameworks/Planted.framework is carried and not listed" "a framework of neither CPython nor the app"
mkdir -p "$bundle/Operand_AppUI.bundle"
printf 'planted\n' > "$bundle/Operand_AppUI.bundle/Planted.ttf"
judge "Operand_AppUI.bundle/Planted.ttf is carried and not listed" "a font that is not listed"
sed -i '' 's/1\.14\.0/1.13.0/' "$bundle/Acknowledgements/carried.json"
judge "Acknowledgements/carried.json is not what scripts/carried.py lists" "a list with a version that is not the pin's"
rm "$bundle/Acknowledgements/carried.json"
judge "Acknowledgements/carried.json is not what scripts/carried.py lists" "no list"
sed -i '' '$d' "$bundle/Acknowledgements/Operand-LICENSE"
judge "Acknowledgements/Operand-LICENSE is not LICENSE whole" "the app's own licence missing its last line"
printf 'Copyright \251 planted\n' > "$bundle/Acknowledgements/SymPy-LICENSE"
judge "Acknowledgements/SymPy-LICENSE is not text in UTF-8" "a licence the screen cannot read"
rm "$bundle/Operand_Editor.bundle/OFL.txt"
judge "Operand_Editor.bundle/OFL.txt is listed, and is not in the bundle" "the font's licence left out"

# What is used and has no reason in the manifest beside it.
manifest="$bundle/Frameworks/Python.framework/PrivacyInfo.xcprivacy"
rm "$bundle/PrivacyInfo.xcprivacy"
judge "the app has no PrivacyInfo.xcprivacy" "an app with no privacy manifest"
rm "$manifest"
judge "Python.framework/Python uses fstat, and Frameworks/Python.framework/PrivacyInfo.xcprivacy gives no reason for FileTimestamp" \
	"an interpreter with no manifest of its own, beside an app that has one"
plutil -remove NSPrivacyAccessedAPITypes.1 "$manifest"
judge "Python uses mach_absolute_time, and Frameworks/Python.framework/PrivacyInfo.xcprivacy gives no reason for SystemBootTime" \
	"an interpreter's clock with no reason"
library "$bundle/Operand" stat
judge "Operand uses stat, and PrivacyInfo.xcprivacy gives no reason for FileTimestamp" "a use in the app's own code with no reason"
library "$bundle/Operand" statvfs
judge "Operand uses statvfs, and PrivacyInfo.xcprivacy gives no reason for DiskSpace" "the app's code asking the disk's space"
library "$bundle/Frameworks/Python.framework/Python" stat mach_absolute_time statvfs
judge "Python uses statvfs, and" "an interpreter that asks the disk's space by a call it did not have"
mkdir -p "$bundle/Frameworks/_planted.framework"
library "$bundle/Frameworks/_planted.framework/_planted" lstat
judge "_planted uses lstat, and Frameworks/_planted.framework/PrivacyInfo.xcprivacy gives no reason for FileTimestamp" \
	"a binary module of Python with no manifest"
# objc <line>: the app's program, in Objective-C, holding <line>.
objc() {
	printf '#import <Foundation/Foundation.h>\n%s\n' "$1" |
		xcrun clang -x objective-c -w -dynamiclib -framework Foundation -o "$bundle/Operand" -
}
objc 'id planted(void) { return [NSUserDefaults standardUserDefaults]; }'
judge "gives no reason for UserDefaults" "the user defaults with no reason"
objc 'double planted(void) { return NSProcessInfo.processInfo.systemUptime; }'
judge "Operand uses systemUptime, and" "a clock read by a method's name with no reason"
objc 'id planted(void) { return NSURLContentModificationDateKey; }'
judge "Operand uses _NSURLContentModificationDateKey, and" "a file's date read by a key with no reason"
objc 'id planted(id mode) { return [[mode class] activeInputModes]; }
@interface Planted : NSObject
+ (id)activeInputModes;
@end'
judge "gives no reason for ActiveKeyboards" "the active keyboards with no reason"
library "$bundle/Frameworks/Python.framework/Python" stat
judge "gives a reason for SystemBootTime, which nothing beside it uses" "a reason for what is not used"
plutil -insert NSPrivacyCollectedDataTypes.0 -json '{"NSPrivacyCollectedDataType": "planted"}' "$manifest"
judge "Frameworks/Python.framework/PrivacyInfo.xcprivacy says data is collected: planted" "a library's manifest that says data is collected"
printf 'import shutil\nshutil.disk_usage("/")\n' > "$site/bridge/planted.py"
judge "site-packages/bridge/planted.py names disk_usage" "Python that asks the disk's space, which the interpreter's manifest gives no reason for"

# Bytecode the interpreter would not take, or would run for another source.
# plant <what> <bytes>: writes <bytes>, in printf's octal, over those of the
# bridge's bytecode from byte <what> of it.
bytecode="$site/bridge/__pycache__/__init__.cpython-315.pyc"
plant() {
	# The bytes are printf's own form.
	# shellcheck disable=SC2059
	printf "$2" | dd of="$bytecode" bs=1 seek="$1" conv=notrunc 2> /dev/null
}
rm "$bytecode"
judge "site-packages/bridge/__init__.py has no bytecode" "a source whose bytecode is missing"
rm "$lib/json/__pycache__/__init__.cpython-315.pyc"
judge "python3.15/json/__init__.py has no bytecode" "a source of the standard library whose bytecode is missing"
printf 'planted = 2\n' > "$site/bridge/__init__.py"
judge "site-packages/bridge/__init__.py has bytecode made from another source" "a source changed since its bytecode was made"
plant 0 '\001'
judge "site-packages/bridge/__init__.py has bytecode of another version of Python" "bytecode of another version"
plant 4 '\003'
judge "site-packages/bridge/__init__.py has bytecode that is not marked unchecked-hash" "bytecode the interpreter would compare with its source"
plant 4 '\000'
judge "site-packages/bridge/__init__.py has bytecode that is not marked unchecked-hash" "bytecode that counts by its source's date"
: > "$bytecode"
judge "site-packages/bridge/__init__.py has bytecode that is cut short" "an empty file for bytecode"
cp "$bytecode" "$site/bridge/__pycache__/__init__.cpython-315.opt-1.pyc"
judge "bridge/__pycache__/__init__.cpython-315.opt-1.pyc is bytecode the interpreter never reads" "bytecode for Python's -O"
cp "$bytecode" "$site/bridge/__pycache__/gone.cpython-315.pyc"
judge "bridge/__pycache__/gone.cpython-315.pyc is bytecode the interpreter never reads" "bytecode whose source is gone"

# What the check reads beside it, changed: a committed notice that is not the
# file as fetched, and pins and lists that do not agree. The plants are in a
# copy of what it reads.
copy="$scratch/copy"
make_copy() {
	rm -rf "$copy"
	mkdir -p "$copy/scripts" "$copy/SymPyEngine" "$copy/docs" "$copy/.build" "$copy/Sources/Editor" "$copy/App/Operand.xcodeproj"
	cp "$root/scripts/check_engine_bundle.sh" "$root/scripts/carried.py" \
		"$root/scripts/privacy.py" "$root/scripts/tree.py" "$root/scripts/tools.sh" "$root/scripts/python.sh" \
		"$root/scripts/engine_python.sh" "$root/scripts/engine_python.c" "$root/scripts/engine_bytecode.py" "$copy/scripts/"
	cp -R "$root/SymPyEngine/Notices" "$copy/SymPyEngine/"
	cp -R "$root/Sources/Editor/Resources" "$copy/Sources/Editor/"
	cp -R "$root/Config" "$root/LICENSE" "$root/Package.swift" "$root/python.lock" "$copy/"
	cp "$root/App/Operand.xcodeproj/project.pbxproj" "$copy/App/Operand.xcodeproj/"
	cp "$root/docs/python-licences.md" "$copy/docs/"
	ln -s "$install" "$copy/.build/python"
}

# judge_copy <expected> <what>: the same as judge, for the check in the copy.
judge_copy() {
	if "$copy/scripts/check_engine_bundle.sh" "$bundle" > "$scratch/log" 2>&1; then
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
	make_copy
}

make_copy
printf 'planted\n' >> "$copy/SymPyEngine/Notices/libffi-LICENSE"
cp "$copy/SymPyEngine/Notices/libffi-LICENSE" "$bundle/Acknowledgements/"
judge_copy "SymPyEngine/Notices/libffi-LICENSE is not the file sources.txt records as fetched" \
	"a committed notice changed from the file as fetched"
sed -i '' 's/^python [^ ]*/python 3.99.0/' "$copy/python.lock"
judge_copy "docs/python-licences.md is not of CPython 3.99.0" "a python pin moved without the list of what is built into it"
sed -i '' 's/^Expat-COPYING R_2_11_0/Expat-COPYING R_2_10_0/' "$copy/SymPyEngine/Notices/sources.txt"
judge_copy "SymPyEngine/Notices/Expat-COPYING was fetched at R_2_10_0" "a notice fetched from another version than is built in"
# The backticks are the table's own.
# shellcheck disable=SC2016
sed -i '' 's/^| Expat |.*/&\
| Planted | `_planted` | 1.0 | here | MIT | here |/' "$copy/docs/python-licences.md"
judge_copy "docs/python-licences.md has Planted, which has 0 notices" "a project built into CPython with no notice"
sed -i '' '/^| Expat |/d' "$copy/docs/python-licences.md"
judge_copy "SymPyEngine/Notices/Expat-COPYING is of nothing" "a notice of a project that is not in the table"
sed -i '' 's|^    targets: \[|    dependencies: [.package(url: "https://planted.invalid", from: "1.0.0")],\
&|' "$copy/Package.swift"
judge_copy "Package.swift takes a package from elsewhere" "a Swift package from elsewhere"

if [ "$failed" = 0 ]; then
	echo "$selftest: every plant was judged as it is to be"
fi
exit "$failed"
