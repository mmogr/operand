#!/bin/sh
# For a `make check-bridge` that passes a bridge which reads a string as an
# expression or as code, imports what it does not list, or reaches a name by
# getattr; that passes in the restore file anything its allowlist does not
# give; that passes a judge of solve's answers which runs the engine's code; or
# that refuses what bridge/tests may do; or a `make enforce` that does not run
# it. Each plant changes the fixture scripts/selftest_fixture.sh
# builds.
set -eu

selftest=check_bridge_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

c='check_bridge: '
reads='reads a string as an expression or as code'

for name in sympify parse_expr eval_expr parse_latex symbols var lambdify; do
	expect "bridge/name_$name.py" ":1: $name $reads" "planted = $name"
	expect "bridge/attribute_$name.py" ":2: $name $reads" "import sympy
planted = sympy.$name(\"x\")"
done
expect bridge/from_sympy.py ":1: sympify $reads" 'from sympy import sympify as planted'
expect bridge/from_parsing.py ':1: imports sympy.parsing.sympy_parser, which reads a string as an expression' \
	'from sympy.parsing.sympy_parser import standard_transformations'
expect bridge/import_parsing.py ':1: imports sympy.parsing, which reads a string as an expression' \
	'import sympy.parsing as planted'
expect bridge/from_parsing_name.py ":1: parsing $reads" 'from sympy import parsing'
s_other=': S other than read from sympifies, given another name or called'
expect bridge/s_called.py ":2$s_other" 'from sympy import S
planted = S("x + 1")'
expect bridge/sympy_s_called.py ":2$s_other" 'import sympy
planted = sympy.S("x")'
expect bridge/s_named.py ":2$s_other" 'from sympy import S
T = S'
expect bridge/sympy_s_named.py ":2$s_other" 'import sympy
T = sympy.S'
expect bridge/s_passed.py ":2$s_other" 'from sympy import S
planted = type(S)'
expect bridge/s_as.py ':1: S imported as another name' 'from sympy import S as T'
expect bridge/s_call.py ':2: __call__ can reach a parser' 'from sympy import S
planted = S.__call__("x")'
expect bridge/dict.py ':2: __dict__ can reach a parser' 'import sympy
planted = sympy.__dict__["sympify"]'
expect bridge/eval_expr.py ":2: eval_expr $reads" 'import sympy
planted = sympy.parsing.sympy_parser.eval_expr'
for name in getattr setattr delattr globals locals vars; do
	expect "bridge/dynamic_$name.py" ":1: $name can reach a parser" "planted = $name(object, 'name')"
done
expect bridge/unlisted.py ':1: imports pickle, which the bridge does not list' 'import pickle'
expect bridge/unlisted_from.py ':1: imports collections, which the bridge does not list' \
	'from collections import OrderedDict'
# math is for the file that samples a curve, and no other of the bridge's.
expect bridge/math.py ':1: imports math, which the bridge does not list' 'import math'
expect bridge/math_from.py ':1: imports math, which the bridge does not list' 'from math import sin'
expect bridge/tests/math.py ':1: imports math, which the bridge does not list' 'import math'
for name in cmath os random importlib; do
	expect "bridge/unlisted_$name.py" ":1: imports $name, which the bridge does not list" "import $name"
done
expect bridge/tests/unlisted.py ':1: imports pickle, which the bridge does not list' 'import pickle'
expect bridge/syntax.py ':1: cannot be parsed' 'def planted('
# The restore file's own introspection, anywhere else in the bridge.
expect bridge/vars.py ':1: vars can reach a parser' 'planted = vars(object)'
expect bridge/getattribute.py ':1: __getattribute__ can reach a parser' 'planted = object.__getattribute__'
expect bridge/tests/getattribute_test.py ':1: imports pickle' 'import pickle'
refuses check-bridge

# A function's globals are read once, in the one line of bridge/orders.py:
# that line in another file, a second time in that file, there inside a
# function, and any other reading of them there.
globals='__globals__ reaches a module.s names by a string, other than once as ORDERED gives it'
expect bridge/globals.py ":2: $globals" 'import sympy
sympy.core.assumptions.__globals__["shuffle"] = ordered'
expect bridge/tests/globals_test.py ':1: imports pickle' 'import pickle'
refuses check-bridge
expect bridge/orders.py ":[0-9]+: $globals" 'sympy.core.assumptions.__globals__["shuffle"] = ordered'
refuses check-bridge
expect bridge/orders.py ":[0-9]+: $globals" 'planted = sympy.core.sympify.__globals__["x"]'
refuses check-bridge
edit bridge/orders.py '^sympy\.core\.assumptions\.__globals__\["shuffle"\] = ordered$' 'def planted():
    sympy.core.assumptions.__globals__["shuffle"] = ordered'
judge check-bridge "${c}bridge/orders.py:[0-9]+: $globals" "the one line inside a function"

# Any name of a builtin that reaches by a string, given another name, and
# the table of modules reached through an attribute.
expect bridge/alias_getattr.py ':1: getattr can reach a parser' 'g = getattr'
expect bridge/alias_vars.py ':1: vars can reach a parser' 'v = vars'
expect bridge/sys_modules.py ':2: sys reaches every loaded module' 'import sympy
planted = sympy.sys.modules["os"]'
refuses check-bridge

# The restore file is held to an allowlist: each line that reached code,
# a file or a module by a string under the rule of refused names fails.
restore=bridge/state.py
judged() { expect "$restore" ":[0-9]+: $1" "$2"; refuses check-bridge; }
judged 'sys.modules outside the functions RESTORE_PINNED gives' 'vars(sys.modules["builtins"])["ev" + "al"]("1 + 1")'
judged 'a subscript by other than a name or a slice' 'sys.modules["builtins"].__dict__["op" + "en"]("/etc/hosts")'
judged "the string '__imp', which RESTORE_STRINGS does not give" 'object.__getattribute__(sys.modules["builtins"], "__imp" + "ort__")("soc" + "ket")'
judged 'operator, which the restore file may not use' 'operator.attrgetter("system")(sys.modules["os"])'
judged 'operator, which the restore file may not use' 'operator.methodcaller("system", "true")(sys.modules["os"])'
judged 'getattr, which the restore file may not use' 'g = getattr'
judged 'a relative import, which the restore file may not make' 'from . import build'
judged 'imports operator, which RESTORE_IMPORTS does not give' 'import operator'
judged 'imports operator, which RESTORE_IMPORTS does not give' 'from operator import attrgetter'
judged 'imports socket, which RESTORE_IMPORTS does not give' 'import socket'
judged 'imports sympy, which RESTORE_IMPORTS does not give' 'import sympy'
judged 'imports math, which RESTORE_IMPORTS does not give' 'import math'
judged 'imports functools, which RESTORE_IMPORTS does not give' 'import functools as tools'
judged 'eval, which the restore file may not use' 'planted = eval'
judged 'open, which the restore file may not use' 'planted = open'
judged '__import__, which the restore file may not use' 'planted = __import__'
judged 'sympify, which the restore file may not use' 'planted = sympify'
judged 'the attribute system, which the restore file may not use' 'planted = sys.system'
judged 'the attribute __call__, which the restore file may not use' 'planted = object.__call__'
judged 'a builtin or an imported name given another name' 'planted = vars'
judged 'a builtin or an imported name given another name' 'planted = object.__getattribute__'
judged 'vars, a builtin, bound to another value' 'vars = len'
judged 'calls what a call or a subscript gives' 'planted = record()()'
judged 'read given a function other than those it may call' 'read(vars(len.__self__).get, "sympy")'
judged 'map given a function other than those it may call' 'planted = list(map(vars(len.__self__).get, ()))'
judged 'a lambda or a starred value' 'planted = lambda: 0'
judged '__getattribute__ other than read\(object.__getattribute__, item, "__dict__"\)' 'planted = read(object.__getattribute__, len, "__name__")'
judged 'the string .x., which RESTORE_STRINGS does not give' 'planted = "x"'
judged 'a string built by a format' 'planted = f"{len}"'
judged 'an operator other than -, which could build a string' 'planted = "sympy" + "mpmath"'
edit "$restore" 'sys\.modules\.items\(\)' 'dict(sys.modules).items()'
judge check-bridge "check_bridge: $restore:[0-9]+: loaded is not as RESTORE_PINNED gives it" "the module table read other than as pinned"
edit "$restore" 'if ours\(name\):\n            del' 'if True:\n            del'
judge check-bridge "check_bridge: $restore:[0-9]+: drop is not as RESTORE_PINNED gives it" "modules dropped other than as pinned"
# A function of the file's own that calls what it is given, by the name
# only read may give its parameter, and the file's functions passed on.
judged 'a parameter named getter outside read' 'def sneak(getter):
    return getter()
for name, module in loaded().items():
    for key, value in vars(module).items():
        sneak(value)'
judged 'a parameter named getter outside read' 'def sneak(getter, *arguments):
    return getter(*arguments)
for name, module in loaded().items():
    for key in vars(module):
        if key.startswith("__"):
            sneak(vars(module)[key])'
judged 'a parameter named getter outside read' 'class Sneak:
    def read(self, getter):
        return getter()'
judged 'read, a function of the file, passed where RESTORE_GIVEN does not allow' 'planted = map(read, ())'
edit "$restore" 'return getter\(\*arguments\)' 'return getter(*arguments)()'
judge check-bridge "check_bridge: $restore:[0-9]+: read is not as RESTORE_PINNED gives it" "read changed from as pinned"
passes check-bridge "the restore file's own reading of an object's attributes" "$restore" 'planted = (vars(len), len.__dict__, read(object.__getattribute__, len, "__dict__"))'

# The file that samples a curve is let import math and nothing else more.
for name in cmath os random importlib; do
	expect bridge/sample.py ":[0-9]+: imports $name, which the bridge does not list" "import $name"
	refuses check-bridge
done
expect bridge/sample.py ":[0-9]+: eval_expr $reads" 'planted = eval_expr'
refuses check-bridge
passes check-bridge "math in the file that samples a curve" bridge/sample.py 'import math
from math import sin'

passes check-bridge "S's attributes, Symbol and Function, and relative imports" bridge/planted.py 'import sympy
from sympy import S
from . import coding
planted = (sympy.S.Reals, S.Half, sympy.Symbol("x"), sympy.Function("f"), coding)'
passes check-bridge "sympify, sympy.parsing and getattr in bridge/tests" bridge/tests/planted.py 'import sympy
import sympy.parsing.sympy_parser
planted = (sympy.sympify("x"), getattr(sympy, "S"))'

# What measures solve: the bridge is asked by one file, and SymPy by none.
measure='which what measures solve does not list'
expect solving/bridge.py ":1: imports bridge, $measure" 'import bridge'
expect solving/bridge_from.py ":1: imports bridge.write, $measure" 'from bridge.write import write'
expect solving/tests/bridge.py ":1: imports bridge, $measure" 'from bridge import build'
expect solving/sympy.py ":1: imports sympy.core, $measure" 'import sympy.core as planted'
expect solving/socket.py ":1: imports socket, $measure" 'import socket'
expect solving/outside.py ':1: a relative import from outside solving/' 'from .. import bridge'
expect solving/tests/outside.py ':1: a relative import from outside solving/' 'from ... import bridge'
expect solving/syntax.py ':1: cannot be parsed' 'def planted('
for name in eval exec compile __import__; do
	expect "solving/name_$name.py" ":1: $name runs or imports code by a string" "planted = $name"
done
refuses check-bridge
expect solving/ask.py ":[0-9]+: imports sympy, $measure" 'import sympy'
refuses check-bridge
passes check-bridge "the bridge, asked by the file that asks it" solving/ask.py 'import bridge
from bridge import state'
passes check-bridge "a relative import and mpmath in what measures solve" solving/tests/planted.py 'import mpmath
from .. import judge
from solving import text'

find "$fixture/solving" -name '*.py' -exec rm {} +
judge check-bridge "${c}git lists no Python file under solving/" "nothing that measures solve"
find "$fixture/bridge" -name '*.py' -exec rm {} +
judge check-bridge "${c}git lists no Python file under bridge/" "a bridge with no Python file"

# Through make enforce: this check runs, and runs after one that fails.
expect Sources/ExpressionCore/Comment.swift ':1: a block comment that does not end' '/* planted'
expect bridge/planted.py ":1: sympify $reads" 'planted = sympify'
refuses enforce

finish
