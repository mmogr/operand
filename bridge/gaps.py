"""The numbers an equation true wherever it has a value leaves out: those at
which, as typed, it has none, as 0 for x/x = 1.

Every part of the equation as typed that can be without a value is looked
at: a power of 0 to an exponent that is not above 0, a quotient among them,
and a function where its record says it has none (rows.py), as the logarithm
of 0. The numbers may be complex, as solve's are. One is a gap only when such
a part has no value there, and the gaps are given only when all of them are
known. That the equation is true at every other is not
looked at here: samples.py and operations.py hold it to that first. An
equation
with a part of another kind, as tan x, whose gaps have no end, with one whose
zeros SymPy may list short, as (3/2)ˣ − 1, says cannot-solve instead. One that
is 0 where a factor with other names in it is, as a·x is, has none at any number
there: those factors are given beside the gaps, which are where none of them is 0.
"""

import sympy

from . import decide, roots, rows
from .sentences import Failed

TEMPLATES = (sympy.Derivative, sympy.Integral, sympy.Sum, sympy.Product, sympy.Limit)


def found(typed, variable):
    """The gaps of the equation `typed`, built with nothing worked out, least
    first, as an answer's roots are ordered, and the factors of other names in what
    it divides by."""
    gaps, factors = [], []

    def is_new(gap):
        # By decimals first: SymPy's simplify of what two roots of a cubic differ by may not end.
        told = [decide.is_zero(gap - other) for other in gaps]
        if None in told or not roots.exact(gap):
            raise Failed("cannot-solve")
        return True not in told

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
        new = []
        if isinstance(part, sympy.Pow):
            new = _of_a_power(part, variable, factors)
        elif isinstance(part, sympy.Function):
            known = rows.record_of(part)
            if known is None:
                raise Failed("cannot-solve")
            new = [gap for zero in known.without_a_value(part.args[0]) for gap in _zeros(zero, variable, factors)]
        for gap in new:
            gaps += [gap] if is_new(gap) else []
    return roots.ordered(gaps), factors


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


def _of_a_power(power, variable, factors):
    """The numbers at which `power` is one of 0 to an exponent not above 0,
    other than 0⁰, which is 1. To a number that is as its record says
    (rows.of_power), and to what has a name in it as that is there. `factors` is as `_zeros` has it."""
    exponent = _worked(power.exp)
    if not exponent.free_symbols:
        return [gap for zero in rows.of_power(exponent).without_a_value(power.base) for gap in _zeros(zero, variable, factors)]
    if exponent.is_nonnegative:
        return []
    zeros = _zeros(power.base, variable, factors)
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


def _zeros(value, variable, factors):
    """Every number at which `value` is 0, or cannot-solve, where none of the `factors` is 0: what has other names in it
    and not the variable is added to them."""
    value = _worked(value)
    if not value.has(variable):
        if value.is_zero is not False and (value.is_zero or not value.free_symbols):
            raise Failed("cannot-solve")
        factors += [value] if value.free_symbols else []
        return []
    if isinstance(value, sympy.exp) or isinstance(value, sympy.Pow) and not value.base.has(variable) \
            and value.base.is_zero is False:
        return []
    if isinstance(value, sympy.Abs) or isinstance(value, sympy.Pow) and value.exp.is_positive:
        return _zeros(value.args[0], variable, factors)
    if isinstance(value, sympy.Pow) and value.exp.is_negative:
        return []
    if isinstance(value, sympy.Mul):
        return [zero for item in value.args for zero in _zeros(item, variable, factors)]
    if isinstance(value, sympy.log):
        return _zeros(value.args[0] - 1, variable, factors)
    over = sympy.numer(sympy.together(value))
    if not over.is_polynomial(variable) or not sympy.LC(over, variable).is_number:
        raise Failed("cannot-solve")
    if _is_past_writing(over, variable):
        raise Failed("cannot-solve")
    zeros = sympy.solveset(over, variable, sympy.S.Complexes)
    if not isinstance(zeros, sympy.FiniteSet) and zeros is not sympy.S.EmptySet:
        raise Failed("cannot-solve")
    return list(zeros)


def _is_past_writing(over, variable):
    """Whether a polynomial with ⅈ in it, as x⁴ + x + ⅈ where tan⁻¹(x⁴ + x) has no value, has a factor whose roots are not
    written short enough to give: by SymPy's formulas for a cubic and a quartic they are not, and some did not end in
    15 s. A power beside a number, and a quadratic in x², have their roots all the same."""
    whole = sympy.Poly(over, variable)
    if not (whole.domain.is_ZZ_I or whole.domain.is_QQ_I):
        return False
    factors = [factor for factor, _ in whole.factor_list()[1]]
    return any(factor.degree() > 2 and len(factor.monoms()) > 2 and [power for power, in factor.monoms()] != [4, 2, 0]
               and not roots.is_a_moved_power(factor.as_expr(), variable) for factor in factors)
