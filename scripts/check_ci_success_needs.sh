#!/bin/sh
# For a job in ci.yml that CI Success does not wait for. A job missing from
# CI Success's `needs` can fail while CI Success passes. And CI Success
# without `if: always()` is skipped when a job it needs fails, and a skipped
# job counts as passing where it is a required check.
#
# Reads the workflow as ci.yml writes it: job ids two spaces in, and CI
# Success's `needs` as a block list. A workflow in another shape fails here
# rather than passing unread.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
workflow=${1:-$root/.github/workflows/ci.yml}

awk -v aggregate=ci-success '
	/^jobs:[ ]*$/ { in_jobs = 1; next }
	in_jobs && /^[^ #]/ { in_jobs = 0 }
	!in_jobs { next }
	/^  [A-Za-z0-9_-]+:[ ]*$/ {
		job = $1; sub(/:$/, "", job)
		jobs[job] = 1; order[++count] = job
		current = job; in_needs = 0
		next
	}
	current != aggregate { next }
	/^    needs:[ ]*$/ { in_needs = 1; needs_seen = 1; next }
	in_needs && /^      - [A-Za-z0-9_-]+[ ]*$/ { needs[$2] = 1; next }
	/^    [^ ]/ { in_needs = 0 }
	/^    needs:/ { needs_seen = 1; inline_needs = 1 }
	/^    if: always\(\)[ ]*$/ { always = 1 }
	END {
		failed = 0
		if (!(aggregate in jobs)) {
			print "check_ci_success_needs: no job " aggregate " in the workflow" > "/dev/stderr"
			exit 1
		}
		if (inline_needs || !needs_seen) {
			print "check_ci_success_needs: " aggregate " gives no needs as a block list" > "/dev/stderr"
			failed = 1
		}
		if (!always) {
			print "check_ci_success_needs: " aggregate " has no if: always(), so a failed job skips it" > "/dev/stderr"
			failed = 1
		}
		others = 0
		for (i = 1; i <= count; i++) {
			job = order[i]
			if (job == aggregate) continue
			others++
			if (!(job in needs)) {
				print "check_ci_success_needs: " aggregate " does not need " job > "/dev/stderr"
				failed = 1
			}
		}
		if (others == 0) {
			print "check_ci_success_needs: no job but " aggregate ", so it waits for nothing" > "/dev/stderr"
			failed = 1
		}
		exit failed
	}
' "$workflow"
