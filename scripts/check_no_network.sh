#!/bin/sh
# For source that opens a network connection, which ADR 0001 rules out: the
# app has no server to talk to, and what a person types, plots or
# photographs stays on the device. It fails on:
#
# - a Swift file under Sources, App or SymPyEngine that imports a module in IMPORTS;
#   names, as code, anything in NAMES, in backticks or not; or calls one of
#   the socket functions in SOCKETS as a free function, or as a member of a
#   capitalised name or of `os`, a module or a type, with white space or a
#   line break around the dot or not. A function of one's own of such a name,
#   called free, is refused as well; its declaration is not;
# - a Python file under bridge/ that imports a module in PYTHON, or a
#   submodule of one; or that imports or runs code by a name it computes,
#   which this check cannot read: a module in DYNAMIC_MODULES, a name in
#   DYNAMIC_NAMES, or an attribute in DYNAMIC_ATTRIBUTES;
# - any other file under bridge/. A kind of file the engine needs there joins
#   ALLOWED in the change that needs it.
#
# ADR 0001 names every entry of these lists, and an entry taken out of one
# while the ADR names it fails: the ADR's names, in the backticks of its first
# two bullets, must each be in a list.
#
# It refuses to pass on nothing to read: Sources, App or SymPyEngine missing, no Swift
# file in either, or a bridge/ that holds no Python file. bridge/, the
# engine's Python, does not exist until the engine lands; while it does not,
# the check says so and reads the Swift alone. The files are those
# scripts/tree.py lists. Swift is read by scripts/swift_source.py; Python is
# parsed by the selected Xcode's Python, 3.9.6, and a file it cannot parse,
# such as one that uses later syntax, is refused.
#
# It does not see: Data(contentsOf:), String(contentsOf:) and other
# Foundation calls that open a connection under names not listed; a class or
# a function reached by a string, as NSClassFromString and dlsym do; a
# socket function named without a call, called as a member of an instance, or
# reached through a typealias; a Python name reached by getattr with a
# computed string; and Tests and the engine trial, which are not shipped. Code
# in another language in a folder the package or the app compiles is refused
# by scripts/check_boundaries.sh.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
exec xcrun python3 -I - "$root" <<'PY'
import ast
import os
import re
import sys

root = sys.argv[1]
sys.path.insert(0, os.path.join(root, "scripts"))
import swift_imports  # noqa: E402
import swift_source  # noqa: E402
import tree  # noqa: E402

IMPORTS = ["Network", "CFNetwork", "WebKit", "FoundationNetworking"]
NAMES = ["URLSession", "NSURLSession", "NSURLConnection", "NWConnection", "NWListener", "NWBrowser",
         "WKWebView", "AsyncImage"]
SOCKETS = ["socket", "connect", "bind", "listen", "accept", "getaddrinfo", "gethostbyname", "sendto", "recvfrom"]
PYTHON = ["socket", "_socket", "ssl", "_ssl", "http", "urllib", "ftplib", "smtplib", "poplib", "imaplib", "nntplib",
          "telnetlib", "xmlrpc", "socketserver", "webbrowser", "asyncio", "logging.handlers",
          "multiprocessing.connection", "requests", "urllib3", "httpx", "aiohttp"]
DYNAMIC_MODULES = ["importlib", "imp", "runpy", "pkgutil", "zipimport", "ctypes", "builtins", "code", "timeit", "pydoc"]
DYNAMIC_NAMES = ["__import__", "__builtins__", "exec", "eval", "compile"]
DYNAMIC_ATTRIBUTES = ["__import__", "__builtins__"]
ALLOWED = (".py",)

NAMED = re.compile(r"(?<!\w)(%s)(?!\w)" % "|".join(NAMES))
CALLED = re.compile(r"(?<!\w)(%s)\s*\(" % "|".join(SOCKETS))
QUALIFIER = re.compile(r"(?<![\w.])([A-Z]\w*|os)\Z")

problems = []


def problem(message):
    problems.append("check_no_network: " + message)


