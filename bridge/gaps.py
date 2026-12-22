"""The numbers an equation true wherever it has a value leaves out: those at
which, as typed, it has none, as 0 for x/x = 1.

Every part of the equation as typed that can be without a value is looked
at: a power of 0 to an exponent that is not above 0, a quotient among them,
and the logarithm of 0. The numbers may be complex, as solve's are. One is a
gap only when such a part has no value there, and the gaps are given only
when all of them are known. That the equation is true at every other is not
looked at here: samples.py and operations.py hold it to that first. An
equation
with a part of another kind, as tan x, whose gaps have no end, with one whose
zeros SymPy may list short, as (3/2)ˣ − 1, or with one whose zeros depend on
another name's being 0, as a·x, says cannot-solve instead.
"""

import sympy

from . import roots
from .sentences import Failed

# The functions with a value at every number, real or complex.
DEFINED_EVERYWHERE = (sympy.sin, sympy.cos, sympy.exp, sympy.sinh, sympy.cosh, sympy.Abs)
TEMPLATES = (sympy.Derivative, sympy.Integral, sympy.Sum, sympy.Product, sympy.Limit)


def found(typed, variable):
    """The gaps of the equation `typed`, built with nothing worked out, least
    first, as an answer's roots are ordered."""
    gaps = []
    pending = [typed.lhs, typed.rhs]
    while pending:
        part = pending.pop()
        # As ∫₁² 1/x dx, whose x is its own.
        if variable not in part.free_symbols:
            _with_a_value(part)
            continue
        if isinstance(part, TEMPLATES):
            _of_polynomials(part)
            continue
        pending += part.args
        if isinstance(part, (sympy.Pow, sympy.log)):
            new = _of_a_power(part, variable) if isinstance(part, sympy.Pow) else _zeros(part.args[0], variable)
            for gap in new:
                if all(sympy.simplify(gap - other) != 0 for other in gaps):
                    gaps.append(gap)
        elif isinstance(part, sympy.Function) and not isinstance(part, DEFINED_EVERYWHERE):
            raise Failed("cannot-solve")
    if not all(roots.exact(gap) for gap in gaps):
        raise Failed("cannot-solve")
    return roots.ordered(gaps)


def _worked(part):
    with sympy.evaluate(True):
        return part.doit()


def _with_a_value(part):
    """Refuses a part with no variable in it that has no value, as 1/0."""
    if _worked(part).has(sympy.nan, sympy.zoo, sympy.oo, -sympy.oo):
        raise Failed("cannot-solve")


def _of_polynomials(template):
    """Refuses a template whose parts are not all polynomials, which have a
    value at every number: the derivative of |x| has none at 0, where |x|
    has, and the integral of 1/t from 1 to x none at 0."""
    if isinstance(template, sympy.Limit):
        parts = template.args[:3]
    else:
        parts = [template.args[0]] + [part for limit in template.args[1:] for part in limit.args]
    if not all(_worked(part).is_polynomial(*part.free_symbols) for part in parts):
        raise Failed("cannot-solve")


def _of_a_power(power, variable):
    """The numbers at which `power` is one of 0 to an exponent not above 0,
    other than 0⁰, which is 1."""
    exponent = _worked(power.exp)
    if exponent.is_nonnegative or exponent.is_number and sympy.re(exponent).is_positive:
        return []
    zeros = _zeros(power.base, variable)
    if exponent.is_negative:
        return zeros
    gaps = []
    for zero in zeros:
        value = sympy.simplify(exponent.subs(variable, zero))
        above = sympy.re(value).is_positive
        if value.has(sympy.zoo, sympy.nan) or above is None:
            raise Failed("cannot-solve")
        if not above and value != 0:
            gaps.append(zero)
    return gaps


def _zeros(value, variable):
    """Every number at which `value` is 0, or cannot-solve."""
    value = _worked(value)
    if not value.has(variable):
        if value.is_zero is not False:
            raise Failed("cannot-solve")
        return []
    if isinstance(value, sympy.exp) or isinstance(value, sympy.Pow) and not value.base.has(variable) \
            and value.base.is_zero is False:
        return []
    if isinstance(value, sympy.Abs) or isinstance(value, sympy.Pow) and value.exp.is_positive:
        return _zeros(value.args[0], variable)
    if isinstance(value, sympy.Pow) and value.exp.is_negative:
        return []
    if isinstance(value, sympy.Mul):
        return [zero for item in value.args for zero in _zeros(item, variable)]
    if isinstance(value, sympy.log):
        return _zeros(value.args[0] - 1, variable)
    over = sympy.numer(sympy.together(value))
    if not over.is_polynomial(variable) or not sympy.LC(over, variable).is_number:
        raise Failed("cannot-solve")
    zeros = sympy.solveset(over, variable, sympy.S.Complexes)
    if not isinstance(zeros, sympy.FiniteSet) and zeros is not sympy.S.EmptySet:
        raise Failed("cannot-solve")
    return list(zeros)
