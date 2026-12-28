"""Whether a root of an equation with its variable under a root of an even index, and another
name in it, is one at every value of that name. One that a way of solving gives may be none:
e²ᵃ is of √x = eᵃ, but not where a is iπ, as √(e²ᵃ) is 1 there and eᵃ is −1."""

import sympy

from . import parameters, surds


def is_shown_at_all(difference, variable, found):
    """Whether each of the roots `found` is shown to be one at every value of the other
    names at which the equation has a value there. It is not asked of an equation with
    no other name, or without its variable under a root of an even index."""
    if not _is_under_a_root(difference, variable) or not parameters.names_of(difference, variable):
        return True
    values = [difference.subs(variable, root).doit() for root in found]
    # What has no name in it is the same at every value, and was shown to be 0.
    return all(not value.free_symbols or surds.is_zero(value) or surds.is_zero(_joined(value)) for value in values)


def _joined(value):
    """`value` with what is under each root in it written as one quotient, as both are in
    √(1/(a − 1) + 1) − √(a/(a − 1)). It is the same wherever it has a value, and so are
    its roots, as nothing is taken out from under one."""
    def one_quotient(part):
        try:
            return sympy.Pow(sympy.cancel(sympy.together(part.base)), part.exp)
        except (sympy.BasePolynomialError, NotImplementedError):
            return part
    return value.replace(lambda part: part.is_Pow and part.base.free_symbols and _index(part) > 1, one_quotient)


def _is_under_a_root(difference, variable):
    return any(_index(power) % 2 == 0 for power in difference.atoms(sympy.Pow) if power.base.has(variable))


def _index(power):
    """What the exponent of a power divides by: 2 for a square root, and 1 where the
    exponent is no fraction."""
    with sympy.evaluate(True):
        exponent = power.exp.doit()
    return exponent.q if exponent.is_Rational else 1
