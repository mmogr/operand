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
that SymPy takes for a whole number.
"""

import sympy

from . import eliminate
from .coding import Name, Refused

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


def _limits(variable, lower, upper):
    return (variable, lower, upper)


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
        return (-1) ** exponent.p * sympy.Pow(-base, exponent)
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
    "derivative": lambda body, variable: sympy.Derivative(body, variable),
}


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
    built = [build(child) for child in children]
    if head in HEADS:
        if head in ("integral", "sum", "product", "limit", "derivative") and not isinstance(built[1], sympy.Symbol):
            raise Refused("a variable that is not a name")
        return HEADS[head](*built)
    if head in FUNCTIONS:
        return FUNCTIONS[head](*built)
    return sympy.Function(str(head))(*built)
