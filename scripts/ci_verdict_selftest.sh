#!/bin/sh
# Runs scripts/ci_verdict.sh on made-up needs contexts, one for each result a
# job can end with, and fails unless it passes only those where every job
# succeeded or was skipped. Each is run as here, and as on the image CI Success
# runs on, where there is no xcrun and python3 is on the path.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
failed=0
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
ln -s "$(xcrun -f python3)" "$scratch/python3"

# check <expect> <what> <needs JSON>
check() {
	judge "$1" "$2" "$3" "$PATH"
	judge "$1" "$2, without xcrun" "$3" "$scratch"
}

# judge <expect> <what> <needs JSON> <path>
judge() {
	if NEEDS=$3 PATH=$4 "$root/scripts/ci_verdict.sh" > "$scratch/said" 2>&1; then
		got=pass
	else
		got=fail
	fi
	# A verdict is the script's own: a Python that cannot be run gives none.
	grep -qE "^(ci_verdict: |[a-z]+	)" "$scratch/said" || got="no verdict"
	if [ "$got" = "$1" ]; then
		echo "ci_verdict: $1 on $2"
	else
		echo "ci_verdict_selftest: expected $1 on $2, got $got" >&2
		failed=1
	fi
}

check pass "every job succeeded" '{"build":{"result":"success","outputs":{}},"test":{"result":"success","outputs":{}}}'
check pass "a job skipped" '{"build":{"result":"success","outputs":{}},"test":{"result":"skipped","outputs":{}}}'
check fail "a job failed" '{"build":{"result":"success","outputs":{}},"test":{"result":"failure","outputs":{}}}'
check fail "a job cancelled" '{"build":{"result":"cancelled","outputs":{}},"test":{"result":"success","outputs":{}}}'
check fail "a job with no result" '{"build":{"result":"success","outputs":{}},"test":{"outputs":{}}}'
check fail "no job" '{}'
check fail "a context that is not JSON" 'success'

exit "$failed"
