#!/bin/sh
# For a print left in the shipped code: it writes to a console nobody reads
# on a phone, and it is how a debugging line lands unnoticed. It fails on
# `print` or `debugPrint` as code in a Swift file under Sources, App or SymPyEngine,
# called or not, written free or as a member of `Swift` (with white space or
# a line break around the dot or not), in backticks or not.
#
# These are not refused: a member of another value or type of the same name,
# as in `printer.print(page)`; a method or an enum case of one's own declared
# with the name; and an argument label or a parameter's outer name. A call
# to such a method with no receiver is written as Swift's is, so it is
# refused. dump, NSLog, os_log, Logger and a write to standard output are not
# looked for, and the tests, which are not shipped, are outside the rule.
#
# It refuses to pass on nothing to read: Sources, App or SymPyEngine missing, or no Swift
# file in either. The files are those scripts/tree.py lists; Swift is read by
# scripts/swift_source.py.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
exec xcrun python3 -I - "$root" <<'PY'
import os
import re
import sys

root = sys.argv[1]
sys.path.insert(0, os.path.join(root, "scripts"))
import swift_source  # noqa: E402
import tree  # noqa: E402

PRINT = re.compile(r"(?<!\w)(print|debugPrint)(?!\w)")

problems = []
counts = {"Sources": 0, "App": 0, "SymPyEngine": 0}
for folder in counts:
    if not os.path.isdir(os.path.join(root, folder)):
        problems.append("check_no_print: %s does not exist, so its Swift cannot be read" % folder)
for path in tree.files(root, "check_no_print"):
    if path.split("/")[0] not in counts or not path.endswith(".swift"):
        continue
    counts[path.split("/")[0]] += 1
    source = swift_source.load(root, path, problems, "check_no_print")
    if source is None:
        continue
    text = "\n".join(source.code())
    for match in PRINT.finditer(text):
        before = text[: match.start()].rstrip()
        if before.endswith(".") and not re.search(r"(?<![\w.])Swift\Z", before[:-1].rstrip()):
            continue
        if swift_source.declared(text, match.start()):
            continue
        problems.append("check_no_print: %s:%d: %s" % (path, text.count("\n", 0, match.start()) + 1, match.group(1)))
for folder, count in counts.items():
    if count == 0:
        problems.append("check_no_print: git lists no Swift file under %s, so there is nothing to read there" % folder)

for line in problems:
    print(line, file=sys.stderr)
if problems:
    sys.exit(1)
print("check_no_print: %d Swift files under Sources, App and SymPyEngine hold no print%s"
      % (sum(counts.values()) - len(swift_source.LEFT), swift_source.left()))
PY
