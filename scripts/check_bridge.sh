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
# - `__dict__` or `__getattribute__` read anywhere, which reach a module's
#   names, or any object's, by a string; and `__globals__`, which reaches
#   those of a function's module the same way, but for the one line
#   ORDERED gives, once, in ORDERS (bridge/orders.py): SymPy looks its
#   shuffle up by name in a module that its package puts a function over,
#   so the function's globals are the only way to it that is not the
#   table of modules;
# - an import of sympy.parsing, or of a module the bridge's own code does
#   not list in IMPORTS, so a parser cannot come in under another name. One
#   file, SAMPLER (bridge/sample.py), may import math as well, for the
#   functions of a double a curve is sampled with;
# - getattr, setattr, delattr, globals, locals or vars, named at all, called
#   or given another name, which can reach a parser by a name the check
#   cannot read;
# - an attribute named sys or modules, as in `sympy.sys.modules`, which
#   reaches every loaded module by a string.
#
# One file, RESTORE (bridge/state.py), puts SymPy's state back after a
# request that did not run to its end, and to find that state it reads
# Python's own objects. It is held to an allowlist instead, and anything in
# it the lists below do not name fails:
#
# - imports: exactly RESTORE_IMPORTS, each by its own name, none relative;
# - names: those the file defines, and the builtins in RESTORE_BUILTINS. A
#   builtin is not bound to a name of its own, or rebound, and a name of
#   Python's builtins the list leaves out is refused, getattr and eval among
#   them;
# - attributes: those in RESTORE_ATTRIBUTES, and the fields and methods of
#   the file's own classes, set as `self.<name>` or defined. `object.__getattribute__` only
#   as the getter `read` is given, with the name "__dict__"; `sys` only as
#   `sys.modules`, and that only in the functions RESTORE_PINNED gives,
#   which must be as written there;
# - calls: of a builtin listed, a name the file defines at its top level, an
#   attribute listed, or a parameter RESTORE_CALLED names, which only `read`
#   may have, as RESTORE_PINNED gives it; a function of the file is passed
#   only where RESTORE_GIVEN allows; nothing returned
#   by a call or a subscript is called, and the calls that call what they
#   are given, `read` and `map`, are given only what RESTORE_GIVEN allows.
#   No lambda, no `*` but into the getter, and no builtin or imported name,
#   or attribute of one, given another name;
# - subscripts: by a name or a slice, never by a string or a number, so no
#   key is written or worked out; the strings the file holds, docstrings
#   aside, are only those of RESTORE_STRINGS, and no string is built by `+`,
#   `%` or a format.
#
# bridge/tests is not shipped, and none of these holds there: it imports
# what TEST_IMPORTS lists, reaches a name by getattr, as its patching does,
# and calls sympify and sympy.parsing, to test that no request reaches the
# parser.
#
# solving/ is not shipped either: it asks the bridge for equations and judges
# the replies (docs/adr, "Solve is one method with rows"), and a judge that ran
# the engine's code would pass the engine's mistakes. It is held to more than
# bridge/tests is: each Python file in it imports only what MEASURE_IMPORTS
# lists, none of SymPy; the bridge is imported by ASKS (solving/ask.py) alone,
# which works out no answer; and none names what runs or imports code by a
# string (UNRUN), which scripts/check_no_network.sh refuses in bridge/tests.
#
# It does not see a string passed to a SymPy call that sympifies it on the
# way in, such as Symbol's assumptions or a Function's arguments, nor S or a
# parser handed back by a call, such as a function of SymPy's that returns
# one; the bridge's tests make SymPy's parser refuse, and run every worked
# example.
# The files are those scripts/tree.py lists, parsed by the selected Xcode's
# Python. A file it cannot parse, and a bridge/ or a solving/ with no Python
# file, fail.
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
UNREAD = ["__call__", "__dict__", "__getattribute__"]
# The one file that may read a function's globals, and the one statement
# it may read them in, once.
ORDERS = "bridge/orders.py"
ORDERED = 'sympy.core.assumptions.__globals__["shuffle"] = ordered\n'
RESTORE = "bridge/state.py"
# All the restore file may import: a module by name, or names from it.
RESTORE_IMPORTS = {("functools", None), ("sys", None), ("types", None), ("weakref", None),
                   ("array", ("array",)), ("collections", ("OrderedDict", "deque")), ("operator", ("is_",)),
                   ("threading", ("local",))}
