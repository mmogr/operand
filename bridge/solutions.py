"""The other form of solutions as they are given, `x = −√2, x = √2`: each
that is a number with a part that is not rational with its decimal, and any
other as it is, in the same order.

They are read, and given back, as structures and not as built: a solution
that stays as it is stays as it was sent, and the first form of the reply is
what was asked about, where building it again can write it another way, as
it does the roots of x⁵ = 1.
"""

import sympy

from . import build, coding, operations, write
from .sentences import Failed


def of(expression):
    """The solutions the structure `expression` is, each `["eq", name,
    value]`: one alone, or a list of them. None for any other structure."""
    if not isinstance(expression, list):
        return None
    found = expression[1:] if expression[0] == "list" else [expression]
    if all(isinstance(item, list) and item[0] == "eq" and isinstance(item[1], coding.Name) for item in found):
        return found
    return None


def forms(found):
    """The solutions as they were sent, then with their decimals where any
    has one: each a structure and whether it is approximate. In the second a
    solution holds a decimal only where it is rounded: one that stays as it
    is and was typed with a decimal in it, as 0.25, is written there with the
    fraction the decimal is."""
    first = [(_listed(found), False)]
    decimals = [_decimal(value) for _, _, value in found]
    if all(decimal is None for decimal in decimals):
        return first
    try:
        shown = [["eq", name, _without_decimals(value) if decimal is None else decimal]
                 for (_, name, value), decimal in zip(found, decimals)]
        # Held to the encoded form's bounds together: each may be within them.
        second = write.write(write.Written(_listed(shown)))
    except Failed:
        return first
    return first + [(second, any(map(_holds_decimal, shown)))]


def _listed(found):
    return ["list"] + found if len(found) > 1 else found[0]


def _decimal(value):
    """The decimal of the structure `value`, written, or an exact 0 where it
    is shown to be 0. None where it has none to give (operations.decimal_of),
    as where it is rational, where its real and imaginary parts both are and
    where it holds a letter."""
    built = build.build(value, root=None)
    if not isinstance(built, sympy.Expr):
        return None
    decimal = operations.decimal_of(built)
    try:
        return None if decimal is None else write.write(decimal)
    except Failed:
        return None


def _without_decimals(value):
    return write.write(build.build(value, root=None)) if _holds_decimal(value) else value


def _holds_decimal(structure):
    return isinstance(structure, list) and (structure[0] == "decimal" or any(map(_holds_decimal, structure[1:])))
