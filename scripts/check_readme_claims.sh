#!/bin/sh
# For a claim about what the app does that nothing keeps true: one whose test
# was renamed or deleted, or whose check `make enforce` stopped running, and
# which goes on reading as held.
#
# In docs/what-is-true-today.md and README.md each list item is a claim and must
# hold a marker. Every marker there and in README.md must name something that exists:
# `<!-- test: Target.function -->`, a function marked @Test in a Swift file
# under Tests/Target, or `<!-- gate: scripts/check_name.sh -->`, a script
# `make enforce` runs, as make itself resolves it. Any other HTML comment in
# the two files is refused, so a marker with a slip in it is not passed over.
# Text in backticks is not read, so a page can show a marker.
#
# It holds that the test is there, not that it tests the claim, which review
# reads, or that it passes, which is `make test`'s. A test turned off by a
# trait or an #if still counts.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
exec xcrun python3 -I - "$root" <<'PY'
import os
import re
import subprocess
import sys

root = sys.argv[1]
sys.path.insert(0, os.path.join(root, "scripts"))
import swift_source  # noqa: E402
import tree  # noqa: E402

NAME = "check_readme_claims"
CLAIMS = "docs/what-is-true-today.md"
MARKER = re.compile(r"<!-- (?:test: (\w+)\.(\w+)|gate: (scripts/\w+\.sh)) -->")
TEST = re.compile(r"@Test\b(?:(?!\bfunc\b).)*\bfunc\s+(\w+)", re.S)
problems = []


def read(path):
    try:
        with open(os.path.join(root, path), encoding="utf-8") as handle:
            text = handle.read()
    except (OSError, UnicodeDecodeError) as error:
        problems.append("%s: %s: cannot read it: %s" % (NAME, path, error))
        return ""
    return re.sub(r"`[^`]*`", lambda span: re.sub(r"[^\n]", " ", span.group()), text)


def tests():
    """Each `Target.function` marked @Test under Tests."""
    found = set()
    for path in tree.files(root, NAME):
        parts = path.split("/")
        if parts[0] == "Tests" and len(parts) > 2 and path.endswith(".swift"):
            source = swift_source.load(root, path, problems, NAME)
            if source is not None:
                found |= {"%s.%s" % (parts[1], name) for name in TEST.findall("\n".join(source.code()))}
    return found


def gates():
    """The scripts `make enforce` runs, as `make -n` prints them."""
    env = {k: v for k, v in os.environ.items() if k not in ("MAKEFLAGS", "MFLAGS", "MAKELEVEL", "MAKEFILES")}
    run = subprocess.run(["make", "-C", root, "-n", "-s", "enforce"], env=env,
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True)
    if run.returncode != 0:
        problems.append("%s: make cannot say what make enforce runs: %s" % (NAME, run.stdout.strip()))
    return {line.strip() for line in run.stdout.splitlines()}


known_tests, known_gates = tests(), gates()
for path in ("README.md", CLAIMS):
    text = read(path)
    for match in re.finditer(r"<!--.*?(?:-->|\Z)", text, re.S):
        where = "%s: %s:%d" % (NAME, path, text.count("\n", 0, match.start()) + 1)
        marker = MARKER.fullmatch(match.group())
        if not marker:
            problems.append("%s: a comment that is not a marker: %s" % (where, match.group()))
        elif marker.group(3) and marker.group(3) not in known_gates:
            problems.append("%s: make enforce does not run %s" % (where, marker.group(3)))
        elif not marker.group(3) and ".".join(marker.group(1, 2)) not in known_tests:
            problems.append("%s: no function %s marked @Test in a file under Tests/%s"
                            % (where, marker.group(2), marker.group(1)))

# A claim is an item and the indented lines that follow it.
count = 0
for path in ("README.md", CLAIMS):
    claims, inside = [], False
    for number, line in enumerate(read(path).split("\n"), 1):
        if re.match(r" *([-*+]|\d+[.)]) ", line):
            claims.append((number, line))
            inside = True
        elif inside and re.match(r" +\S", line):
            claims[-1] = (claims[-1][0], claims[-1][1] + "\n" + line)
        else:
            inside = False
    for number, claim in claims:
        if not MARKER.search(claim):
            problems.append("%s: %s:%d: a claim with no marker" % (NAME, path, number))
    if not claims:
        problems.append("%s: %s: no claim, so there is nothing to hold" % (NAME, path))
    count += len(claims)

for line in problems:
    print(line, file=sys.stderr)
if problems:
    sys.exit(1)
print("%s: %d claims, each naming a test or a check that exists" % (NAME, count))
PY
