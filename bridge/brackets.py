"""The integral of a power of a bracket with the bracket kept: that of (2x + 3)⁴ is (2x + 3)⁵/10, which SymPy multiplies
out to five terms, and that of x²(x³ + 4)⁶ is (x³ + 4)⁷/21.

One rule finds it (`antiderivative`): where a term of the line is c·u′·uⁿ, for a sum u, a number n that is not −1 and a c
with no variable in it, its antiderivative is c·uⁿ⁺¹/(n + 1). That c·u′ is what stands beside uⁿ is shown exactly, by
polynomials in the parts of the line, so the slope of what is given is the line and is held at no points. The other
terms are integrated as they were. What it gives stands in place of what SymPy found where it is shorter (lengths.py),
and where it divides by a letter, as (ax + b)⁵/(5a) does, it says that the letter is not 0 (operations._by_hand).
"""

import sympy

from . import check, rows, templates


def antiderivative(line, variable, points):
    """An antiderivative of `line` with each bracket that is to a power kept, or None where no term of it is a power
    of a bracket beside a multiple of the bracket's slope."""
    if not isinstance(line, sympy.Expr) or line.has(sympy.Float, sympy.Piecewise):
        return None
    kept, others = [], []
    for term in sympy.Add.make_args(line):
        found = _of_a_term(term, variable)
        (others if found is None else kept).append(term if found is None else found)
    if not kept:
        return None
    if others:
        kept.append(templates.antiderivative(sympy.Add(*others), variable, check.Checks(points)))
    return sympy.Add(*kept)


def _of_a_term(term, variable):
    factors = sympy.Mul.make_args(term)
    for factor in factors:
        base, count = _bracket(factor)
        if not base.is_Add or not base.has(variable) or count in (-1, 0, 1):
            continue
        slope, beside = sympy.diff(base, variable), sympy.Mul(*(other for other in factors if other is not factor))
        times = beside / slope
        if times.has(variable):
            times = sympy.cancel(times)
        if not times.has(variable):
            return _raised(factor, base, count, times)
    return None


def _raised(factor, base, count, times):
    """The antiderivative of `times` the slope of `base` times `factor`, which is that base to the power `count`."""
    whole = sympy.cancel(times * base)
    if not sympy.fraction(whole)[1].free_symbols and sympy.fraction(sympy.cancel(times))[1].free_symbols:
        # That of (ax + bx)⁴ is x(ax + bx)⁴/5, which divides by no letter.
        return whole * factor / (count + 1)
    over, under = sympy.fraction(sympy.together(base))
    if count.is_Integer and under.free_symbols or under.is_Integer and under > 1:
        # That of (x/a + 1)³ is (x + a)⁴/(4a³), and that of (2x − 1/2)⁻⁴ is −8/(6(4x − 1)³) with what cancels cancelled.
        base, factor, times = over, factor.xreplace({base: over}), times / under ** (count + 1)
    over, under = sympy.fraction(sympy.cancel(times / (count + 1)))
    return over * factor * base / sympy.factor_terms(under)


def _bracket(factor):
    """What a factor is a power of, and the number it is to; or 0 and 0 where it is to no number."""
    if factor.is_Pow and factor.exp.is_Rational:
        root, count = factor.as_base_exp()
        return (root.args[0], count / root.args[1]) if isinstance(root, rows.OddRoot) else (root, count)
    if isinstance(factor, rows.OddRoot):
        return factor.args[0], 1 / factor.args[1]
    return sympy.S.Zero, sympy.S.Zero
