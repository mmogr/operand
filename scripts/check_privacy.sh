#!/bin/sh
# For a privacy manifest that says data is collected or that anything is
# tracked, which ADR 0001 rules out, or that names a key or a reason Apple does
# not list for the API. It reads each .xcprivacy file git lists. What the app and
# its libraries use is held to them in the app's build, by
# scripts/check_engine_bundle.sh. scripts/privacy.py says how, for both.
set -eu

exec xcrun python3 -I "$(cd "$(dirname "$0")" && pwd)/privacy.py" source