RESTORE_BUILTINS = {"AttributeError", "ValueError", "all", "bool", "bytes", "classmethod", "complex", "dict", "float",
                    "frozenset", "id", "int", "isinstance", "len", "list", "map", "object", "property", "set",
                    "staticmethod", "str", "tuple", "type", "vars", "zip", "None", "True", "False"}
RESTORE_ATTRIBUTES = {
    # What the walker reads of a module, class, function, cell, method,
    # property, partial, cache or slot.
    "__name__", "__module__", "__mro__", "__closure__", "__defaults__", "__kwdefaults__", "__dict__",
    "__wrapped__", "__func__", "__self__", "fget", "fset", "fdel", "func", "args", "keywords", "cell_contents",
    "__get__", "__set__", "__delete__", "cache_clear", "lru_cache", "partial",
    # The kinds it tells apart.
    "ModuleType", "FunctionType", "MethodType", "MemberDescriptorType", "WeakKeyDictionary", "WeakValueDictionary",
    # What it does to a dictionary, list, set or class, and to a name.
    "keys", "values", "items", "get", "clear", "update", "extend", "append", "add", "pop", "startswith",
    "__setattr__", "__delattr__", "__getattribute__", "modules",
}
RESTORE_STRINGS = {"sympy", "mpmath", "sympy.", "mpmath.", "functools", "__", "_count", "__dict__"}
RESTORE_CALLED = {"getter"}
# What the calls that call what they are given may be given: `read` a
# getter of the walker's, `map` only `is_`.
RESTORE_GIVEN = {
    "read": lambda node: isinstance(node, ast.Name) and node.id == "cell_value"
    or isinstance(node, ast.Attribute) and node.attr in ("__get__", "__getattribute__"),
    "map": lambda node: isinstance(node, ast.Name) and node.id == "is_",
}
RESTORE_PINNED = {
    "loaded": "def loaded():\n    return {name: module for name, module in sys.modules.items() if ours(name)}\n",
    "drop": "def drop(names):\n    for name in names:\n        if ours(name):\n            del sys.modules[name]\n",
    # The one function that calls what it is given.
    "read": "def read(getter, *arguments):\n    try:\n        return getter(*arguments)\n"
            "    except (AttributeError, ValueError):\n        return ABSENT\n",
}
DYNAMIC = ["getattr", "setattr", "delattr", "globals", "locals", "vars"]
BUILTINS = set(dir(__builtins__))
IMPORTS = ["json", "sympy"]
# The one file that works in doubles, and what it may import besides.
SAMPLER = "bridge/sample.py"
SAMPLER_IMPORTS = IMPORTS + ["math"]
TEST_IMPORTS = IMPORTS + ["contextlib", "os", "sys", "unittest", "bridge", "sympy.parsing"]
# What measures solve, the one file of it that asks the bridge, and what they
# may import.
MEASURE, ASKS = "solving/", "solving/ask.py"
MEASURE_IMPORTS = ["collections", "fractions", "itertools", "json", "math", "os", "random", "re", "signal", "sys", "time", "unittest",
                   "mpmath", "solving"]
UNRUN = ["__import__", "__builtins__", "exec", "eval", "compile"]

problems = []


def problem(path, node, message):
    problems.append("check_bridge: %s:%d: %s" % (path, getattr(node, "lineno", 1), message))


def listed(name, allowed):
    return any(name == entry or name.startswith(entry + ".") for entry in allowed)


