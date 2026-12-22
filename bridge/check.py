"""The checks a result passes before it is given: a root substituted back
into its equation, and an antiderivative differentiated and compared with
the integrand. A result that fails says check-failed and is not given.
"""

import sympy

from .sentences import Failed


def zero(value):
    """Whether SymPy finds `value` to be zero."""
    return sympy.simplify(value) == 0


def antiderivative(found, integrand, variable):
    """`found`, once its derivative by `variable` is found to be `integrand`.
    One SymPy hands back undone says no-antiderivative."""
    if found.has(sympy.Integral):
        raise Failed("no-antiderivative")
    if not zero(sympy.diff(found, variable) - integrand):
        raise Failed("check-failed")
    return found
