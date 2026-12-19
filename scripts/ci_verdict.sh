#!/bin/sh
# For a CI Success that passes when a job it waits for did not. It reads the
# `needs` context as JSON from NEEDS and fails unless every job in it
# succeeded or was skipped. A failed, cancelled or missing result fails, and
# so does an empty context, which would otherwise pass having waited for
# nothing. Python is the one in the selected Xcode.
set -eu

: "${NEEDS:?ci_verdict: set NEEDS to the needs context as JSON}"
exec xcrun python3 -I -c '
import json, os, sys

try:
    needs = json.loads(os.environ["NEEDS"])
except ValueError:
    sys.exit("ci_verdict: NEEDS is not JSON")
if not isinstance(needs, dict) or not needs:
    sys.exit("ci_verdict: the needs context names no job, so there is nothing to pass")
failed = []
for job, value in needs.items():
    result = value.get("result") if isinstance(value, dict) else None
    print("%s\t%s" % (job, result or "no result"))
    if result not in ("success", "skipped"):
        failed.append(job)
if failed:
    sys.exit("ci_verdict: %s neither succeeded nor was skipped" % ", ".join(failed))
'
