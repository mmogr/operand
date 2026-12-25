"""An equation whose sides differ by a quotient of polynomials with rational
coefficients, as x⁻¹ + x³ = 3 does, as the polynomial whose roots are its roots.

The difference of the sides is read as it was typed, part by part, as one
polynomial over another, U/D, with nothing cancelled, and with it every
polynomial that is divided by anywhere in it (`gaps`). Each root of D is a root of
one of those, so at a number that is a root of none of them the difference has a
value, which is U's there over a number that is not 0: it is 0 where U is. At any
other number the equation as typed divides by 0, and that number is no root of it,
though it be one of U, as 1 is for (x⁵ + x − 2)/(x − 1) = 0. A number that is
divided by is not one of `gaps`: operations.py tells each from 0 first.

Which roots of U those are is not told from their decimals. Of a factor of U that
does not factor further over the rationals, no root is a root of a polynomial with
rational coefficients it does not divide, and every one is of a polynomial it does.
So each factor is kept or left out whole, by a division with or without a
remainder. The product of those kept is the polynomial: its roots are the roots of
the equation, each of them and no other.
"""

import sympy

from .isolate import MOST_DEGREE, polynomial


def numerator(difference, variable):
    """The polynomial whose roots are those of `difference`, a SymPy Poly over the
    rationals with each root once, and of degree 0 where there is none. None where
    `difference` divides by nothing with `variable` in it, is no quotient of
    polynomials over the rationals of a degree to MOST_DEGREE, has no value at any
    number, or is 0 wherever it has one."""
    found = _read(difference, variable)
    if found is None:
        return None
    over, _, gaps = found
    if not gaps or over.is_zero:
        return None
    kept = _constant(1, variable)
    for factor, _ in over.factor_list()[1]:
        if not any(gap.rem(factor).is_zero for gap in gaps):
            kept *= factor
    return kept


def _constant(number, variable):
    return sympy.Poly(number, variable, domain="QQ")


def _read(part, variable):
    """U and D of a part of the difference, and what is divided by in it."""
    if not part.has(variable):
        with sympy.evaluate(True):
            number = part.doit()
        return (_constant(number, variable), _constant(1, variable), ()) if number.is_Rational else None
    whole = polynomial(part, variable)
    if whole is not None:
        return whole, _constant(1, variable), ()
    if part.is_Add or part.is_Mul:
        found = None
        for item in part.args:
            other = _read(item, variable)
            if other is None:
                return None
            found = other if found is None else _joined(found, other, part.is_Add)
            if _is_too_long(found):
                return None
        return found
    if part.is_Pow and not part.exp.has(variable):
        with sympy.evaluate(True):
            exponent = part.exp.doit()
        if not exponent.is_Integer or abs(exponent) > MOST_DEGREE:
            return None
        found = _read(part.base, variable)
        return None if found is None else _to_a_power(found, int(exponent))
    return None


def _joined(one, other, is_sum):
    """The sum or the product of two quotients."""
    (over, under, gaps), (above, below, others) = one, other
    gaps += tuple(gap for gap in others if gap not in gaps)
    if not is_sum:
        return over * above, under * below, gaps
    # Over the least that both divide, so that a sum of quotients by the same
    # polynomial is a quotient by it, and each of its roots a root of a gap.
    shared = under.lcm(below)
    return over * shared.quo(under) + above * shared.quo(below), shared, gaps


def _to_a_power(found, exponent):
    over, under, gaps = found
    if exponent < 0:
        if over.is_zero:
            # 1/0 at every number.
            return None
        over, under, gaps = under, over, gaps + (over,)
    if max(over.degree(), under.degree()) * abs(exponent) > MOST_DEGREE:
        return None
    return over ** abs(exponent), under ** abs(exponent), gaps


def _is_too_long(found):
    return max(found[0].degree(), found[1].degree()) > MOST_DEGREE
