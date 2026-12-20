#!/bin/sh
# For an engine trial that could be built into the shipped app, taken for it,
# let a compiler warning pass, or be built without its interpreter;
# scripts/check_trial.py says what it holds and what it does not see. Python
# is the one in the selected Xcode.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
exec xcrun python3 -I "$root/scripts/check_trial.py" "$root"
