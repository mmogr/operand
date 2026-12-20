#!/bin/sh
# For a decision nobody finds: a file in docs/adr that docs/adr/README.md does
# not list, or lists under a title the file no longer has. Each file git lists
# there, the README apart, must have an item `- [<title>](<file>)`, where the
# title is the file's first line without its `# `, and each item must name a
# file that is there.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
exec xcrun python3 -I - "$root" <<'PY'
import os
import re
import sys

root = sys.argv[1]
sys.path.insert(0, os.path.join(root, "scripts"))
import tree  # noqa: E402

FOLDER, INDEX = "docs/adr/", "docs/adr/README.md"
wanted = {}
for path in tree.files(root, "check_adr_index"):
    if path.startswith(FOLDER) and path != INDEX:
        with open(os.path.join(root, path), encoding="utf-8", errors="replace") as handle:
            wanted["- [%s](%s)" % (handle.readline().rstrip("\n")[2:], path[len(FOLDER):])] = path
try:
    with open(os.path.join(root, INDEX), encoding="utf-8") as handle:
        listed = [line.rstrip("\n") for line in handle if re.match(r"- \[", line)]
except OSError as error:
    sys.exit("check_adr_index: cannot read %s: %s" % (INDEX, error))

problems = ["%s: not listed in %s as: %s" % (path, INDEX, item) for item, path in wanted.items() if item not in listed]
problems += ["%s: an item that names no file of the folder by its title: %s" % (INDEX, item)
             for item in listed if item not in wanted]
if not wanted:
    problems.append("git lists no decision in %s" % FOLDER)
for line in problems:
    print("check_adr_index: " + line, file=sys.stderr)
if problems:
    sys.exit(1)
print("check_adr_index: %d decisions and logs listed" % len(wanted))
PY
