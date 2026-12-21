#!/bin/sh
# For a key written outside the key table: a label typed into the keypad's
# view, or anywhere else in the Keypad module, would be a second source of
# what can be typed (docs/spec.md, "One source of truth"), and could draw a
# key the table does not hold. Every Swift file in Sources/Keypad other than
# KeyTable.swift fails if its code holds a string literal, so no label, and
# no other text of a key, can be written there; a comment may quote one.
#
# It refuses to pass when Sources/Keypad holds no Swift file. The files are
# those scripts/tree.py lists; literals are found by scripts/swift_source.py.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
exec xcrun python3 -I - "$root" <<'PY'
import os
import sys

root = sys.argv[1]
sys.path.insert(0, os.path.join(root, "scripts"))
import swift_source  # noqa: E402
import tree  # noqa: E402

FOLDER = "Sources/Keypad/"
TABLE = FOLDER + "KeyTable.swift"

problems = []
count = 0
for path in tree.files(root, "check_one_key_table"):
    if not path.startswith(FOLDER) or not path.endswith(".swift"):
        continue
    count += 1
    if path == TABLE:
        continue
    source = swift_source.load(root, path, problems, "check_one_key_table")
    if source is None:
        continue
    for start, _, kind in source.reader.contents:
        if kind != "regex":
            problems.append("check_one_key_table: %s:%d: a string literal, and a key's text is written only in %s"
                            % (path, source.text.count("\n", 0, start) + 1, TABLE))
if count == 0:
    problems.append("check_one_key_table: git lists no Swift file under %s, so there is nothing to read" % FOLDER)

for line in problems:
    print(line, file=sys.stderr)
if problems:
    sys.exit(1)
print("check_one_key_table: %s holds %d Swift sources, and none but the table writes text%s"
      % (FOLDER, count - len(swift_source.LEFT), swift_source.left()))
PY
