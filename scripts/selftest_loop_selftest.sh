#!/bin/sh
# For a `make selftest` that passes when it should not: a loop that ignores a
# failing self-test, accepts one that prints nothing, or passes with no
# self-test to run, in the whole or in a part; and for a self-test that is in
# none of the parts `make ci` runs, or in two. Each case runs the Makefile's
# own targets in a scratch folder whose scripts folder holds only the planted
# self-tests, and whose Makefile leaves out the line that runs this self-test
# before the loop, so this self-test never runs itself or any other.
set -eu

# A PART given to the `make selftest` that runs this one is handed down in
# these, and would choose the part of every case here.
unset MAKEFLAGS MFLAGS MAKELEVEL

root=$(cd "$(dirname "$0")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
failed=0

# The line that runs this self-test before the loop is what still holds a
# loop that ignores failures, so its absence fails here.
grep -q '^	@scripts/selftest_loop_selftest\.sh$' "$root/Makefile" ||
	{ echo "selftest_loop_selftest: the Makefile does not run this self-test before the loop" >&2; exit 1; }

# plant <name:status:output>...: makes a folder, $tree, with one self-test per
# argument, which adds its name to the file `ran` there, prints <output>
# (nothing if empty) and exits <status>.
plant() {
	tree=$(mktemp -d "$scratch/tree.XXXXXX")
	mkdir "$tree/scripts"
	grep -v '^	@scripts/selftest_loop_selftest\.sh$' "$root/Makefile" > "$tree/Makefile"
	for plant in "$@"; do
		name=${plant%%:*}
		rest=${plant#*:}
		status=${rest%%:*}
		output=${rest#*:}
		{
			echo '#!/bin/sh'
			echo "echo $name >> ran"
			[ -z "$output" ] || echo "echo '$output'"
			echo "exit $status"
		} > "$tree/scripts/${name}_selftest.sh"
		chmod +x "$tree/scripts/${name}_selftest.sh"
	done
}

# check <expect> <arguments> <what> <name:status:output>...: plants the
# self-tests and expects `make <arguments>` to <expect> (pass or fail).
check() {
	expect=$1
	arguments=$2
	what=$3
	shift 3
	plant "$@"
	# The arguments are words, split here.
	# shellcheck disable=SC2086
	if make -C "$tree" -s $arguments > "$scratch/log" 2>&1; then got=pass; else got=fail; fi
	if [ "$got" = "$expect" ]; then
		echo "make $arguments: $got on $what"
	else
		echo "selftest_loop_selftest: make $arguments should $expect on $what, and it did not:" >&2
		cat "$scratch/log" >&2
		failed=1
	fi
}

# each_once <arguments>...: plants eight self-tests, runs `make <arguments>`
# for each argument, and expects them together to run every one exactly once.
# Eight is no multiple of three, so the parts are not all of one size.
each_once() {
	plant a:0:a b:0:b c:0:c d:0:d e:0:e f:0:f g:0:g h:0:h
	for arguments in "$@"; do
		# The arguments are words, split here.
		# shellcheck disable=SC2086
		make -C "$tree" -s $arguments > "$scratch/log" 2>&1 || {
			echo "selftest_loop_selftest: make $arguments failed on self-tests that pass:" >&2
			cat "$scratch/log" >&2
			failed=1
		}
	done
	ran=$([ ! -e "$tree/ran" ] || sort "$tree/ran" | tr '\n' ' ')
	if [ "$ran" = 'a b c d e f g h ' ]; then
		echo "make $*: every self-test ran once"
	else
		echo "selftest_loop_selftest: make $* should run each of a to h once, and ran: $ran" >&2
		failed=1
	fi
}

check pass selftest "a self-test that passes and prints" 'a:0:a: planted'
check fail selftest "a self-test that fails" 'a:1:a: planted'
check fail selftest "a self-test that passes and prints nothing" 'a:0:'
check fail selftest "no self-test at all"
check fail selftest "a failing self-test before a passing one" 'a:1:a: planted' 'b:0:b: planted'
check fail selftest "a failing self-test after a passing one" 'a:0:a: planted' 'b:1:b: planted'
check fail selftest "a silent self-test after a passing one" 'a:0:a: planted' 'b:0:'

# In a part, what is wrong with a self-test fails the part it is in.
check fail 'selftest PART=1/3' "a failing self-test in it, after a passing one" a:0:a b:0:b c:0:c d:1:d
check fail 'selftest PART=2/3' "a failing self-test in it" a:0:a b:1:b c:0:c
check fail 'selftest PART=3/3' "a silent self-test in it" a:0:a b:0:b c:0:
check pass 'selftest PART=1/3' "a failing self-test in another" a:0:a b:1:b c:0:c
check fail 'selftest PART=3/3' "no self-test in it" a:0:a b:0:b
for part in 0/3 4/3 1/0 3 /3 1/ 1/3/3 -1/3 01/3 1/10 one one/three ''; do
	check fail "selftest PART=$part" "a PART that is no part" a:0:a b:0:b c:0:c d:0:d
done

# The parts together are all of the self-tests, and so are the legs of
# `make ci` that run them, read from its line, so a leg left off it fails here.
each_once selftest
each_once 'selftest PART=1/3' 'selftest PART=2/3' 'selftest PART=3/3'
legs=$(sed -n 's/^ci: //p' "$root/Makefile" | tr ' ' '\n' | grep '^selftest' || true)
# The legs are words, split here.
# shellcheck disable=SC2086
each_once $legs

# A PART in the environment is not one given to make, and leaves none out.
PART=1/3
export PART
each_once selftest

exit "$failed"
