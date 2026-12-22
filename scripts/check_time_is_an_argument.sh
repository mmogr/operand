#!/bin/sh
# For code outside a view that reads the clock or draws a random number: its
# output then differs from run to run for the same input, and a test of it
# cannot be repeated. Time and randomness are passed in as arguments.
#
# A Swift file under Sources, App or SymPyEngine that imports neither SwiftUI nor UIKit
# fails if its code holds one of these, in backticks or not, and with white
# space or a line break around a dot or not:
#
# - the clock: Date() and NSDate(), with .init or not, with no argument or
#   with timeIntervalSinceNow:; a member .timeIntervalSinceNow;
#   Date.timeIntervalSinceReferenceDate; `now` as a member of a capitalised
#   name (Date.now, ContinuousClock.now, DispatchTime.now()); .now,
#   .continuous or .suspending as an implicit member; ContinuousClock() and
#   SuspendingClock(); the names in CLOCKS; and a call to time(...), free or
#   as a member of a capitalised name;
# - a random source: the names in RANDOM; UUID() and NSUUID(), with .init or
#   not; Hasher(), which is seeded afresh in each process; a free call to
#   random(...) or rand(...); and a member call to random, randomElement,
#   shuffled or shuffle with no `using:` argument of its own.
#
# `clock.now` on a clock passed in, a draw given a generator with `using:`,
# and Date(timeIntervalSince1970:) are allowed. A file that imports SwiftUI or
# UIKit is a view's and outside the rule; a module the table in
# scripts/check_boundaries.sh lets import neither is held in every file. The
# tests are outside the rule. An implicit member, or a free function, of one's
# own with a listed name is refused as well. Not seen: a clock or generator reached through
# a typealias, an inferred `.init()`, a metatype such as `(Date).now`, or
# another module; and the order of a Set or a Dictionary, which Swift varies
# from run to run.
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
import swift_imports  # noqa: E402
import swift_source  # noqa: E402
import tree  # noqa: E402

UI = {"SwiftUI", "UIKit"}
CLOCKS = ["CFAbsoluteTimeGetCurrent", "CACurrentMediaTime", "mach_absolute_time", "mach_continuous_time",
          "clock_gettime", "clock_gettime_nsec_np", "gettimeofday", "systemUptime"]
RANDOM = ["SystemRandomNumberGenerator", "arc4random", "arc4random_uniform", "arc4random_buf", "drand48", "erand48",
          "lrand48", "mrand48", "SecRandomCopyBytes", "globallyUniqueString"]
WORD = r"(?<!\w)"
DOT = r"\s*\.\s*"
READS = [("reads the clock", pattern) for pattern in [
    WORD + r"(?:NS)?Date\s*(?:" + DOT + r"init\s*)?\(\s*(?:\)|timeIntervalSinceNow\s*:)",
    DOT + r"timeIntervalSinceNow(?!\w)", WORD + r"(?:NS)?Date" + DOT + r"timeIntervalSinceReferenceDate(?!\w)",
    WORD + r"[A-Z]\w*" + DOT + r"now(?!\w)", WORD + r"(?:ContinuousClock|SuspendingClock)\s*\(\s*\)",
    WORD + r"(?:%s)(?!\w)" % "|".join(CLOCKS), WORD + r"[A-Z]\w*" + DOT + r"time\s*\("]]
READS += [("draws a random number", pattern) for pattern in [
    WORD + r"(?:%s)(?!\w)" % "|".join(RANDOM), WORD + r"(?:NS)?UUID\s*(?:" + DOT + r"init\s*)?\(\s*\)",
    WORD + r"Hasher\s*\(\s*\)"]]
FREE = re.compile(WORD + r"(time|random|rand)\s*\(")
IMPLICIT = re.compile(r"\.\s*(now|continuous|suspending)(?!\w)")
MEMBER = re.compile(r"\.\s*(random|randomElement|shuffled|shuffle)\s*\(")


def arguments(text, start):
    """The arguments of the call whose ( is at <start>, without any nested
    call's."""
    depth, top = 0, []
    for char in text[start:]:
        depth += {"(": 1, ")": -1}.get(char, 0)
        if depth == 0:
            break
        if depth == 1:
            top.append(char)
    return "".join(top)


def findings(text):
    """Each read in <text> as (offset, what, the code)."""
    found = []
    for what, pattern in READS:
        found += [(m.start(), what, m.group(0)) for m in re.finditer(pattern, text)]
    for m in FREE.finditer(text):
        if not text[: m.start()].rstrip().endswith("."):
            found.append((m.start(), "reads the clock" if m.group(1) == "time" else "draws a random number", m.group(0)))
    for m in IMPLICIT.finditer(text):
        before = text[: m.start()].rstrip()
        if not before or not re.match(r"[\w)\]}?!>]", before[-1]):
            found.append((m.start(), "reads the clock", m.group(0)))
    for m in MEMBER.finditer(text):
        if not re.search(r"(?<!\w)using\s*:", arguments(text, m.end() - 1)):
            found.append((m.start(), "draws a random number", m.group(0) + "...) with no using:"))
    return sorted(set(found))


problems = []
counts = {"Sources": 0, "App": 0, "SymPyEngine": 0}
held = 0
for folder in counts:
    if not os.path.isdir(os.path.join(root, folder)):
        problems.append("check_time_is_an_argument: %s does not exist, so its Swift cannot be read" % folder)
for path in tree.files(root, "check_time_is_an_argument"):
    if path.split("/")[0] not in counts or not path.endswith(".swift"):
        continue
    counts[path.split("/")[0]] += 1
    source = swift_source.load(root, path, problems, "check_time_is_an_argument")
    if source is None:
        continue
    lines = source.code()
    found, refused = swift_imports.imports(lines, path)
    for message in refused:
        swift_source.report(problems, "check_time_is_an_argument", message)
    if UI & {module for _, module in found}:
        continue
    held += path not in swift_source.LEFT
    text = "\n".join(lines)
    for offset, what, code in findings(text):
        number = text.count("\n", 0, offset) + 1
        problems.append("check_time_is_an_argument: %s:%d: %s: %s" % (path, number, what, " ".join(code.split())))
for folder, count in counts.items():
    if count == 0:
        problems.append("check_time_is_an_argument: git lists no Swift file under %s, so there is nothing to read there"
                        % folder)

for line in problems:
    print(line, file=sys.stderr)
if problems:
    sys.exit(1)
print("check_time_is_an_argument: %d Swift files under Sources, App and SymPyEngine, %d of them outside a view, read no clock "
      "and draw no random number%s" % (sum(counts.values()) - len(swift_source.LEFT), held, swift_source.left()))
PY
