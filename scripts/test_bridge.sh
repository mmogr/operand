#!/bin/sh
# For a bridge that does not answer as fixtures/expressions.json says, that
# lets an exception's text out, or that reads a string as an expression:
# `make test-bridge`. Runs bridge/tests with unittest on the interpreter
# python.lock pins, with the SymPy and mpmath it pins, as the app runs the
# bridge: the simulator half of the XCframework, through
# scripts/engine_python.sh. It fails when a test fails or none ran.
set -eu

# shellcheck source=scripts/engine_python.sh
. "$(dirname "$0")/engine_python.sh"
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
python_build "$scratch/python"
python_run "$tools_root/scripts/test_bridge.py" "$tools_root" "$engine"
