#!/bin/sh
# For a Swift file that has grown past what one concept needs: at that size
# it holds two, and it is split by concept. Every Swift file git lists, the
# tests and Package.swift included, holds at most 250 lines of code and 400
# lines in all. A line of code is a line that holds anything but white space
# once its comments are taken out: a blank line, and a blank line inside a
# string, are not code; a line of text in a string is. A last line with no
# newline after it counts.
#
# This check owns the size of a Swift file: SwiftLint's file_length and
# type_body_length are off in .swiftlint.yml, so an oversized file fails
# here and not in `make lint` too.
#
# It refuses to pass when git lists no Swift file. The files are those
# scripts/tree.py lists; comments are found by scripts/swift_source.py.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
exec xcrun python3 -I - "$root" <<'PY'
import os
import sys

root = sys.argv[1]
sys.path.insert(0, os.path.join(root, "scripts"))
import swift_source  # noqa: E402
import tree  # noqa: E402

CODE, ALL = 250, 400

problems = []
paths = [p for p in tree.files(root, "check_file_size") if p.endswith(".swift")]
for path in paths:
    source = swift_source.load(root, path, problems, "check_file_size")
    if source is None:
        continue
    lines = source.uncommented()
    if lines[-1] == "":
        lines = lines[:-1]
    code = sum(1 for line in lines if line.strip())
    if code > CODE:
        problems.append("check_file_size: %s: %d lines of code, over %d" % (path, code, CODE))
    if len(lines) > ALL:
        problems.append("check_file_size: %s: %d lines, over %d" % (path, len(lines), ALL))
if not paths:
    problems.append("check_file_size: git lists no Swift file in %s, so there is nothing to measure" % root)

for line in problems:
    print(line, file=sys.stderr)
if problems:
    sys.exit(1)
print("check_file_size: %d Swift files, each at most %d lines of code and %d in all%s"
      % (len(paths) - len(swift_source.LEFT), CODE, ALL, swift_source.left()))
PY
