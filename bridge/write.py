"""Writes a SymPy object as a structure, in the order SymPy prints it: the
terms of a sum and the factors of a product as its printer orders them,
never by hash. A quotient is a `div`, a square root a `sqrt`, a root of
index n a `root`, and a float a `decimal` of the digits SymPy prints for it.
A whole power of an odd root as the app reads one (rows.OddRoot) is the power
to that fraction.
Any whole number (build.WHOLE_NUMBER) is the first of an answer's, `["whole-number",1]`.

What the form has no place for, or what passes its bounds, is refused with
the key of the sentence that says so.
"""

import sympy

from . import coding, rows
from .build import CONSTANTS, FUNCTIONS, WHOLE_NUMBER, OneSided, as_powers, is_real_power
from .sentences import Failed

_CONSTANTS = {value: ["constant", name] for name, value in CONSTANTS.items()}
_CONSTANTS[WHOLE_NUMBER] = ["whole-number", 1]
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


def write(value, read=False):
    """The structure of a SymPy object, or Failed with its key. `read` where the object is one in the app's
    reading (build.power), to be written so that the app reads it as what it is. A power of SymPy's own to
    a fraction whose denominator is odd is taken there for the principal one, and where the app would read
    it otherwise, as of what may be below 0, it has no one power for it: it is written as the whole power
    of a root of twice the index, as a^(2/3) is (⁶√a)⁴ and the principal cube root of −1 is (⁶√(−1))². That
    is asked of each power as it is written, whatever was joined on the way to it. It is right of a power
    that the building made, or that SymPy joined of such; one SymPy made otherwise after the line was
    built, as where a value was put into an exponent, is for the operation to read again before it is
    written here (operations.py). Without `read` a power is written as it stands, as solve gives one that
    is to be read as the app reads it."""
    # Whether it holds an odd root at all is asked once: where it holds none, nothing is ordered by one.
    parts = value if isinstance(value, list) else [value]
    rooted = any(isinstance(part, sympy.Basic) and part.has(rows.OddRoot) for part in parts)
    structure = _write(value, 1, (read, rooted))
    try:
        coding.structure(_plain(structure), of_an_answer=True)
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


def _write(value, depth, how):
    """The structure of a part at a depth. `how` is whether it is in the app's reading (`write`), and whether
    what is written holds an odd root."""
    if depth > coding.MAXIMUM_DEPTH:
        raise Failed("too-large")
    if isinstance(value, Written):
        return value.structure
    if isinstance(value, list):
        if len(value) == 1:
            return _write(value[0], depth, how)
        return ["list"] + [_write(item, depth + 1, how) for item in value]
    if isinstance(value, sympy.MatrixBase):
        return ["matrix"] + [[_write(entry, depth + 2, how) for entry in value.row(row)] for row in range(value.rows)]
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
    return _compound(value, depth, how)


def _compound(value, depth, how):
    def each(items):
        return [_write(item, depth + 1, how) for item in items]

    if isinstance(value, sympy.Add):
        return ["add"] + each(_terms(value) if how[1] else value.as_ordered_terms())
    if isinstance(value, (sympy.Mul, sympy.Pow)):
        over, under = value.as_numer_denom()
        if under != 1:
            return ["div", _write(over, depth + 1, how), _write(under, depth + 1, how)]
        if isinstance(value, sympy.Mul):
            return ["mul"] + each(_factors(value, how[1]))
        if isinstance(value.base, rows.OddRoot) and value.exp.is_Integer:
            return _power(value.base.args[0], value.exp / value.base.args[1], depth, how)
        if how[0] and value.exp.is_Rational and value.exp.q % 2 and value.exp.q > 1 and is_real_power(value.base):
            twice = 2 * sympy.Integer(value.exp.q)
            return ["pow", _power(value.base, 1 / twice, depth + 1, how), 2 * int(value.exp.p)]
        return _power(*value.args, depth, how)
    if isinstance(value, rows.OddRoot):
        return _power(value.args[0], 1 / value.args[1], depth, how)
    if isinstance(value, sympy.Abs):
        return ["abs"] + each(value.args)
    if isinstance(value, sympy.factorial):
        return ["factorial"] + each(value.args)
    if isinstance(value, sympy.Equality):
        return ["eq"] + each(value.args)
    if isinstance(value, sympy.Tuple):
        return ["tuple"] + each(value.args) if len(value) > 1 else _write(value[0], depth, how)
    if type(value) in _FUNCTIONS:
        return [_FUNCTIONS[type(value)]] + each(value.args)
    if isinstance(value, sympy.core.function.AppliedUndef) and coding.is_name(value.func.__name__) \
            and value.func.__name__ not in coding.HEADS:
        return [value.func.__name__] + each(value.args)
    return _held(value, depth, how)


def _power(base, exponent, depth, how):
    """A power: a square root, a root of index n, or the base and what it is to."""
    if exponent == sympy.S.Half:
        return ["sqrt", _write(base, depth + 1, how)]
    if isinstance(exponent, sympy.Rational) and exponent.p == 1:
        return ["root", _write(base, depth + 1, how), int(exponent.q)]
    return ["pow", _write(base, depth + 1, how), _write(exponent, depth + 1, how)]


def _terms(total):
    """The terms of a sum in the order SymPy prints them. One with an odd root in it (rows.OddRoot) has the
    place it would have were each root SymPy's own power, where that tells its terms apart."""
    powers = {as_powers(term): term for term in total.args}
    if len(powers) < len(total.args):
        return total.as_ordered_terms()
    return [powers[term] for term in sympy.Add(*powers, evaluate=False).as_ordered_terms()]


def _factors(product, rooted):
    """The factors of a product, sorted by the key SymPy's as_ordered_factors
    sorts by, but with a first negative number whole: −2x has −2 and x, where
    SymPy's has −1, 2 and x. Each number a product holds is a factor of its
    own, so one SymPy keeps undone with a −1 of its own keeps it. Minus
    infinity is −1 and infinity, as `_write` gives it."""
    first = product.args[0]
    commuting, others = product.args_cnc(split_1=first is sympy.S.NegativeInfinity)
    return sorted(commuting, key=lambda factor: (as_powers(factor) if rooted else factor).sort_key()) + others


def _held(value, depth, how):
    """An operation SymPy held back undone, as its head of the form. What is inside a limit, a sum, a product
    and an integral from one number to another is written as it stands, as it is built (build.OWN)."""
    for kind, head in _UNDONE.items():
        if isinstance(value, kind) and len(value.limits) == 1:
            limit = value.limits[0]
            how = (how[0] and kind is sympy.Integral and len(limit) == 1, how[1])
            return [head] + [_write(part, depth + 1, how) for part in (value.function, *limit)]
    if isinstance(value, sympy.Limit):
        body, variable, target, side = value.args
        # SymPy holds a side for some limits from both, so the head is the
        # side's only for one asked for from a side.
        head = _SIDES[str(side)] if isinstance(value, OneSided) else "limit"
        return [head] + [_write(part, depth + 1, (False, how[1])) for part in (body, variable, target)]
    if isinstance(value, sympy.Derivative) and len(value.variable_count) == 1 and value.variable_count[0][1] == 1:
        return ["derivative", _write(value.expr, depth + 1, how), _write(value.variables[0], depth + 1, how)]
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
