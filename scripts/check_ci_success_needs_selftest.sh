#!/bin/sh
# Runs scripts/check_ci_success_needs.sh on copies of ci.yml, each with one
# planted violation, and fails unless the check refuses each one and passes
# ci.yml as it is.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
workflow="$root/.github/workflows/ci.yml"
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
failed=0

# check <expect> <what> <file>
check() {
	if "$root/scripts/check_ci_success_needs.sh" "$3" > "$scratch/log" 2>&1; then
		got=pass
	else
		got=fail
	fi
	if [ "$got" = "$1" ]; then
		echo "check_ci_success_needs: $1 on $2"
	else
		echo "check_ci_success_needs_selftest: expected $1 on $2, got $got:" >&2
		cat "$scratch/log" >&2
		failed=1
	fi
}

check pass "ci.yml" "$workflow"

# A job after CI Success that it does not need.
{
	cat "$workflow"
	printf '\n  planted:\n    runs-on: xcode-27\n    steps:\n      - run: "true"\n'
} > "$scratch/extra-job.yml"
check fail "a job CI Success does not need" "$scratch/extra-job.yml"

grep -v '^    if: always()' "$workflow" > "$scratch/no-always.yml"
check fail "CI Success without if: always()" "$scratch/no-always.yml"

awk '/^  ci-success:/ { aggregate = 1 } aggregate && /^      - test[ ]*$/ { next } { print }' "$workflow" > "$scratch/dropped-need.yml"
check fail "a job dropped from needs" "$scratch/dropped-need.yml"

sed 's/^  ci-success:/  verdict:/' "$workflow" > "$scratch/no-aggregate.yml"
check fail "a workflow with no ci-success job" "$scratch/no-aggregate.yml"

exit "$failed"