def restore_rule(path, parsed):
    """The problems of the restore file against its allowlist."""
    parents = {child: node for node in ast.walk(parsed) for child in ast.iter_child_nodes(node)}
    pinned = {name: ast.dump(ast.parse(text).body[0]) for name, text in RESTORE_PINNED.items()}
    defined, top = set(), set()
    for node in parsed.body:
        if isinstance(node, (ast.FunctionDef, ast.ClassDef)):
            top.add(node.name)
    for node in ast.walk(parsed):
        if isinstance(node, (ast.FunctionDef, ast.ClassDef)):
            defined.add(node.name)
        elif isinstance(node, ast.arg):
            defined.add(node.arg)
        elif isinstance(node, ast.Name) and isinstance(node.ctx, (ast.Store, ast.Del)):
            defined.add(node.id)
        elif isinstance(node, ast.alias):
            defined.add(node.asname or node.name)
    docstrings = {id(body[0].value) for body in
                  [parsed.body] + [n.body for n in ast.walk(parsed) if isinstance(n, (ast.FunctionDef, ast.ClassDef))]
                  if body and isinstance(body[0], ast.Expr) and isinstance(body[0].value, ast.Constant)}

    def within(node):
        while node in parents:
            node = parents[node]
            if isinstance(node, ast.FunctionDef):
                return node
        return None

    methods = {item.name for node in ast.walk(parsed) if isinstance(node, ast.ClassDef)
               for item in node.body if isinstance(item, ast.FunctionDef)}
    imported = {alias.asname or alias.name for node in ast.walk(parsed) if isinstance(node, (ast.Import, ast.ImportFrom))
                for alias in node.names}
    own = methods | {node.attr for node in ast.walk(parsed) if isinstance(node, ast.Attribute)
                     and isinstance(node.ctx, ast.Store) and isinstance(node.value, ast.Name) and node.value.id == "self"}
    own -= {"modules", "sys", "__getattribute__"}
    def in_read(node):
        """Whether `node` is in the file's own top-level function read."""
        function = within(node)
        return function is not None and function.name == "read" and parents.get(function) is parsed

    for name, dump in pinned.items():
        found = [n for n in parsed.body if isinstance(n, ast.FunctionDef) and n.name == name]
        if not found or ast.dump(found[0]) != dump:
            problem(path, found[0] if found else parsed, "%s is not as RESTORE_PINNED gives it" % name)
    for node in ast.walk(parsed):
        if isinstance(node, (ast.Import, ast.ImportFrom)):
            if isinstance(node, ast.ImportFrom) and node.level:
                problem(path, node, "a relative import, which the restore file may not make")
                continue
            entries = [(alias.name, None) for alias in node.names] if isinstance(node, ast.Import) \
                else [(node.module, tuple(alias.name for alias in node.names))]
            for entry in entries:
                if entry not in RESTORE_IMPORTS or any(alias.asname for alias in node.names):
                    problem(path, node, "imports %s, which RESTORE_IMPORTS does not give" % (entry[0],))
        elif isinstance(node, ast.Name):
            if isinstance(node.ctx, ast.Load) and node.id not in defined and node.id not in RESTORE_BUILTINS:
                problem(path, node, "%s, which the restore file may not use" % node.id)
            elif isinstance(node.ctx, ast.Load) and node.id in top:
                call = parents.get(node)
                called = isinstance(call, ast.Call) and call.func is node
                given = isinstance(call, ast.Call) and isinstance(call.func, ast.Name) and call.args[:1] == [node] \
                    and call.func.id in RESTORE_GIVEN and RESTORE_GIVEN[call.func.id](node)
                if not called and not given:
                    problem(path, node, "%s, a function of the file, passed where RESTORE_GIVEN does not allow" % node.id)
            elif not isinstance(node.ctx, ast.Load) and node.id in BUILTINS:
                problem(path, node, "%s, a builtin, bound to another value" % node.id)
        elif isinstance(node, (ast.FunctionDef, ast.ClassDef, ast.arg)):
            name = node.arg if isinstance(node, ast.arg) else node.name
            if name in BUILTINS:
                problem(path, node, "%s, a builtin, bound to another value" % name)
            elif isinstance(node, ast.arg) and name in RESTORE_CALLED and not in_read(node):
                problem(path, node, "a parameter named %s outside read, which alone calls what it is given" % name)
        elif isinstance(node, ast.Attribute):
            if node.attr not in RESTORE_ATTRIBUTES and node.attr not in own:
                problem(path, node, "the attribute %s, which the restore file may not use" % node.attr)
            elif node.attr == "modules" or isinstance(node.value, ast.Name) and node.value.id == "sys":
                function = within(node)
                if node.attr != "modules" or function is None or function.name not in RESTORE_PINNED \
                        or parents[function] is not parsed:
                    problem(path, node, "sys.modules outside the functions RESTORE_PINNED gives")
            elif node.attr == "__getattribute__":
                call = parents.get(node)
                if not (isinstance(node.value, ast.Name) and node.value.id == "object" and isinstance(call, ast.Call)
                        and isinstance(call.func, ast.Name) and call.func.id == "read" and call.args[:1] == [node]
                        and len(call.args) == 3 and isinstance(call.args[2], ast.Constant)
                        and call.args[2].value == "__dict__"):
                    problem(path, node, "__getattribute__ other than read(object.__getattribute__, item, \"__dict__\")")
        elif isinstance(node, ast.Call):
            func = node.func
            if isinstance(func, ast.Name):
                if func.id not in RESTORE_BUILTINS and func.id not in top \
                        and not (func.id in RESTORE_CALLED and in_read(node)):
                    problem(path, node, "calls %s, which is not a builtin listed or a function of the file" % func.id)
                elif func.id in RESTORE_GIVEN and not (node.args and RESTORE_GIVEN[func.id](node.args[0])):
                    problem(path, node, "%s given a function other than those it may call" % func.id)
            elif not isinstance(func, ast.Attribute):
                problem(path, node, "calls what a call or a subscript gives")
        elif isinstance(node, (ast.Lambda, ast.Starred)) and not (
                isinstance(node, ast.Starred) and isinstance(parents.get(node), ast.Call)
                and isinstance(parents[node].func, ast.Name) and parents[node].func.id == "getter"):
            problem(path, node, "a lambda or a starred value, which the restore file may not use")
        elif isinstance(node, (ast.Assign, ast.AnnAssign, ast.NamedExpr)) and node.value is not None:
            root = node.value
            while isinstance(root, ast.Attribute):
                root = root.value
            if isinstance(root, ast.Name) and (root.id in BUILTINS or root.id in imported) and root is not node.value \
                    or isinstance(node.value, ast.Name) and (node.value.id in BUILTINS or node.value.id in imported) \
                    and node.value.id not in ("None", "True", "False"):
                problem(path, node, "a builtin or an imported name given another name")
        elif isinstance(node, ast.Subscript):
            key = node.slice.value if isinstance(node.slice, ast.Index) else node.slice
            if not isinstance(key, (ast.Name, ast.Slice)):
                problem(path, node, "a subscript by other than a name or a slice")
        elif isinstance(node, ast.Constant) and isinstance(node.value, str):
            if id(node) not in docstrings and node.value not in RESTORE_STRINGS:
                problem(path, node, "the string %r, which RESTORE_STRINGS does not give" % node.value)
        elif isinstance(node, (ast.JoinedStr, ast.FormattedValue)):
            problem(path, node, "a string built by a format")
        elif isinstance(node, ast.BinOp) and not isinstance(node.op, ast.Sub):
            problem(path, node, "an operator other than -, which could build a string")


