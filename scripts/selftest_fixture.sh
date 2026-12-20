#!/bin/sh
# Sourced by a self-test after it sets `selftest` to its own name. It builds
# the fixture the checks run on: a copy of the working tree in which every
# Swift file under Sources, Tests and Trial is replaced by one file that
# declares a constant, and the app's one file by an app that shows an empty
# window. The configuration, the Makefile and the scripts are the tree's
# own, and what is wrong in the tree's Swift cannot reach a plant, so a
# violation fails its own check's job and not a self-test's too. Each plant
# changes the fixture, runs
# one `make` target through the Makefile, and expects it to fail with a line
# naming the plant and the finding the plant exists to raise. The fixture is
# then reset, and the next plant reuses its build. `finish` ends the
# self-test with its verdict.

: "${selftest:?set selftest to the name of the self-test before sourcing this}"

root=$(cd "$(dirname "$0")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
fixture="$scratch/fixture"
mkdir -p "$fixture"

# The tracked files and the untracked ones git does not ignore.
(cd "$root" && git ls-files -z --cached --others --exclude-standard | tar --null -T - -cf -) | tar -xf - -C "$fixture"

# One Swift file in each folder of Sources, Tests and Trial that held any.
find "$fixture/Sources" "$fixture/Tests" "$fixture/Trial" -name '*.swift' -exec dirname {} \; | sort -u > "$scratch/folders"
find "$fixture/Sources" "$fixture/Tests" "$fixture/Trial" -name '*.swift' -exec rm {} +
while read -r folder; do
	printf 'let fixture = 0\n' > "$folder/Fixture.swift"
done < "$scratch/folders"

# The project lists the app's file by name, so the app keeps its file name.
cat > "$fixture/App/Operand/OperandApp.swift" <<'APP'
import SwiftUI

@main
struct FixtureApp: App {
    var body: some Scene {
        WindowGroup {
            Color.clear
        }
    }
}
APP

# A copy of the installed tools, cloned where the file system allows, so
# nothing run in the fixture can change the tree's own.
if [ -d "$root/.build/tools" ]; then
	mkdir -p "$fixture/.build"
	cp -Rc "$root/.build/tools" "$fixture/.build/tools" 2> /dev/null || cp -R "$root/.build/tools" "$fixture/.build/tools"
fi

# A repository of its own, so each plant is undone by a reset.
git -C "$fixture" init -q
git -C "$fixture" add -A
git -C "$fixture" -c user.name=selftest -c user.email=selftest@invalid -c commit.gpgsign=false \
	-c core.hooksPath=/dev/null commit -q -m fixture

failed=0
stale=0
esc=$(printf '\033')

# judge <target> <expected> <what>: expects `make <target>` to fail on the
# fixture with a line matching the extended regular expression <expected>,
# then resets the fixture. bin/ in the fixture comes first on PATH, so a plant
# can stand in for a tool.
judge() {
	if [ "$stale" = 1 ]; then
		stale=0
		judge_stale "$@"
		return
	fi
	status=0
	PATH="$fixture/bin:$PATH" make -C "$fixture" -s "$1" > "$scratch/raw" 2>&1 || status=$?
	# The compiler colours its diagnostics even into a file; the colour
	# codes are taken out so a diagnostic matches as text.
	sed "s/$esc\[[0-9;]*m//g" "$scratch/raw" > "$scratch/log"
	if [ "$status" = 0 ]; then
		echo "$selftest: make $1 passed $3, which it exists to refuse" >&2
		failed=1
	elif ! grep -Eq -- "$2" "$scratch/log"; then
		echo "$selftest: make $1 failed on $3, but with no line matching $2:" >&2
		cat "$scratch/log" >&2
		failed=1
	else
		echo "make $1 refuses $3"
	fi
	git -C "$fixture" reset -q --hard
	git -C "$fixture" clean -fdq
}

# An edit that matched nothing finds the tree already changed where the plant
# would change it. If `make <target>` on the tree as it is fails with the
# expected line, the tree holds the violation, the check's own job fails on
# it, and this one does not fail as well; otherwise the plant is stale.
judge_stale() {
	if PATH="$fixture/bin:$PATH" make -C "$fixture" -s "$1" > "$scratch/raw" 2>&1; then status=0; else status=1; fi
	sed "s/$esc\[[0-9;]*m//g" "$scratch/raw" > "$scratch/log"
	if [ "$status" != 0 ] && grep -Eq -- "$2" "$scratch/log"; then
		echo "make $1 refuses $3, which the tree already holds"
	else
		echo "$selftest: the plant for $3 matches nothing in the tree, and make $1 does not refuse it" >&2
		failed=1
	fi
	git -C "$fixture" reset -q --hard
	git -C "$fixture" clean -fdq
}

# plant <target> <expected> <file> <lines>: appends <lines> to <file>, which
# is made executable if it is under bin/, and judges.
plant() {
	mkdir -p "$fixture/$(dirname "$3")"
	printf '%s\n' "$4" >> "$fixture/$3"
	case "$3" in bin/*) chmod +x "$fixture/$3" ;; esac
	judge "$1" "$2" "$3"
}

# edit <file> <pattern> <replacement>: replaces the first match of the Python
# regular expression <pattern>, in multiline mode, in <file>. An edit that
# matches nothing marks the plant for judge_stale.
edit() {
	xcrun python3 -I -c 'import re, sys
path, pattern, replacement = sys.argv[1:]
text = open(path).read()
edited = re.sub(pattern, replacement, text, count=1, flags=re.M)
if edited == text:
    sys.exit(3)
open(path, "w").write(edited)' "$fixture/$1" "$2" "$3" || stale=1
}

finish() {
	exit "$failed"
}
