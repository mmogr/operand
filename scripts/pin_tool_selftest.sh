#!/bin/sh
# For a pin written from an archive nobody verified. Runs a copy of
# scripts/pin_tool.sh in a scratch folder, with a stand-in curl first on PATH
# that serves a made-up download, and expects it to leave tools.lock as it
# was for an error page, an empty download, a failed download and an archive
# without the tool's binary, to refuse a new tool given no licence, and to
# write the line, keeping the licence, for an archive that holds the binary.
# Nothing is downloaded.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
mkdir -p "$scratch/tree/scripts" "$scratch/bin" "$scratch/files"
cp "$root/scripts/pin_tool.sh" "$root/scripts/tools.sh" "$scratch/tree/scripts/"
cp "$root/tools.lock" "$scratch/lock"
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
mkdir -p "$scratch/files/empty" "$scratch/files/full/xcodegen/bin"
echo planted > "$scratch/files/empty/README"
printf '#!/bin/sh\n' > "$scratch/files/full/swiftlint"
printf '#!/bin/sh\n' > "$scratch/files/full/xcodegen/bin/xcodegen"
chmod +x "$scratch/files/full/swiftlint" "$scratch/files/full/xcodegen/bin/xcodegen"
(cd "$scratch/files/empty" && zip -q -r ../without.zip .)
(cd "$scratch/files/full" && zip -q -r ../with.zip .)

# pin <expect> <what> <served> <status> <arguments>...
pin() {
	expect=$1
	what=$2
	served=$3
	status=$4
	shift 4
	cp "$scratch/lock" "$scratch/tree/tools.lock"
	if SERVED=$served STATUS=$status PATH="$scratch/bin:$PATH" "$scratch/tree/scripts/pin_tool.sh" "$@" > "$scratch/log" 2>&1; then
		got=pass
	else
		got=fail
	fi
	if [ "$got" != "$expect" ]; then
		echo "pin_tool_selftest: pin_tool.sh should $expect on $what:" >&2
		cat "$scratch/log" >&2
		failed=1
	elif [ "$got" = fail ] && ! cmp -s "$scratch/lock" "$scratch/tree/tools.lock"; then
		echo "pin_tool_selftest: pin_tool.sh changed tools.lock on $what" >&2
		failed=1
	elif [ -e "$scratch/tree/tools.lock.new" ]; then
		echo "pin_tool_selftest: pin_tool.sh left tools.lock.new on $what" >&2
		failed=1
	else
		echo "pin_tool: $got on $what"
	fi
}

pin fail "an error page from a curl that exited 0" "$scratch/files/page" 0 swiftlint 9.9.9
pin fail "an empty download from a curl that exited 0" "" 0 swiftlint 9.9.9
pin fail "a curl that failed" "" 22 swiftlint 9.9.9
pin fail "an archive without the binary" "$scratch/files/without.zip" 0 swiftlint 9.9.9
pin pass "an archive with the binary" "$scratch/files/with.zip" 0 swiftlint 9.9.9
sha=$(shasum -a 256 "$scratch/files/with.zip" | cut -d' ' -f1)
if grep -qx "swiftlint 9.9.9 $sha MIT" "$scratch/tree/tools.lock"; then
	echo "pin_tool: writes the line with the archive's checksum and keeps the licence"
else
	echo "pin_tool_selftest: the line for swiftlint 9.9.9 is not as pinned: $(grep '^swiftlint' "$scratch/tree/tools.lock")" >&2
	failed=1
fi
grep -v '^xcodegen ' "$root/tools.lock" > "$scratch/lock"
pin fail "a tool new to tools.lock with no licence" "$scratch/files/with.zip" 0 xcodegen 9.9.9
pin pass "a tool new to tools.lock with its licence" "$scratch/files/with.zip" 0 xcodegen 9.9.9 MIT

exit "$failed"
