#!/bin/sh
# For a `make engine-bootstrap` that installs the engine trial's interpreter,
# SymPy or mpmath from an archive nobody verified, or that leaves in what it
# says it leaves out. Each plant installs into the fixture
# scripts/selftest_fixture.sh builds, with a stand-in curl first on PATH
# where it downloads, and `make engine-bootstrap` must fail naming it: a
# checksum of zeros, a downloaded archive whose checksum differs, a download
# that failed while curl exited 0, a python.lock without one of the three
# while all three archives are present, an interpreter archive without one
# of the things the install expects to leave out, and one with a second
# _ssl outside lib-dynload. Then made-up archives,
# pinned, must install with no download and without what the install leaves
# out, be found installed on a second run, and be installed afresh when a pin
# changes; and a made-up archive pinned under another checksum must leave
# nothing unpacked. No plant downloads anything.
set -eu

selftest=install_python_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"
# shellcheck source=scripts/python.sh
. "$root/scripts/python.sh"
engine="$fixture/.build/engine"

# stand_in_curl <status> <body>: a curl that writes <body> (an empty file if
# empty) to the file it is given and exits <status>. .build is ignored, so a
# reset of the fixture keeps it; each plant starts with no engine installed.
stand_in_curl() {
	rm -rf "$engine"
	mkdir -p "$fixture/bin"
	cat > "$fixture/bin/curl" <<CURL
#!/bin/sh
while [ \$# -gt 0 ]; do [ "\$1" = -o ] && out=\$2; shift; done
: > "\$out"
[ -z "$2" ] || printf '%s\n' '$2' > "\$out"
exit $1
CURL
	chmod +x "$fixture/bin/curl"
}

stand_in_curl 22 ''
edit python.lock '^(sympy [0-9.]+ )[0-9a-f]{64}' '\g<1>0000000000000000000000000000000000000000000000000000000000000000'
judge engine-bootstrap 'python\.lock: the checksum for sympy is zeros' "a checksum of zeros"

stand_in_curl 22 ''
mkdir -p "$engine/archives"
tools_pins "$fixture/python.lock" python_url | while read -r name version _; do
	echo planted > "$engine/archives/$(basename "$(python_url "$name" "$version")")"
done
judge engine-bootstrap 'install_python: .* has checksum [0-9a-f]{64}, and python\.lock pins' "an archive whose checksum differs"
stand_in_curl 0 '<html>Not Found</html>'
judge engine-bootstrap 'install_python: .* has checksum [0-9a-f]{64}, and python\.lock pins' "an error page from a curl that exited 0"
stand_in_curl 0 ''
judge engine-bootstrap 'install_python: could not download' "an empty download from a curl that exited 0"
stand_in_curl 22 ''
judge engine-bootstrap 'install_python: could not download' "a curl that failed"

# Made-up archives, already downloaded and pinned by their checksums. The
# interpreter's holds each thing the install leaves out, and one module it
# keeps; python-without-<thing>.tar.gz lacks that one thing.
made="$scratch/made"
framework="$made/python/Python.xcframework"
dynload="$framework/ios-arm64/lib-arm64/python3.15/lib-dynload"
mkdir -p "$framework/build" "$made/python/testbed" "$framework/lib/python3.15/test" "$dynload" \
	"$made/sympy/sympy" "$made/mpmath/mpmath" "$made/sympy2/sympy"
for file in "$framework/build/utils.sh" "$made/python/testbed/planted" "$framework/lib/python3.15/test/planted.py" \
	"$made/sympy/sympy/__init__.py" "$made/mpmath/mpmath/__init__.py" "$made/sympy2/sympy/__init__.py" \
	"$made/sympy2/sympy/second"; do
	echo planted > "$file"
done
for module in _socket _ssl _json; do
	echo planted > "$dynload/$module.cpython-315-iphoneos.so"
done
echo planted > "$dynload/_ssl.xcprivacy"
(cd "$made/python" && tar -czf ../python.tar.gz .)
for thing in testbed test _socket _ssl; do
	rm -rf "$scratch/variant" && mkdir "$scratch/variant" && tar -xzf "$made/python.tar.gz" -C "$scratch/variant"
	case "$thing" in
	testbed) rm -rf "$scratch/variant/testbed" ;;
	test) rm -rf "$scratch/variant/Python.xcframework/lib/python3.15/test" ;;
	*) rm -f "$scratch/variant/Python.xcframework/ios-arm64/lib-arm64/python3.15/lib-dynload/$thing".* ;;
	esac
	(cd "$scratch/variant" && tar -czf "$made/python-without-$thing.tar.gz" .)
done
(cd "$made/sympy" && zip -q -r ../sympy.whl .)
(cd "$made/sympy2" && zip -q -r ../sympy2.whl .)
(cd "$made/mpmath" && zip -q -r ../mpmath.whl .)
# A made-up wheel for each development tool python.lock pins as well.
for name in $python_known; do
	case "$name" in python | sympy | mpmath) continue ;; esac
	mkdir -p "$made/$name/$name"
	: > "$made/$name/$name/__init__.py"
	(cd "$made/$name" && zip -q -r "../$name.whl" .)
