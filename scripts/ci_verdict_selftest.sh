#!/bin/sh
# Runs scripts/ci_verdict.sh on made-up needs contexts, one for each result a
# job can end with, and fails unless it passes only those where every job
# succeeded or was skipped.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
failed=0

# check <expect> <what> <needs JSON>
check() {
	if NEEDS=$3 "$root/scripts/ci_verdict.sh" > /dev/null 2>&1; then
		got=pass
	else
		got=fail
	fi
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
