#!/bin/sh
# For a bridge that reads a string as an expression or as code. The engine
# is given trees, never text (docs/spec.md, "The engine"): what a person
# types is built into SymPy's objects node by node, so no string they type,
# or that names a function, is ever parsed. scripts/check_no_network.sh
# already refuses eval, exec, compile, __import__ and the modules that import
# by a computed name under bridge/. This check refuses, in each Python file
# under bridge/:
#
# - a name or an attribute in PARSERS, each of which reads a string as an
#   expression or as code: sympify, parse_expr, eval_expr and the parsers of
#   sympy.parsing, symbols and var, which read a string of names, and
#   lambdify, which runs code it writes;
# - S, or sympy's attribute S, other than as what an attribute is read
#   from, as in `S.Reals`: `S("x")` sympifies, and so would S given another
#   name (`T = S`), passed on (`type(S)`), imported as another name, or
#   called by `__call__`, which is refused wherever it is read;
# - `__dict__` read anywhere, which reaches a module's names by a string;
# - an import of sympy.parsing, or of a module the bridge's own code does
#   not list in IMPORTS, so a parser cannot come in under another name;
# - getattr, setattr, globals, locals or vars, which can reach a parser by a
#   name the check cannot read.
#
# bridge/tests is not shipped, and none of these holds there: it imports
# what TEST_IMPORTS lists, reaches a name by getattr, as its patching does,
# and calls sympify and sympy.parsing, to test that no request reaches the
# parser.
#
# It does not see a string passed to a SymPy call that sympifies it on the
# way in, such as Symbol's assumptions or a Function's arguments, nor S or a
# parser handed back by a call, such as a function of SymPy's that returns
# one; the bridge's tests make SymPy's parser refuse, and run every worked
# example.
# The files are those scripts/tree.py lists, parsed by the selected Xcode's
# Python. A file it cannot parse, and a bridge/ with no Python file, fail.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
exec xcrun python3 -I - "$root" <<'PY'
import ast
import os
import sys

root = sys.argv[1]
sys.path.insert(0, os.path.join(root, "scripts"))
import tree  # noqa: E402

PARSERS = ["sympify", "parse_expr", "eval_expr", "stringify_expr", "parse_latex", "parse_mathematica",
           "parse_maxima", "symbols", "var", "lambdify"]
UNREAD = ["__call__", "__dict__"]
DYNAMIC = ["getattr", "setattr", "globals", "locals", "vars"]
IMPORTS = ["json", "sympy"]
TEST_IMPORTS = IMPORTS + ["contextlib", "os", "sys", "unittest", "bridge", "sympy.parsing"]

problems = []


def problem(path, node, message):
    problems.append("check_bridge: %s:%d: %s" % (path, getattr(node, "lineno", 1), message))


def listed(name, allowed):
    return any(name == entry or name.startswith(entry + ".") for entry in allowed)


paths = [p for p in tree.files(root, "check_bridge") if p.startswith("bridge/") and p.endswith(".py")]
for path in paths:
    test = path.startswith("bridge/tests/")
    try:
        with open(os.path.join(root, path), encoding="utf-8") as handle:
            parsed = ast.parse(handle.read(), path)
    except (SyntaxError, ValueError, UnicodeDecodeError) as error:
        problems.append("check_bridge: %s:%s: cannot be parsed: %s" % (path, getattr(error, "lineno", 1), error))
        continue
    allowed = TEST_IMPORTS if test else IMPORTS
    parents = {child: node for node in ast.walk(parsed) for child in ast.iter_child_nodes(node)}

    def read_from(node):
        """Whether `node` is only what an attribute is read from."""
        parent = parents.get(node)
        return isinstance(parent, ast.Attribute) and parent.value is node and parent.attr not in UNREAD

    for node in ast.walk(parsed):
        if test and not isinstance(node, (ast.Import, ast.ImportFrom)):
            continue
        if isinstance(node, (ast.Import, ast.ImportFrom)):
            if isinstance(node, ast.ImportFrom) and node.level:
                continue
            modules = [alias.name for alias in node.names] if isinstance(node, ast.Import) else [node.module]
            for name in modules:
                if listed(name, ["sympy.parsing"]) and not test:
                    problem(path, node, "imports %s, which reads a string as an expression" % name)
                elif not listed(name, allowed):
                    problem(path, node, "imports %s, which the bridge does not list" % name)
            if isinstance(node, ast.ImportFrom) and not test:
                for alias in node.names:
                    if alias.name in PARSERS or alias.name == "parsing":
                        problem(path, node, "%s reads a string as an expression or as code" % alias.name)
                    elif alias.name == "S" and alias.asname not in (None, "S"):
                        problem(path, node, "S imported as another name, which can sympify unseen")
        elif isinstance(node, ast.Name) and node.id in PARSERS:
            problem(path, node, "%s reads a string as an expression or as code" % node.id)
        elif isinstance(node, ast.Attribute) and node.attr in PARSERS:
            problem(path, node, "%s reads a string as an expression or as code" % node.attr)
        elif isinstance(node, ast.Attribute) and node.attr in UNREAD:
            problem(path, node, "%s can reach a parser that this check cannot see" % node.attr)
        elif (isinstance(node, ast.Name) and node.id == "S" or isinstance(node, ast.Attribute) and node.attr == "S") \
                and not read_from(node):
            problem(path, node, "S other than read from sympifies, given another name or called")
        elif isinstance(node, ast.Call):
            called = node.func.id if isinstance(node.func, ast.Name) else \
                node.func.attr if isinstance(node.func, ast.Attribute) else None
            if called in DYNAMIC:
                problem(path, node, "%s can reach a parser by a name this check cannot read" % called)

if not paths:
    problems.append("check_bridge: git lists no Python file under bridge/, so there is nothing to check")
for line in problems:
    print(line, file=sys.stderr)
if problems:
    sys.exit(1)
print("check_bridge: %d Python files under bridge/ read no string as an expression or as code" % len(paths))
PY
