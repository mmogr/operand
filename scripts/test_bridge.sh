#!/bin/sh
# For a bridge that does not answer as fixtures/expressions.json says, that
# lets an exception's text out, or that reads a string as an expression:
# `make test-bridge`. Runs bridge/tests with unittest on the interpreter
# python.lock pins, with the SymPy and mpmath it pins, as the app runs the
# bridge: the simulator half of the XCframework, through
# scripts/engine_python.sh. Three processes at a time share the files of tests,
# and what each prints is printed whole, one after another. It fails when a
# test fails, or a file of tests was not run or ran none.
#
# And for a request that has one reply in one process and another in the
# next (docs/adr, "SymPy asks its facts in one order"): the requests
# bridge/tests/test_orders.py lists are asked by scripts/one_reply.py in
# three processes and in a fourth in the reverse order, and it fails if a
# reply differs. A fifth has SymPy's own shuffle back, seeded: its replies
# must differ, or this would not see what it is for.
set -eu

# shellcheck source=scripts/engine_python.sh
. "$(dirname "$0")/engine_python.sh"
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
python_build "$scratch/python"
mkdir "$scratch/taken"
shares=''
for share in 1 2 3; do
	python_run "$tools_root/scripts/test_bridge.py" "$tools_root" "$engine" "$scratch/taken" > "$scratch/share.$share" 2>&1 &
	shares="$shares $!"
done
failed=''
share=0
for process in $shares; do
	share=$((share + 1))
	wait "$process" || failed="$failed $share"
	cat "$scratch/share.$share"
done
ran=0
for file in "$tools_root"/bridge/tests/test*.py; do
	name=$(basename "$file")
	count=$(cat "$scratch/taken/$name.ran" 2>/dev/null || echo 0)
	[ "$count" -gt 0 ] || { echo "test_bridge: no test of bridge/tests/$name ran to its end" >&2; failed="$failed $name"; }
	ran=$((ran + count))
done
[ -z "$failed" ] || { echo "test_bridge: a test failed, or a file of tests did not run:$failed" >&2; exit 1; }
echo "test_bridge: $ran tests passed"

runs=''
for run in first second third reverse shuffled; do
	case "$run" in reverse | shuffled) how=$run ;; *) how=forward ;; esac
	python_run "$tools_root/scripts/one_reply.py" "$tools_root" "$engine" "$how" > "$scratch/$run" &
	runs="$runs $!"
done
for run in $runs; do
	wait "$run" || { echo "test_bridge: scripts/one_reply.py failed" >&2; exit 1; }
done
count=$(grep -c . "$scratch/first")
[ "$count" -gt 0 ] || { echo "test_bridge: scripts/one_reply.py asked nothing" >&2; exit 1; }
for run in second third reverse; do
	if ! cmp -s "$scratch/first" "$scratch/$run"; then
		echo "test_bridge: a request has one reply in one process and another in the $run, these lines of bridge/tests/test_orders.py's list:" >&2
		diff "$scratch/first" "$scratch/$run" | cut -c1-300 | head -20 >&2
		exit 1
	fi
done
if cmp -s "$scratch/first" "$scratch/shuffled"; then
	echo "test_bridge: with SymPy's own shuffle put back no reply differs, so the requests asked would not show one that turned on it" >&2
	exit 1
fi
echo "test_bridge: $count requests have one reply in three processes and asked in the reverse order"
