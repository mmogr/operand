#!/bin/sh
# How often solve refuses an equation of the class ADR 0012 gives, how
# often it answers wrongly and why, and how long it takes: `make
# measure-solve`, which is no check. It asks the bridge on the interpreter
# python.lock pins, as scripts/test_bridge.sh runs it, for equations
# solving/ draws from a seed, or for the saved ones, and judges each reply in
# another process, with mpmath and none of the engine. It says too why solve's
# own method declines each equation, asked by itself. Set by the environment:
#
# - SET: `grammar`, composed from the grammar of the class, which is the figure
#   a change is steered by; `written`, the forms people write; `saved`,
#   which lists each saved reply that has changed; `systems`, linear
#   equations in several unknowns, which a judge of their own is for; `curves`,
#   polynomial ones, which another is for; `families`, those of them with no end
#   of solutions; `templates`, a list of those with an integral or a limit in
#   seven places; or `matrices`, equations with an unknown matrix;
# - SEED and COUNT: a seed not used before unless given, and 200 equations;
# - BESIDE: another checkout, whose bridge is asked for the same beside this;
# - WRITE: set, puts the replies now in solving/saved.txt.
#
# With `test`, which is `make test-solve`: for a judge that passes a wrong
# answer or a generator that leaves the class, the tests of solving/tests; and
# for a change that makes solve refuse more, answer wrongly more often, say that
# an answer holds at fewer values of the names than it does, have its method
# decline more or meet what it was not written for, or lose a true
# "no solution", a short run of one seed held to solving/held.txt and the saved
# replies marked `none`; and for a method that grows, the lines of its modules,
# held to the same file. So is a short run of systems, of how many are refused
# and how many false, one of `curves`, one of `families`, those of `templates`,
# all of them, and a short run of matrices. It fails when any of them does.
#
# Three processes at a time ask and judge, a third of the equations each.
set -eu

# shellcheck source=scripts/engine_python.sh
. "$(dirname "$0")/engine_python.sh"
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
python_build "$scratch/python"
run() {
	python_run "$tools_root/solving/run.py" "$tools_root" "$engine" "$@"
}

chosen=${SET:-grammar}
trees=$tools_root
if [ "${1:-}" = test ]; then
	python_run "$tools_root/solving/tests/run.py" "$tools_root" "$engine"
	chosen=held BESIDE='' WRITE=''
fi
case "$chosen" in grammar | written | saved | held | systems | curves | families | templates | matrices) ;; *)
	echo "measure_solve: SET is grammar, written, saved, systems, curves, families, templates or matrices, and not $chosen" >&2
	exit 1
	;;
esac
if [ -n "${BESIDE:-}" ]; then
	beside=$(cd "$BESIDE" && pwd)
	[ -f "$beside/bridge/__init__.py" ] || { echo "measure_solve: $beside holds no bridge" >&2; exit 1; }
	[ "$chosen" != saved ] || { echo "measure_solve: the saved replies are what the saved equations are held beside" >&2; exit 1; }
	trees="$beside $trees"
fi

# One set asked of each tree, judged and reported.
measured() {
	chosen=$1
	case "$chosen" in *systems | *curves | *families | *templates | *matrices) part=-systems ;; *) part='' ;; esac
	run "draw$part" "$chosen" "${SEED:-}" "${COUNT:-200}" "$scratch/equations"
	shares=''
	for index in 0 1 2; do
		(
			number=0
			for tree in $trees; do
				run "ask$part" "$tree" "$scratch/equations" "$scratch/replies-$number.$index" "$index"
				number=$((number + 1))
			done
			run "judge$part" "$scratch/equations" "$scratch/verdicts.$index" "$index" "$scratch"/replies-?."$index"
		) &
		shares="$shares $!"
	done
	for share in $shares; do
		wait "$share" || { echo "measure_solve: a share of the run failed" >&2; exit 1; }
	done
	set --
	number=0
	for tree in $trees; do
		set -- "$@" "$tree=$scratch/replies-$number"
		number=$((number + 1))
	done
	run "report$part" "$chosen" "${SEED:-}" "$scratch/equations" "${WRITE:-}" "$scratch/verdicts" "$@"
}

measured "$chosen"
if [ "$chosen" = held ]; then
	measured held-systems
	measured held-curves
	measured held-families
	measured held-templates
	measured held-matrices
fi
