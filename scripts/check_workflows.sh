#!/bin/sh
# For a workflow that breaks the rules CONTRIBUTING.md gives for CI;
# scripts/check_workflows.py says which rules and what failure each exists
# for. Python is the one in the selected Xcode.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
exec xcrun python3 -I "$root/scripts/check_workflows.py" "$root"