def measure_rule(path, parsed):
    """The problems of a file that measures solve."""
    allowed = MEASURE_IMPORTS + ["bridge"] * (path == ASKS)
    for node in ast.walk(parsed):
        if isinstance(node, ast.ImportFrom) and node.level > len(path.split("/")) - 1:
            problem(path, node, "a relative import from outside solving/")
        elif isinstance(node, ast.Import) or isinstance(node, ast.ImportFrom) and not node.level:
            for name in [alias.name for alias in node.names] if isinstance(node, ast.Import) else [node.module]:
                if not listed(name, allowed):
                    problem(path, node, "imports %s, which what measures solve does not list" % name)
        elif isinstance(node, ast.Name) and node.id in UNRUN or isinstance(node, ast.Attribute) and node.attr in UNRUN[:2]:
            problem(path, node, "%s runs or imports code by a string" % (node.id if isinstance(node, ast.Name) else node.attr))


def parse(path):
    """A file parsed, or None and its problem."""
    try:
        with open(os.path.join(root, path), encoding="utf-8") as handle:
            return ast.parse(handle.read(), path)
    except (SyntaxError, ValueError, UnicodeDecodeError) as error:
        problems.append("check_bridge: %s:%s: cannot be parsed: %s" % (path, getattr(error, "lineno", 1), error))
        return None


