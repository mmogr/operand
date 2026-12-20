#!/bin/sh
# For a Swift file the source checks would read wrongly: the reader,
# scripts/swift_source.py, taking code for a comment or a literal would hide
# a name or an import from every check that stands on it. Every Swift file
# git lists (scripts/tree.py) fails here, once, when:
#
# - the reader refuses it, or refuses one of its import lines
#   (scripts/swift_imports.py); the other checks pass over such a file when
#   `make enforce` runs them after this one, and fail on it when run alone;
# - the compiler cannot parse it, or has not parsed it within TIMEOUT seconds,
#   since a parse that hangs would otherwise hold the job until its own limit;
#   or it parses its hollow view, in which the reader has blanked every
#   comment and the text of every literal, differently from the file itself;
# - the imports the reader finds are not the ones the compiler finds, line
#   for line, or its regular expression literals are not the compiler's. A
#   regular expression the reader takes for code could hold a backtick or a
#   quote that hides what follows it from the checks and not from the parse.
#
# The compiler is the selected Xcode's, run as `swiftc -frontend -dump-parse
# -swift-version 6`, which parses and does not type-check. Its text form is
# read and not its JSON, which the pinned compiler writes malformed for some
# files. The parse leaves out the code of every #if block, so the lines that
# open, divide and close them (#if, #elseif, #else, #endif) are blanked in
# both texts first, and every branch is parsed as code; a file whose branches
# do not parse together fails. A line that is only #error(...) or
# #warning(...), which would then be raised, is blanked as well. The
# comparison leaves out the value of each literal and the strings an attribute
# is given, which are what the hollow view changes, and the addresses the
# compiler prints. It does not see a reader that takes a comment or a string
# for code: that makes the checks find more, not less.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
exec xcrun python3 -I - "$root" <<'PY'
import concurrent.futures
import os
import re
import subprocess
import sys
import tempfile

root = sys.argv[1]
sys.path.insert(0, os.path.join(root, "scripts"))
import swift_imports  # noqa: E402
import swift_source  # noqa: E402
import tree  # noqa: E402

DIRECTIVE = re.compile(r"\s*#(?:(?:if|elseif|else|endif)(?!\w)|(?:error|warning)\s*\(\s*\)\s*\Z)")
TIMEOUT = 60
# What the hollow view changes, and the addresses a dump prints.
NOISE = re.compile(r'\b0x[0-9a-f]+|\b(?:value|text)="(?:[^"\\]|\\.)*"|\bliteral_capacity=\d+')
ATTRIBUTE = re.compile(r"\s*\(\w+_attr ")
STRING = re.compile(r'"(?:[^"\\]|\\.)*"')
LINE = re.compile(r"range=\[[^\]]*?:(\d+):\d+ - ")
IMPORTED = re.compile(r'^  \(import_decl .*range=\[[^\]]*?:(\d+):\d+ - .* module="([^".]*)')
REGEX = re.compile(r'regex_literal_expr .*?\btext="((?:[^"\\]|\\.)*)"')


def blank_directives(text, code):
    lines = text.split("\n")
    for number, line in enumerate(code):
        if DIRECTIVE.match(line):
            lines[number] = " " * len(lines[number].encode("utf-8"))
    return "\n".join(lines)


class Hung(Exception):
    pass


def parsed(path, text):
    with open(path, "w", encoding="utf-8") as handle:
        handle.write(text)
    try:
        done = subprocess.run(["xcrun", "swiftc", "-frontend", "-dump-parse", "-swift-version", "6", path],
                              stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=TIMEOUT)
    except subprocess.TimeoutExpired:
        raise Hung
    for line in done.stderr.decode("utf-8", "replace").splitlines():
        found = re.search(r":(\d+):\d+: error: (.*)", line)
        if found:
            return None, (int(found.group(1)), found.group(2))
    if done.returncode != 0:
        return None, (0, "exit status %d" % done.returncode)
    return done.stdout.decode("utf-8").split("\n"), None


def compared(line):
    """A line of a parse without what the hollow view changes."""
    line = STRING.sub("", line) if ATTRIBUTE.match(line) else line
    return NOISE.sub("", line)


def regexes(tree):
    """The regular expression literals in a parse, as it escapes them. A
    binding holds its value twice, as written and as processed."""
    found, processed = [], None
    for line in tree:
        depth = len(line) - len(line.lstrip())
        if processed is not None and depth > processed:
            continue
        processed = depth if line.lstrip().startswith("(processed_init=") else None
        if processed is None:
            found += REGEX.findall(line)
    return sorted(found)


def check(path, scratch):
    try:
        source = swift_source.parse(os.path.join(root, path), path)
    except swift_source.SwiftSourceError as error:
        return [str(error)]
    code = source.code()
    found, refused = swift_imports.imports(code, path)
    if refused:
        return refused
    # The parse writes the file's path into a defer and a closure's $0, so
    # both texts are parsed at one path.
    copy = os.path.join(tempfile.mkdtemp(dir=scratch), "File.swift")
    original = blank_directives(source.text, code)
    whole, error = parsed(copy, original)
    if error:
        return ["%s:%d: the compiler does not parse it, with its #if lines blanked: %s" % ((path,) + error)]
    hollow, error = parsed(copy, blank_directives(source.hollow(), code))
    if error or [compared(line) for line in whole] != [compared(line) for line in hollow]:
        line = error[0] if error else 1
        for ours, theirs in zip(whole, [] if error else hollow):
            line = int((LINE.search(ours) or [0, line])[1])
            if compared(ours) != compared(theirs):
                break
        return ["%s:%d: the reader takes code the compiler reads for a comment or a literal, here or before" % (path, line)]
    compiled = sorted((int(m.group(1)), m.group(2)) for m in map(IMPORTED.match, whole) if m)
    if compiled != sorted(found):
        return ["%s: the reader finds the imports %s and the compiler %s" % (path, sorted(found), compiled)]
    literals = sorted(t.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\t", "\\t")
                      for t in source.regexes())
    if literals != regexes(whole):
        return ["%s: the reader finds the regular expressions %s and the compiler %s" % (path, literals, regexes(whole))]
    return []


def outcome(path, scratch):
    try:
        return check(path, scratch)
    except Hung:
        return ["%s: the compiler had not parsed it after %d seconds" % (path, TIMEOUT)]


paths = [p for p in tree.files(root, "check_swift_reads") if p.endswith(".swift")]
if not paths:
    sys.exit("check_swift_reads: git lists no Swift file in %s, so there is nothing to read" % root)
with tempfile.TemporaryDirectory() as scratch, concurrent.futures.ThreadPoolExecutor(max_workers=8) as pool:
    problems = [p for found in pool.map(lambda p: outcome(p, scratch), paths) for p in found]
for line in problems:
    print("check_swift_reads: " + line, file=sys.stderr)
if problems:
    sys.exit(1)
print("check_swift_reads: the reader and the compiler read the %d Swift files alike" % len(paths))
PY