def swift(path):
    source = swift_source.load(root, path, problems, "check_no_network")
    if source is None:
        return
    lines = source.code()
    found, refused = swift_imports.imports(lines, path)
    for message in refused:
        swift_source.report(problems, "check_no_network", message)
    for number, module in found:
        if module in IMPORTS:
            problem("%s:%d: imports %s" % (path, number, module))
    text = "\n".join(lines)
    for match in NAMED.finditer(text):
        problem("%s:%d: names %s" % (path, text.count("\n", 0, match.start()) + 1, match.group(1)))
    for match in CALLED.finditer(text):
        before = text[: match.start()].rstrip()
        if swift_source.declared(text, match.start()):
            continue
        if not before.endswith(".") or QUALIFIER.search(before[:-1].rstrip()):
            problem("%s:%d: calls %s" % (path, text.count("\n", 0, match.start()) + 1, match.group(1)))


def listed(name, modules):
    return next((m for m in modules if name == m or name.startswith(m + ".")), None)


def python(path):
    try:
        with open(os.path.join(root, path), "rb") as handle:
            parsed = ast.parse(handle.read().decode("utf-8"), path)
    except UnicodeDecodeError:
        return problem("%s: not UTF-8" % path)
    except (SyntaxError, ValueError) as error:
        return problem("%s:%s: cannot be parsed: %s" % (path, getattr(error, "lineno", "?"), error))
    for node in ast.walk(parsed):
        names = []
        if isinstance(node, ast.Import):
            names = [alias.name for alias in node.names]
        elif isinstance(node, ast.ImportFrom) and node.level == 0:
            names = [node.module] + [node.module + "." + alias.name for alias in node.names]
        elif isinstance(node, (ast.Name, ast.Attribute)):
            name, banned = (node.id, DYNAMIC_NAMES) if isinstance(node, ast.Name) else (node.attr, DYNAMIC_ATTRIBUTES)
            if name in banned:
                problem("%s:%d: %s imports or runs code by a name this check cannot read" % (path, node.lineno, name))
        for name in sorted({listed(n, PYTHON) for n in names} - {None}):
            problem("%s:%d: imports %s" % (path, node.lineno, name))
        for name in sorted({listed(n, DYNAMIC_MODULES) for n in names} - {None}):
            problem("%s:%d: imports %s, which imports or runs code by a name this check cannot read"
                    % (path, node.lineno, name))


paths = tree.files(root, "check_no_network")
counts = {"Sources": 0, "App": 0, "SymPyEngine": 0}
for folder in counts:
    if not os.path.isdir(os.path.join(root, folder)):
        problem("%s does not exist, so its Swift cannot be read" % folder)
for path in paths:
    top = path.split("/")[0]
    if top in counts and path.endswith(".swift"):
        counts[top] += 1
        swift(path)
for folder, count in counts.items():
    if count == 0:
        problem("git lists no Swift file under %s, so there is nothing to read there" % folder)

bridge = [p for p in paths if p.startswith("bridge/")]
if os.path.isdir(os.path.join(root, "bridge")):
    for path in bridge:
        if path.endswith(ALLOWED):
            python(path)
        else:
            problem("%s: not Python, and this check does not read it" % path)
    if not any(p.endswith(ALLOWED) for p in bridge):
        problem("bridge/ holds no Python file that git lists, so there is nothing to read there")
    read = "and %d Python files under bridge/" % len(bridge)
else:
    read = "and no Python: bridge/ does not exist"

ADR = "docs/adr/0001-the-app-opens-no-network-connection.md"
with open(os.path.join(root, ADR), encoding="utf-8") as handle:
    bullets = re.search(r"^- No Swift file.*?(?=^- The App Store)", handle.read(), re.M | re.S)
named = set(re.findall(r"`([^`]+)`", bullets.group(0))) if bullets else set()
if not named:
    problem("%s: cannot find the names it lists" % ADR)
held = set(IMPORTS + NAMES + SOCKETS + PYTHON + DYNAMIC_MODULES + DYNAMIC_NAMES + DYNAMIC_ATTRIBUTES)
for name in sorted(named - held - {"Sources", "App", "SymPyEngine", "bridge/", "os"}):
    problem("%s names %s, which no list here holds" % (ADR, name))

for line in problems:
    print(line, file=sys.stderr)
if problems:
    sys.exit(1)
print("check_no_network: %d Swift files under Sources, App and SymPyEngine, %s%s"
      % (sum(counts.values()) - len(swift_source.LEFT), read, swift_source.left()))
PY
