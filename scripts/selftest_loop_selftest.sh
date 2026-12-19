#!/bin/sh
# For a `make selftest` that passes when it should not: a loop that ignores a
# failing self-test, accepts one that prints nothing, or passes with no
# self-test to run. Each case runs the Makefile's own `selftest` target in a
# scratch folder whose scripts folder holds only the planted self-tests, and
# whose Makefile leaves out the line that runs this self-test before the
# loop, so this self-test never runs itself or any other.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
failed=0

# The line that runs this self-test before the loop is what still holds a
# loop that ignores failures, so its absence fails here.
grep -q '^	@scripts/selftest_loop_selftest\.sh$' "$root/Makefile" ||
	{ echo "selftest_loop_selftest: the Makefile does not run this self-test before the loop" >&2; exit 1; }

# check <expect> <what> <name:status:output>...: plants one self-test per
# argument, which prints <output> (nothing if empty) and exits <status>, and
# expects `make selftest` to <expect> (pass or fail).
check() {
	expect=$1
	what=$2
	shift 2
	rm -rf "$scratch/tree"
	mkdir -p "$scratch/tree/scripts"
	grep -v '^	@scripts/selftest_loop_selftest\.sh$' "$root/Makefile" > "$scratch/tree/Makefile"
	for plant in "$@"; do
		name=${plant%%:*}
		rest=${plant#*:}
		status=${rest%%:*}
		output=${rest#*:}
		{
			echo '#!/bin/sh'
			[ -z "$output" ] || echo "echo '$output'"
			echo "exit $status"
		} > "$scratch/tree/scripts/${name}_selftest.sh"
		chmod +x "$scratch/tree/scripts/${name}_selftest.sh"
	done
	if make -C "$scratch/tree" -s selftest > "$scratch/log" 2>&1; then got=pass; else got=fail; fi
	if [ "$got" = "$expect" ]; then
		echo "make selftest: $got on $what"
	else
		echo "selftest_loop_selftest: make selftest should $expect $what, and it did not:" >&2
		cat "$scratch/log" >&2
		failed=1
	fi
}

check pass "a self-test that passes and prints" 'a:0:a: planted'
check fail "a self-test that fails" 'a:1:a: planted'
check fail "a self-test that passes and prints nothing" 'a:0:'
check fail "no self-test at all"
check fail "a failing self-test before a passing one" 'a:1:a: planted' 'b:0:b: planted'
check fail "a failing self-test after a passing one" 'a:0:a: planted' 'b:1:b: planted'
check fail "a silent self-test after a passing one" 'a:0:a: planted' 'b:0:'

exit "$failed"
