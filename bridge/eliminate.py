"""A matrix's determinant, inverse and reduced row echelon form, with nothing
divided by that is not shown not to be zero (check.is_zero).

A determinant or a pivot that is zero to the check's tolerance and that SymPy
cannot show to be, or not to be, says could-not-do-this: taken for a number
that is not zero, it would give a singular matrix an inverse. One with names
in it is read as they are in general, so [[a, 1], [1, a]] reduces to the
identity, though it does not at a = 1.
"""

import sympy

from . import check
from .sentences import Failed


def _refuse(_):
    raise Failed("could-not-do-this")


def _decided(value):
    """Whether `value` is zero, or a refusal when it is not shown."""
    zero = check.is_zero(value)
    return _refuse(value) if zero is None else zero


def determinant(value):
    """The determinant. SymPy's elimination of a matrix of more than 3 rows
    divides by its pivots; when one cannot be decided it is worked out by a
    method that divides by nothing."""
    try:
        return value.det(iszerofunc=_decided)
    except Failed:
        return value.det(method="berkowitz")


def reduced(value):
    """The reduced row echelon form. SymPy takes the first entry of a column
    that is shown not to be zero as its pivot, and simplifies, which refuses,
    only where a column has none and one that is not decided."""
    found = value.rref(iszerofunc=check.is_zero, simplify=_refuse, pivots=False)
    return found.applyfunc(lambda entry: sympy.Integer(0) if check.is_zero(entry) else entry)


def inverse(value):
    """The inverse, or a refusal when the determinant is zero or cannot be
    told from zero."""
    if _decided(determinant(value)):
        raise Failed("no-inverse")
    # In a domain of SymPy's polynomials the inverse is the adjugate over the
    # determinant, which is not zero. Outside one, SymPy would eliminate with
    # pivots it had not decided.
    if not value.to_DM().domain.is_EXRAW:
        return value.inv()
    size = value.rows
    return reduced(value.row_join(sympy.eye(size)))[:, size:]
