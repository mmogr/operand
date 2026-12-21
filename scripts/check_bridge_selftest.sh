#!/bin/sh
# For a `make check-bridge` that passes a bridge which reads a string as an
# expression or as code, imports what it does not list, or reaches a name by
# getattr; or that refuses what bridge/tests may do; or a `make enforce` that
# does not run it. Each plant changes the fixture scripts/selftest_fixture.sh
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
for name in getattr setattr globals locals vars; do
	expect "bridge/dynamic_$name.py" ":1: $name can reach a parser" "planted = $name(object, 'name')"
done
expect bridge/unlisted.py ':1: imports pickle, which the bridge does not list' 'import pickle'
expect bridge/unlisted_from.py ':1: imports collections, which the bridge does not list' \
	'from collections import OrderedDict'
expect bridge/tests/unlisted.py ':1: imports pickle, which the bridge does not list' 'import pickle'
expect bridge/syntax.py ':1: cannot be parsed' 'def planted('
refuses check-bridge

passes check-bridge "S's attributes, Symbol and Function, and relative imports" bridge/planted.py 'import sympy
from sympy import S
from . import coding
planted = (sympy.S.Reals, S.Half, sympy.Symbol("x"), sympy.Function("f"), coding)'
passes check-bridge "sympify, sympy.parsing and getattr in bridge/tests" bridge/tests/planted.py 'import sympy
import sympy.parsing.sympy_parser
planted = (sympy.sympify("x"), getattr(sympy, "S"))'

find "$fixture/bridge" -name '*.py' -exec rm {} +
judge check-bridge "${c}git lists no Python file under bridge/" "a bridge with no Python file"

# Through make enforce: this check runs, and runs after one that fails.
expect Sources/ExpressionCore/Comment.swift ':1: a block comment that does not end' '/* planted'
expect bridge/planted.py ":1: sympify $reads" 'planted = sympify'
refuses enforce

finish
