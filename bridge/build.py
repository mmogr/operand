"""Builds SymPy's objects from a structure, node by node, by fixed tables.

A name becomes a Symbol and a function's name an applied function, and no
str reaches a SymPy call that would read it as an expression. A function
named in FUNCTIONS is SymPy's; any other is an undefined function of that
name. A root of odd index of a negative real number is the real root, so ∛(−8)
and (−8)^(1/3) are −2, as solve's root of x³ = −8 is; a root of even index of
a negative number is SymPy's principal root, so √(−4) is 2i. A decimal is
built as the exact rational it writes, never as a float,
and an angle in degrees as its number times π/180, as Degree.swift's
`inRadians` writes it. The constant `whole-number` is a symbol of its own
that SymPy takes for a whole number. A limit is from both sides, and
`limit-left` and `limit-right` from the one: at ∞ only the left has a
meaning and at −∞ only the right, where each is the limit there, and the
other is refused.

SymPy works with infinities as numbers: to it 6/0 is the complex infinity,
and 1 over that is 0. So a part that has no value would be taken up by what
holds it, and 1/(√7 + 6/0) be 0. Here a node that comes out as no value, or
holds one, gives the whole none (not-defined), and so does one that comes
out as ∞ or −∞ where no part of it was (not-finite): atanh 1, and so
1/atanh 1. ∞ that is typed is a number to work with, as SymPy has it: 1/∞
is 0 and ∞ + 1 is ∞. An integral, a sum, a product and a limit are built
and not worked out here: one inside an expression is worked out before the
expression is built, and stands in it as the number it comes to, typed
(templates.placed).
0 to the power of an expression with a name in it, which SymPy writes
with its complex infinity, is no part without a value: it is 0 where the
power is above 0.
"""

import sympy

from . import eliminate
from .coding import Name, Refused
from .sentences import Failed

# Any whole number: the k of a family of solutions, as x = kπ (families.py).
# It is a whole number to SymPy and no name: the name k is another symbol,
# so neither is ever taken for the other.
WHOLE_NUMBER = sympy.Symbol("k", integer=True)
CONSTANTS = {"pi": sympy.pi, "e": sympy.E, "i": sympy.I, "infinity": sympy.oo, "whole-number": WHOLE_NUMBER}
# The functions the app names, and SymPy's for each. `ln` is the natural
# logarithm and `log` the common one, as the keypad has them.
FUNCTIONS = {
    "sin": sympy.sin, "cos": sympy.cos, "tan": sympy.tan, "cot": sympy.cot, "sec": sympy.sec, "csc": sympy.csc,
    "asin": sympy.asin, "acos": sympy.acos, "atan": sympy.atan,
    "sinh": sympy.sinh, "cosh": sympy.cosh, "tanh": sympy.tanh,
    "asinh": sympy.asinh, "acosh": sympy.acosh, "atanh": sympy.atanh,
    "exp": sympy.exp, "ln": sympy.log, "log": lambda x: sympy.log(x, 10),
    "gamma": sympy.gamma, "erf": sympy.erf, "erfi": sympy.erfi, "besselj": sympy.besselj,
}


INFINITIES = (sympy.oo, -sympy.oo)


def _limits(variable, lower, upper):
    return (variable, lower, upper)


class OneSided(sympy.Limit):
    """A limit asked for from one side. SymPy's own limit holds a side for
    one from both, at a target such as ∞·i, so which was asked for is told
    by this and never by the side SymPy holds."""


def _from(side):
    """A limit from `side`, "-" for the left and "+" for the right."""
    def limit(body, variable, target):
        # SymPy takes a limit at ∞ from the left and one at −∞ from the
        # right whatever it is asked: there each is the limit, and the side
        # that has no meaning is refused here.
        if target in (sympy.oo, -sympy.oo):
            if target is (sympy.oo if side == "+" else -sympy.oo):
                raise Refused("no numbers on that side of infinity")
            return sympy.Limit(body, variable, target)
        return OneSided(body, variable, target, dir=side)
    return limit


def _real(base, exponent):
    """base to the power exponent, and for a negative real base and a
    rational exponent whose denominator is odd, the real power. A matrix's
    power is worked out, as a sum or a product of matrices is, a negative one
    from the inverse eliminate.py gives."""
    if isinstance(base, sympy.MatrixBase):
        if isinstance(exponent, sympy.Integer) and exponent < 0 and base.is_square:
            return eliminate.inverse(base) ** -exponent
        return base ** exponent
    if isinstance(exponent, sympy.Rational) and exponent.q % 2 == 1 and exponent.q > 1 \
            and base.is_extended_negative and base.is_number:
        # The sign by whether p is odd: Python's -1 to a negative power is a
        # float.
        return (-1 if exponent.p % 2 else 1) * sympy.Pow(-base, exponent)
    return sympy.Pow(base, exponent)