files = tree.files(root, "check_bridge")
measures = [p for p in files if p.startswith(MEASURE) and p.endswith(".py")]
for path in measures:
    parsed = parse(path)
    if parsed is not None:
        measure_rule(path, parsed)
paths = [p for p in files if p.startswith("bridge/") and p.endswith(".py")]
for path in paths:
    test = path.startswith("bridge/tests/")
    parsed = parse(path)
    if parsed is None:
        continue
    if path == RESTORE:
        restore_rule(path, parsed)
        continue
    allowed = TEST_IMPORTS if test else SAMPLER_IMPORTS if path == SAMPLER else IMPORTS
    parents = {child: node for node in ast.walk(parsed) for child in ast.iter_child_nodes(node)}

    def read_from(node):
        """Whether `node` is only what an attribute is read from."""
        parent = parents.get(node)
        return isinstance(parent, ast.Attribute) and parent.value is node and parent.attr not in UNREAD

    ordered = [node for node in ast.walk(parsed) if isinstance(node, ast.Attribute) and node.attr == "__globals__"]
    for place, node in enumerate([] if test else ordered):
        statement = node
        while statement in parents and not isinstance(statement, ast.stmt):
            statement = parents[statement]
        if path != ORDERS or place or ast.dump(statement) != ast.dump(ast.parse(ORDERED).body[0]) \
                or parents.get(statement) is not parsed:
            problem(path, node, "__globals__ reaches a module's names by a string, other than once as ORDERED gives it")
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
        elif isinstance(node, ast.Name) and node.id in DYNAMIC:
            problem(path, node, "%s can reach a parser by a name this check cannot read" % node.id)
        elif isinstance(node, ast.Attribute) and node.attr in ("sys", "modules"):
            problem(path, node, "%s reaches every loaded module by a string" % node.attr)
        elif isinstance(node, ast.Name) and node.id in PARSERS:
            problem(path, node, "%s reads a string as an expression or as code" % node.id)
        elif isinstance(node, ast.Attribute) and node.attr in PARSERS:
            problem(path, node, "%s reads a string as an expression or as code" % node.attr)
        elif isinstance(node, ast.Attribute) and node.attr in UNREAD:
            problem(path, node, "%s can reach a parser that this check cannot see" % node.attr)
        elif (isinstance(node, ast.Name) and node.id == "S" or isinstance(node, ast.Attribute) and node.attr == "S") \
                and not read_from(node):
            problem(path, node, "S other than read from sympifies, given another name or called")
        elif isinstance(node, ast.Attribute) and node.attr in DYNAMIC:
            problem(path, node, "%s can reach a parser by a name this check cannot read" % node.attr)

if not paths:
    problems.append("check_bridge: git lists no Python file under bridge/, so there is nothing to check")
if not measures:
    problems.append("check_bridge: git lists no Python file under solving/, so there is nothing to check")
for line in problems:
    print(line, file=sys.stderr)
if problems:
    sys.exit(1)
print("check_bridge: %d Python files under bridge/ read no string as an expression or as code, and of %d under solving/ "
      "only %s imports the bridge" % (len(paths), len(measures), ASKS))
PY
