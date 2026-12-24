#!/bin/sh
# For a merge left unresolved in a file that is committed: git writes its
# markers into the file, and a check that reads the file reads both sides
# of them and passes. It fails on a line that is a marker as git writes
# one, in any file of the tree that is text: a line that begins with seven
# `<`, seven `|` or seven `>` and a space, or that is seven `=` and nothing
# more.
#
# These are not refused: a longer or a shorter run of `=`, as the heading
# of a licence in reStructuredText has; a marker that does not start its
# line; and a file that is not text in UTF-8, or has a NUL in it. A heading
# of seven letters underlined with seven `=` is refused, since git's own
# line is no other: it is to be written with `#` or a longer line.
#
# The files are those scripts/tree.py lists. It refuses to pass on nothing to
# read.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
exec xcrun python3 -I - "$root" <<'PY'
import os
import re
import sys

root = sys.argv[1]
sys.path.insert(0, os.path.join(root, "scripts"))
import tree  # noqa: E402

# Written so that no line of this file is one.
MARKER = re.compile(r"(?:%s |%s |%s )|%s\s*$" % ("<" * 7, "[|]" * 7, ">" * 7, "=" * 7))

problems, read = [], 0
for path in tree.files(root, "check_conflict_markers"):
    with open(os.path.join(root, path), "rb") as handle:
        data = handle.read()
    if b"\0" in data:
        continue
    try:
        text = data.decode("utf-8")
    except UnicodeDecodeError:
        continue
    read += 1
    for number, line in enumerate(text.split("\n"), 1):
        if MARKER.match(line):
            problems.append("check_conflict_markers: %s:%d: a marker of an unresolved merge" % (path, number))
if not read:
    problems.append("check_conflict_markers: git lists no text file, so there is nothing to check")
for line in problems:
    print(line, file=sys.stderr)
if problems:
    sys.exit(1)
print("check_conflict_markers: %d text files hold no marker of an unresolved merge" % read)
PY
