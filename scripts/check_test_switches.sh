#!/bin/sh
# For a switch of the tests' that a release build has too: what the app reads in
# its environment, as OPERAND_HELD_UP, changes what it does for a test of touch,
# and is in a debug build alone. It fails on a name that begins OPERAND_ in a
# string, and on a read of `processInfo.environment` or `getenv`, in a Swift file
# under Sources, App or SymPyEngine that is not between `#if DEBUG` and its end
# or its `#else`. `#if DEBUG && os(iOS)` is as good; a condition with `||`, or
# with DEBUG in brackets or after `!`, is not.
#
# It does not see a name put together from parts, nor a value read in debug code
# and used outside it, which a release build does not compile.
#
# It refuses to pass on nothing to read: no such name in any of the files. The
# files are those scripts/tree.py lists; Swift is read by scripts/swift_source.py.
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

READ = re.compile(r"\bprocessInfo\s*\.\s*environment\b|\bgetenv\b")
NAME = re.compile(r"\bOPERAND_\w+")
DIRECTIVE = re.compile(r"\s*#\s*(if|elseif|else|endif)\b(.*)")


def is_debug(condition):
    return "||" not in condition and "DEBUG" in [part.strip() for part in condition.split("&&")]


problems = []
names = set()
for path in tree.files(root, "check_test_switches"):
    if path.split("/")[0] not in ("Sources", "App", "SymPyEngine") or not path.endswith(".swift"):
        continue
    source = swift_source.load(root, path, problems, "check_test_switches")
    if source is None:
        continue
    branches = []  # for each #if that is open, whether the branch is debug's
    for number, (code, text) in enumerate(zip(source.code(), source.uncommented()), 1):
        if directive := DIRECTIVE.match(code):
            word, condition = directive.groups()
            if word != "if" and branches:
                branches.pop()
            if word != "endif":
                branches.append(is_debug(condition))
            continue
        found = NAME.findall(text)
        names.update(found)
        if any(branches):
            continue
        for what in found + [re.sub(r"\s", "", read) for read in READ.findall(code)]:
            problems.append("check_test_switches: %s:%d: %s outside #if DEBUG" % (path, number, what))
if not names:
    problems.append("check_test_switches: no Swift file names an OPERAND_ switch, so there is nothing to read")

for line in problems:
    print(line, file=sys.stderr)
if problems:
    sys.exit(1)
print("check_test_switches: %d switches of the tests' are in debug builds alone%s" % (len(names), swift_source.left()))
PY
