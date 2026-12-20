#!/bin/sh
# For a pin in python.lock written from an archive nobody verified. Runs a
# copy of scripts/pin_python.sh in a scratch folder, with a stand-in curl
# first on PATH that serves a made-up download, and expects it to leave
# python.lock as it was for an error page, an empty download, a failed
# download, a wheel or an interpreter archive without the file
# scripts/python.sh names for it, and a line it cannot read back, such as one
# whose licence holds a space; to refuse a name new to python.lock given
# no licence; and to write the line, keeping the licence, for an archive that
# holds the file. Nothing is downloaded.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
mkdir -p "$scratch/tree/scripts" "$scratch/bin" "$scratch/files"
cp "$root/scripts/pin_python.sh" "$root/scripts/python.sh" "$root/scripts/tools.sh" "$scratch/tree/scripts/"
cp "$root/python.lock" "$scratch/lock"
failed=0

# The stand-in curl copies SERVED to the file it is given (an empty file
# when SERVED is empty) and exits STATUS.
cat > "$scratch/bin/curl" <<'CURL'
#!/bin/sh
while [ $# -gt 0 ]; do [ "$1" = -o ] && out=$2; shift; done
: > "$out"
[ -z "$SERVED" ] || cp "$SERVED" "$out"
exit "$STATUS"
CURL
chmod +x "$scratch/bin/curl"
printf '<html>Not Found</html>\n' > "$scratch/files/page"
mkdir -p "$scratch/files/empty" "$scratch/files/wheel/sympy" "$scratch/files/framework/Python.xcframework/build"
echo planted > "$scratch/files/empty/README"
echo planted > "$scratch/files/wheel/sympy/__init__.py"
echo planted > "$scratch/files/framework/Python.xcframework/build/utils.sh"
(cd "$scratch/files/empty" && zip -q -r ../without.whl . && tar -czf ../without.tar.gz .)
(cd "$scratch/files/wheel" && zip -q -r ../with.whl .)
(cd "$scratch/files/framework" && tar -czf ../with.tar.gz .)

# pin <expect> <what> <served> <status> <arguments>...
pin() {
	expect=$1
	what=$2
	served=$3
	status=$4
	shift 4
	cp "$scratch/lock" "$scratch/tree/python.lock"
	if SERVED=$served STATUS=$status PATH="$scratch/bin:$PATH" "$scratch/tree/scripts/pin_python.sh" "$@" > "$scratch/log" 2>&1; then
		got=pass
	else
		got=fail
	fi
	if [ "$got" != "$expect" ]; then
		echo "pin_python_selftest: pin_python.sh should $expect on $what:" >&2
		cat "$scratch/log" >&2
		failed=1
	elif [ "$got" = fail ] && ! cmp -s "$scratch/lock" "$scratch/tree/python.lock"; then
		echo "pin_python_selftest: pin_python.sh changed python.lock on $what" >&2
		failed=1
	elif [ -e "$scratch/tree/python.lock.new" ]; then
		echo "pin_python_selftest: pin_python.sh left python.lock.new on $what" >&2
		failed=1
	else
		echo "pin_python: $got on $what"
	fi
}

# expect_line <line>: python.lock holds <line>, written by the last pin.
expect_line() {
	if grep -qx "$1" "$scratch/tree/python.lock"; then
		echo "pin_python: writes the line $1"
	else
		echo "pin_python_selftest: python.lock does not hold the line $1:" >&2
		cat "$scratch/tree/python.lock" >&2
		failed=1
	fi
}

pin fail "an error page from a curl that exited 0" "$scratch/files/page" 0 sympy 9.9.9
pin fail "an empty download from a curl that exited 0" "" 0 sympy 9.9.9
pin fail "a curl that failed" "" 22 sympy 9.9.9
pin fail "a wheel without the package" "$scratch/files/without.whl" 0 sympy 9.9.9
pin fail "an interpreter archive without the framework's build script" "$scratch/files/without.tar.gz" 0 python 9.9.9
pin fail "a name scripts/python.sh does not know" "$scratch/files/with.whl" 0 numpy 9.9.9 BSD-3-Clause
pin fail "a licence with a space, which python.lock cannot read back" "$scratch/files/with.whl" 0 sympy 9.9.9 "BSD 3-Clause"
pin pass "a wheel with the package" "$scratch/files/with.whl" 0 sympy 9.9.9
expect_line "sympy 9.9.9 $(shasum -a 256 "$scratch/files/with.whl" | cut -d' ' -f1) BSD-3-Clause"
pin pass "an interpreter archive with the framework's build script" "$scratch/files/with.tar.gz" 0 python 9.9.9
expect_line "python 9.9.9 $(shasum -a 256 "$scratch/files/with.tar.gz" | cut -d' ' -f1) PSF-2.0"
grep -v '^sympy ' "$root/python.lock" > "$scratch/lock"
pin fail "a name new to python.lock with no licence" "$scratch/files/with.whl" 0 sympy 9.9.9
pin pass "a name new to python.lock with its licence" "$scratch/files/with.whl" 0 sympy 9.9.9 BSD-3-Clause

exit "$failed"
