#!/bin/sh
# For a cancel that spoils a later answer: `make engine-cancels`. SymPy fills
# tables and sets marks when a request first needs them, and one stopped
# partway stays half done for the life of the process, unless
# Trial/Python/trial_state.py puts it back. Runs scripts/engine_cancels.py
# with the pinned interpreter on this Mac, so it needs no app and no phone.
# It takes some minutes, so it is not part of `make ci`.
set -eu

# shellcheck source=scripts/engine_python.sh
. "$(dirname "$0")/engine_python.sh"
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
python_build "$scratch/python"
cp Trial/Python/*.py fixtures/trial.json scripts/engine_cancels_process.py "$scratch"
xcrun python3 -I -B scripts/engine_cancels.py "$scratch" "$engine" xcrun simctl spawn --standalone "$python_device" \
	"$python_program" "$python_library" "$python_modules"