done
# made_up <python archive>: pins the made-up archives in the fixture's
# python.lock, and puts each where the install looks for one already
# downloaded, with a curl that fails, so nothing is downloaded.
made_up() {
	stand_in_curl 22 ''
	mkdir -p "$engine/archives"
	: > "$fixture/python.lock"
	for name in $python_known; do
		archive="$made/$name.whl"
		[ "$name" != python ] || archive=$1
		echo "$name 9.9.9 $(shasum -a 256 "$archive" | cut -d' ' -f1) BSD-3-Clause" >> "$fixture/python.lock"
		cp "$archive" "$engine/archives/$(basename "$(python_url "$name" 9.9.9)")"
	done
}
# bootstrap <log>: runs `make engine-bootstrap` on the fixture into <log>.
bootstrap() {
	PATH="$fixture/bin:$PATH" make -C "$fixture" -s engine-bootstrap > "$1" 2>&1
}

# With every archive present, a name missing from python.lock is the only
# reason to fail.
made_up "$made/python.tar.gz"
edit python.lock '^mpmath .*\n' ''
judge engine-bootstrap 'install_python: scripts/python\.sh lists mpmath, and python\.lock pins no version of it' "mpmath taken out of python.lock, with the archives present"
for thing in testbed test _socket _ssl; do
	made_up "$made/python-without-$thing.tar.gz"
	what=$thing
	[ "$thing" != test ] || what="test suite"
	judge engine-bootstrap "install_python: the interpreter's archive holds no .* where it is expected" "an interpreter archive without its $what, which the install expects to leave out"
done

# A second copy of _ssl outside lib-dynload, where the removal does not look.
rm -rf "$scratch/variant" && mkdir "$scratch/variant" && tar -xzf "$made/python.tar.gz" -C "$scratch/variant"
echo planted > "$scratch/variant/Python.xcframework/ios-arm64/_ssl.cpython-315-iphoneos.so"
(cd "$scratch/variant" && tar -czf "$made/python-with-second-ssl.tar.gz" .)
made_up "$made/python-with-second-ssl.tar.gz"
judge engine-bootstrap 'install_python: a _socket or _ssl module is still in the install' "an interpreter archive with a second _ssl outside lib-dynload"

made_up "$made/python.tar.gz"
kept="$engine/python/Python.xcframework/ios-arm64/lib-arm64/python3.15/lib-dynload/_json.cpython-315-iphoneos.so"
if ! bootstrap "$scratch/log" || ! bootstrap "$scratch/again"; then
	echo "$selftest: make engine-bootstrap failed on the made-up archives, already downloaded:" >&2
	cat "$scratch/log" "$scratch/again" >&2
	failed=1
elif [ -n "$(cd "$engine" && find . -name testbed -o -name test -o -name '_socket.*' -o -name '_ssl.*')" ] ||
	[ ! -f "$kept" ] || [ ! -f "$engine/sympy/sympy/__init__.py" ] || [ ! -f "$engine/mpmath/mpmath/__init__.py" ]; then
	echo "$selftest: the install of the made-up archives left something in or out that it should not have" >&2
	failed=1
elif [ "$(grep -c 'is installed$' "$scratch/again")" != "$(echo "$python_known" | wc -w | tr -d ' ')" ]; then
	echo "$selftest: a second make engine-bootstrap did not find each archive installed:" >&2
	cat "$scratch/again" >&2
	failed=1
else
	echo "make engine-bootstrap installs the archives with no download, without the testbed, the test suite, _socket and _ssl, and finds them installed again"
fi
# A pin changed after a good install is installed afresh, not taken as
# installed on the folder already there.
sed "s/^sympy .*/sympy 9.9.9 $(shasum -a 256 "$made/sympy2.whl" | cut -d' ' -f1) BSD-3-Clause/" "$fixture/python.lock" > "$scratch/lock"
cp "$scratch/lock" "$fixture/python.lock"
cp "$made/sympy2.whl" "$engine/archives/$(basename "$(python_url sympy 9.9.9)")"
if bootstrap "$scratch/log" && grep -q 'sympy 9.9.9 installed$' "$scratch/log" && [ -f "$engine/sympy/sympy/second" ]; then
	echo "make engine-bootstrap installs a pin changed after an install afresh"
else
	echo "$selftest: make engine-bootstrap did not install a pin changed after an install afresh:" >&2
	cat "$scratch/log" >&2
	failed=1
fi
git -C "$fixture" reset -q --hard

# The checksum is read before anything is unpacked: a made-up archive pinned
# under another checksum leaves no folder of it.
made_up "$made/python.tar.gz"
sed 's/^\(sympy 9\.9\.9 \)[0-9a-f]*/\11111111111111111111111111111111111111111111111111111111111111111/' "$fixture/python.lock" > "$scratch/lock"
cp "$scratch/lock" "$fixture/python.lock"
if bootstrap "$scratch/log"; then
	echo "$selftest: make engine-bootstrap passed a made-up sympy pinned under another checksum" >&2
	failed=1
elif [ -e "$engine/sympy" ]; then
	echo "$selftest: make engine-bootstrap unpacked sympy before it refused its checksum" >&2
	failed=1
else
	echo "make engine-bootstrap refuses an archive under another checksum before it unpacks it"
fi
git -C "$fixture" reset -q --hard
rm -rf "$engine"

finish
