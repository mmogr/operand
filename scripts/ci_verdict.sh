#!/bin/sh
# For a CI Success that passes when a job it waits for did not. It reads the
# `needs` context as JSON from NEEDS and fails unless every job in it
# succeeded or was skipped. A failed, cancelled or missing result fails, and
# so does an empty context, which would otherwise pass having waited for
# nothing.
set -eu

needs=${NEEDS:?ci_verdict: set NEEDS to the needs context as JSON}

if ! printf '%s' "$needs" | jq -e 'type == "object" and length > 0' > /dev/null; then
	echo "ci_verdict: the needs context names no job, so there is nothing to pass" >&2
	exit 1
fi

printf '%s' "$needs" | jq -r 'to_entries[] | "\(.key)\t\(.value.result // "no result")"'

if ! printf '%s' "$needs" | jq -e 'all(.[]; .result == "success" or .result == "skipped")' > /dev/null; then
	echo "ci_verdict: a job above neither succeeded nor was skipped" >&2
	exit 1
fi
