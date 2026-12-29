"""Writes a SymPy object as a structure, in the order SymPy prints it: the
terms of a sum and the factors of a product as its printer orders them,
never by hash. A quotient is a `div`, a square root a `sqrt`, a root of
index n a `root`, and a float a `decimal` of the digits SymPy prints for it.
A power that is held as it stands (`Held`) is written as it stands.
Any whole number (build.WHOLE_NUMBER) is the constant `whole-number`.

What the form has no place for, or what passes its bounds, is refused with
the key of the sentence that says so.
"""

import sympy

from . import coding
from .build import CONSTANTS, FUNCTIONS, OneSided
from .sentences import Failed

_CONSTANTS = {value: ["constant", name] for name, value in CONSTANTS.items()}
# SymPy's function for each name the app has, but `log`, which SymPy writes
# as a quotient of natural logarithms.
_FUNCTIONS = {function: name for name, function in FUNCTIONS.items() if name != "log"}
_UNDONE = {sympy.Integral: "integral", sympy.Sum: "sum", sympy.Product: "product"}
# The head of a limit asked for from a side, by the side.
_SIDES = {"-": "limit-left", "+": "limit-right"}


class Written:
    """A structure written already, in an order of its own, as a member of a
    family is (families.py). It is held to the form's bounds as any is."""

    def __init__(self, structure):
        self.structure = structure


class Held(sympy.Function):
    """A power to a fraction, what it is of and the fraction, that is written as it stands: SymPy joins it
    with no other power, nor with a power under it, as simplify asks of one that the app would read
    otherwise once it was joined (operations.py)."""
    nargs = 2


def write(value):
    """The structure of a SymPy object, or Failed with its key."""
    structure = _write(value, 1)
    try:
        coding.structure(_plain(structure))
    except coding.Refused:
        raise Failed("too-large") from None
    if len(coding.encoded_structure(structure)) > coding.MAXIMUM_BYTES:
        raise Failed("too-large")
    return structure


def _plain(structure):
    """A copy coding.structure can check, with names as plain str."""
    if isinstance(structure, list):
        return [_plain(item) for item in structure]
    return str(structure) if isinstance(structure, coding.Name) else structure


def _write(value, depth):
    if depth > coding.MAXIMUM_DEPTH:
        raise Failed("too-large")
    if isinstance(value, Written):
        return value.structure
    if isinstance(value, list):
        return ["list"] + [_write(item, depth + 1) for item in value] if len(value) > 1 else _write(value[0], depth)
    if isinstance(value, sympy.MatrixBase):
        return ["matrix"] + [[_write(entry, depth + 2) for entry in value.row(row)] for row in range(value.rows)]
    if value is sympy.zoo or value is sympy.nan:
        raise Failed("not-defined")
    if value is sympy.S.NegativeInfinity:
        return ["mul", -1, ["constant", "infinity"]]
    if value in _CONSTANTS:
        return list(_CONSTANTS[value])
    if isinstance(value, sympy.Integer):
        return int(value)
    if isinstance(value, sympy.Rational):
        return ["div", int(value.p), int(value.q)]
    if isinstance(value, sympy.Float):
        return _decimal(value)
    if isinstance(value, sympy.Symbol):
        if not coding.is_name(value.name):
            raise Failed("could-not-do-this")
        return coding.Name(value.name)
    return _compound(value, depth)


def _compound(value, depth):
    def each(items):
        return [_write(item, depth + 1) for item in items]

    if isinstance(value, sympy.Add):
        return ["add"] + each(value.as_ordered_terms())
    if isinstance(value, (sympy.Mul, sympy.Pow)):
        over, under = value.as_numer_denom()
        if under != 1:
            return ["div", _write(over, depth + 1), _write(under, depth + 1)]
        if isinstance(value, sympy.Mul):
            return ["mul"] + each(_factors(value))
        return _power(*value.args, depth)
    if isinstance(value, Held):
        return _power(*value.args, depth)
    if isinstance(value, sympy.Abs):
        return ["abs"] + each(value.args)
    if isinstance(value, sympy.factorial):
        return ["factorial"] + each(value.args)
    if isinstance(value, sympy.Equality):
        return ["eq"] + each(value.args)
    if isinstance(value, sympy.Tuple):
        return ["tuple"] + each(value.args) if len(value) > 1 else _write(value[0], depth)
    if type(value) in _FUNCTIONS:
        return [_FUNCTIONS[type(value)]] + each(value.args)
    if isinstance(value, sympy.core.function.AppliedUndef) and coding.is_name(value.func.__name__) \
            and value.func.__name__ not in coding.HEADS:
        return [value.func.__name__] + each(value.args)
    return _held(value, depth)


def _power(base, exponent, depth):
    """A power: a square root, a root of index n, or the base and what it is to."""
    if exponent == sympy.S.Half:
        return ["sqrt", _write(base, depth + 1)]
    if isinstance(exponent, sympy.Rational) and exponent.p == 1:
        return ["root", _write(base, depth + 1), int(exponent.q)]
    return ["pow", _write(base, depth + 1), _write(exponent, depth + 1)]


def _factors(product):
    """The factors of a product, sorted by the key SymPy's as_ordered_factors
    sorts by, but with a first negative number whole: −2x has −2 and x, where
    SymPy's has −1, 2 and x. Each number a product holds is a factor of its
    own, so one SymPy keeps undone with a −1 of its own keeps it. Minus
    infinity is −1 and infinity, as `_write` gives it."""
    first = product.args[0]
    commuting, others = product.args_cnc(split_1=first is sympy.S.NegativeInfinity)
    return sorted(commuting, key=lambda factor: factor.sort_key()) + others


def _held(value, depth):
    """An operation SymPy held back undone, as its head of the form."""
    for kind, head in _UNDONE.items():
        if isinstance(value, kind) and len(value.limits) == 1:
            limit = value.limits[0]
            return [head, _write(value.function, depth + 1)] + [_write(part, depth + 1) for part in limit]
    if isinstance(value, sympy.Limit):
        body, variable, target, side = value.args
        # SymPy holds a side for some limits from both, so the head is the
        # side's only for one asked for from a side.
        head = _SIDES[str(side)] if isinstance(value, OneSided) else "limit"
        return [head] + [_write(part, depth + 1) for part in (body, variable, target)]
    if isinstance(value, sympy.Derivative) and len(value.variable_count) == 1 and value.variable_count[0][1] == 1:
        return ["derivative", _write(value.expr, depth + 1), _write(value.variables[0], depth + 1)]
    raise Failed("could-not-do-this")


def _decimal(value):
    """The decimal digits SymPy prints for a float, as an exact decimal."""
    text = sympy.sstr(value, full_prec=True)
    negative = text.startswith("-")
    text = text.lstrip("-")
    mantissa, _, exponent = text.partition("e")
    whole, _, fraction = mantissa.partition(".")
    unscaled = coding.whole(whole + fraction)
    scale = len(fraction) - (coding.whole(exponent.lstrip("+")) if exponent else 0)
    if -scale > coding.MAXIMUM_BYTES:
        # Before its noughts are written out: there may be 200 million,
        # and a reply holds no more than that many bytes.
        raise Failed("too-large")
    if scale < 0:
        unscaled, scale = unscaled * 10 ** -scale, 0
    return ["decimal", -unscaled if negative else unscaled, scale]
