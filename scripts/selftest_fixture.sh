#!/bin/sh
# Sourced by a self-test after it sets `selftest` to its own name. It builds
# the fixture the checks run on: a copy of the working tree in which every
# Swift file but Package.swift is replaced: by one file that declares a
# constant in each folder of Sources, Tests, SymPyEngine and Trial that held
# any, and by the
# app's one file, an app that shows an empty window. The configuration, the
# Makefile and the scripts are the tree's own, and what is wrong inside a
# Swift file of the tree cannot reach a plant, so a violation fails its own
# check's job and not a self-test's too. A plant changes the fixture, runs one
# `make` target through the Makefile, and expects it to fail with a line
# naming the plant and the finding it exists to raise, or, for a form outside
# the check's rule, to pass. `judge` and `plant` run the target once for each
# plant; `expect` and `refuses` plant many files and run it once. The fixture
# is then reset, and the next plant reuses its build. `finish` ends the
# self-test with its verdict.

: "${selftest:?set selftest to the name of the self-test before sourcing this}"

root=$(cd "$(dirname "$0")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
# In a folder named .build, where a checkout may be too. A tool that leaves
# out every path with such a folder in it, to pass over what was built, would
# read none of it, so each plant is refused there or its check is blind. A
# self-test of a check that refuses to run there sets `fixture_in` to the name
# of another folder.
fixture="$scratch/${fixture_in:-.build}/fixture"
mkdir -p "$fixture"

# The tracked files and the untracked ones git does not ignore.
(cd "$root" && git ls-files -z --cached --others --exclude-standard | tar --null -T - -cf -) | tar -xf - -C "$fixture"

# One Swift file in each folder of Sources, Tests, SymPyEngine and Trial that
# held any.
find "$fixture/Sources" "$fixture/Tests" "$fixture/SymPyEngine" "$fixture/Trial" -name '*.swift' -exec dirname {} \; | sort -u > "$scratch/folders"
find "$fixture" -name '*.swift' ! -path "$fixture/Package.swift" -exec rm {} +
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

# A copy of the installed tools, and of what the app embeds, cloned where the
# file system allows, so nothing run in the fixture can change the tree's own
# and a build of the app in it downloads nothing. What the app embeds is
# installed in the tree first, which downloads it on the first run.
make -C "$root" -s app-engine > "$scratch/install" 2>&1 || { cat "$scratch/install" >&2; exit 1; }
for installed in tools python; do
	[ -d "$root/.build/$installed" ] || continue
	mkdir -p "$fixture/.build"
	cp -Rc "$root/.build/$installed" "$fixture/.build/$installed" 2> /dev/null ||
		cp -R "$root/.build/$installed" "$fixture/.build/$installed"
done

# The projects list the trial's Swift files by name, so they are written again
# for the fixture's. Where that fails, they stay as they are in the tree.
make -C "$fixture" -s project > /dev/null 2>&1 || true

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
	reset_fixture
}

reset_fixture() {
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
	reset_fixture
}

# passes <target> <what> <file> <lines>: appends <lines> to <file> and
# expects `make <target>` to pass, for a form the check reads as outside its
# rule. If it fails, and fails as well on the fixture without the plant, the
# tree holds a violation that the check's own job fails on, and this does not
# fail too.
passes() {
	mkdir -p "$fixture/$(dirname "$3")"
	printf '%s\n' "$4" >> "$fixture/$3"
	if PATH="$fixture/bin:$PATH" make -C "$fixture" -s "$1" > "$scratch/log" 2>&1; then
		echo "make $1 passes $2"
	else
		reset_fixture
		if PATH="$fixture/bin:$PATH" make -C "$fixture" -s "$1" > /dev/null 2>&1; then
			echo "$selftest: make $1 failed on $2, which is outside its rule:" >&2
			cat "$scratch/log" >&2
			failed=1
		else
			echo "make $1 fails before $2 is planted, on what the tree already holds"
		fi
	fi
	reset_fixture
}

# plant <target> <expected> <file> <lines>: appends <lines> to <file>, which
# is made executable if it is under bin/, and judges.
plant() {
	mkdir -p "$fixture/$(dirname "$3")"
	printf '%s\n' "$4" >> "$fixture/$3"
	case "$3" in bin/*) chmod +x "$fixture/$3" ;; esac
	judge "$1" "$2" "$3"
}

# expect <file> <finding> <lines>: appends <lines> to <file> in the fixture
# and notes that the next `refuses` must print a line holding "<file>:" and
# matching the extended regular expression <finding>.
expect() {
	mkdir -p "$fixture/$(dirname "$1")"
	printf '%s\n' "$3" >> "$fixture/$1"
	printf '%s\t%s\n' "$1" "$2" >> "$scratch/expected"
}

# refuses <target>: runs `make <target>` once on the fixture and expects it to
# fail with a line for every file `expect` noted, then resets the fixture.
refuses() {
	if [ "$stale" = 1 ]; then
		echo "$selftest: an edit before \`refuses $1\` matched nothing" >&2
		stale=0
		failed=1
	fi
	status=0
	PATH="$fixture/bin:$PATH" make -C "$fixture" -s "$1" > "$scratch/raw" 2>&1 || status=$?
	sed "s/$esc\[[0-9;]*m//g" "$scratch/raw" > "$scratch/log"
	if [ "$status" = 0 ]; then
		echo "$selftest: make $1 passed the files planted, each of which it exists to refuse:" >&2
		cut -f1 "$scratch/expected" >&2
		failed=1
	fi
	while IFS="$(printf '\t')" read -r file finding; do
		if grep -F -- "$file:" "$scratch/log" | grep -Eq -- "$finding"; then
			echo "make $1 refuses $file$finding"
		elif [ "$status" != 0 ]; then
			echo "$selftest: make $1 has no line naming $file and matching $finding" >&2
			grep -F -- "$file:" "$scratch/log" >&2 || true
			failed=1
		fi
	done < "$scratch/expected"
	rm "$scratch/expected"
	reset_fixture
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