HEADS = {
    "add": lambda *terms: sympy.Add(*terms),
    "mul": lambda *factors: sympy.Mul(*factors),
    "div": lambda over, under: sympy.Mul(over, sympy.Pow(under, -1)),
    "pow": lambda base, exponent: _real(base, exponent),
    "sqrt": sympy.sqrt,
    "root": lambda radicand, index: _real(radicand, sympy.Pow(index, -1)),
    "abs": sympy.Abs,
    "degrees": lambda number: sympy.Mul(number, sympy.Mul(sympy.pi, sympy.Pow(180, -1))),
    "factorial": sympy.factorial,
    "eq": sympy.Eq,
    "tuple": lambda *items: sympy.Tuple(*items),
    "list": lambda *items: list(items),
    "integral": lambda body, variable, *limits: sympy.Integral(
        body, _limits(variable, *limits) if limits else variable),
    "sum": lambda body, variable, lower, upper: sympy.Sum(body, _limits(variable, lower, upper)),
    "product": lambda body, variable, lower, upper: sympy.Product(body, _limits(variable, lower, upper)),
    "limit": lambda body, variable, target: sympy.Limit(body, variable, target, dir="+-"),
    "limit-left": _from("-"),
    "limit-right": _from("+"),
    "derivative": lambda body, variable: sympy.Derivative(body, variable),
}


# The heads whose second child is the variable they are taken over.
OVER_A_VARIABLE = ("integral", "sum", "product", "limit", "limit-left", "limit-right", "derivative")


def as_typed(structure):
    """The SymPy object a structure is, with nothing worked out as it is
    built, so x/x is still a quotient whose value at 0 is undefined."""
    with sympy.evaluate(False):
        return build(structure)


def build(structure):
    """The SymPy object a structure read by coding.structure is."""
    if isinstance(structure, Name):
        return sympy.Symbol(str(structure))
    if isinstance(structure, int):
        return sympy.Integer(structure)
    head, children = structure[0], structure[1:]
    if head == "constant":
        return CONSTANTS[children[0]]
    if head == "decimal":
        return sympy.Rational(children[0], 10 ** children[1])
    if head == "matrix":
        return sympy.ImmutableMatrix([[build(entry) for entry in row] for row in children])
    if head == "define":
        raise Refused("a definition is not something to work out")
    if head in ("lt", "gt", "le", "ge"):
        raise Refused("no operation takes an inequality")
    built = [build(child) for child in children]
    if head in HEADS:
        if head in OVER_A_VARIABLE and not isinstance(built[1], sympy.Symbol):
            raise Refused("a variable that is not a name")
        return _with_a_value(HEADS[head](*built), built)
    if head in FUNCTIONS:
        return _with_a_value(FUNCTIONS[head](*built), built)
    return sympy.Function(str(head))(*built)


def _with_a_value(made, parts):
    """`made`, which was made of `parts`, where it has a value or is an
    infinity that one of them brought, as the docstring above says: Failed
    otherwise, with the key that says why."""
    if not isinstance(made, sympy.Basic):
        return made
    # 0^(−x), which SymPy writes zoo^x, is left out of what is looked at.
    seen = made.replace(lambda part: part.is_Pow and part.base is sympy.zoo and bool(part.exp.free_symbols),
                        lambda part: sympy.S.One) if made.has(sympy.zoo) else made
    if seen.has(sympy.zoo, sympy.nan):
        raise Failed("not-defined")
    if made.has(*INFINITIES) and not any(isinstance(part, sympy.Basic) and part.has(*INFINITIES) for part in parts):
        raise Failed("not-finite")
    return made


def put(structure, name, replacement):
    """`structure` with `replacement` wherever `name` stands in it and is
    not the variable something in it is taken over: what Substitute is asked
    for, as it would be typed. Refused where the replacement would go into
    an integral, a sum, a product, a limit or a derivative over a variable
    that is a name in the replacement: typed so, that name would be the
    variable's, which it is not, as with k for y in the sum of 1/(y − k)
    over k."""
    return _put(structure, name, replacement, names(replacement))


def names(structure):
    """The names in a structure."""
    if isinstance(structure, Name):
        return {structure}
    if isinstance(structure, int) or structure[0] in ("constant", "decimal"):
        return set()
    rows = structure[1:] if structure[0] == "matrix" else [structure[1:]]
    return set().union(*(names(child) for row in rows for child in row))


def _put(structure, name, replacement, held):
    if isinstance(structure, Name):
        return replacement if structure == name else structure
    if isinstance(structure, int) or structure[0] in ("constant", "decimal"):
        return structure
    head, children = structure[0], structure[1:]
    if head == "matrix":
        return [head] + [[_put(entry, name, replacement, held) for entry in row] for row in children]
    kept = 2 if head in OVER_A_VARIABLE and len(children) > 1 and children[1] == name else 0
    made = [head] + list(children[:kept]) + [_put(child, name, replacement, held) for child in children[kept:]]
    if head in OVER_A_VARIABLE and len(children) > 1 and children[1] in held and made != list(structure):
        raise Refused("a replacement with the variable of what it goes into")
    return made
