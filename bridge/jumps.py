"""Where a line, an antiderivative of it or an answer may have a break, and an antiderivative with fewer of them.

What an antiderivative comes to at one end less what it comes to at the other is the integral only where it goes from
the one to the other without a jump: p·ln(p − x) − p·ln(x − p) is another number past p than before it. A value may
have a break only where a root, a logarithm or an inverse is of 0 or crosses its cut, or where something is divided by
0, and all of those places are where one of a few things is 0 (`breaks`). areas.py cuts the range at those of the line,
and tries each letter in every stretch that they part its values into (`edges`): from one end of a stretch to the other
nothing has a break that it had not, so an answer that is right in part of it is right in all of it but for what is said
there."""

import sympy

from . import rows, state

# The most of what may break that is looked at, how long each may be, and the highest degree of one whose double roots
# are looked for, and of two whose common ones are.
MOST_BREAKS, LONGEST, HIGHEST, HIGHEST_OF_TWO = 6, 60, 4, 2


def breaks(value, variable=None):
    """What of `value`, with letters in it, may have a break where it is 0, once for all that are a number times it: what
    is under each root and in each logarithm, or divides, or is 1 or −1 in an inverse, by its factors; and of what is not
    real its real part and what i is times, as it crosses a cut where the one is 0. Those with the variable in them, and of
    what divides them; or, with none, all that has a letter in it."""
    found = {}
    for part in sympy.preorder_traversal(value):
        if not (part.has(variable) if variable is not None else part.free_symbols) or part.free_symbols - value.free_symbols:
            # One with the name that a sum over the roots of a polynomial runs over is no one thing.
            continue
        if part.is_Pow and part.base.is_number:
            continue
        if part.is_Pow and not part.exp.is_nonnegative or isinstance(part, (sympy.log, sympy.Abs, rows.OddRoot)) \
                or part.is_Pow and part.exp.is_Rational and not part.exp.is_Integer:
            under = [part.args[0]]
        else:
            # An inverse has a break at minus each end of its cut too, as cosh⁻¹ of what is not real has at −1.
            axis, *ends = rows.record(type(part)).cut or (0,)
            under = [part.args[0] - way * end * sympy.I ** axis for end in ends if end.is_positive and end.is_finite
                     for way in (1, -1) if not axis or part.has(sympy.I)]
        for each in under:
            for factor in _factors(each):
                found.setdefault(_but_for_a_number(factor), factor)
    return list(found.values())


def _factors(value):
    """The factors with a letter in them of a value's numerator and denominator, or of its two parts where it is not real."""
    if sympy.count_ops(value) > LONGEST:
        return [value]
    real = {name: sympy.Dummy(name.name, real=True) for name in value.free_symbols}
    back = {name: letter for letter, name in real.items()}
    found = []
    try:
        for whole in sympy.fraction(sympy.together(value)):
            parts = sympy.expand(whole.xreplace(real)).as_real_imag() if whole.has(sympy.I) else (whole,)
            for part in parts:
                part = part.xreplace(back)
                factors = [factor for factor, _ in sympy.factor_list(part)[1]] if part.is_polynomial() else \
                    sympy.Mul.make_args(sympy.factor_terms(part))
                found += [factor for factor in factors if factor.free_symbols]
    except (sympy.PolynomialError, NotImplementedError, ValueError):
        return [value]
    return found


def _but_for_a_number(value):
    """A value over the number it is times, which is the same for each that is a number times it."""
    return value.as_coeff_Mul()[1] if not value.is_Add else sympy.expand(value).primitive()[1] * (
        -1 if sympy.expand(value).could_extract_minus_sign() else 1)


def edges(values, found, variable, ends):
    """What parts the values of the letters where it is 0, for an integral of a line from one to another of `ends` and an
    answer `found`: `values` are the line and its antiderivatives. A break of those comes to an end, or two of them come
    together or go off, where one of these is 0, and the answer has a break of its own."""
    made = []
    within = [each for each in breaks(sympy.Tuple(*values), variable) if each.has(variable)][:MOST_BREAKS]
    try:
        for each in within:
            made += [each.subs(variable, end) for end in ends if end.is_finite is not False]
            degree = sympy.degree(each, variable) if each.is_polynomial(variable) else 0
            if degree:
                made.append(sympy.LC(each, variable))
            if 1 < degree <= HIGHEST:
                made.append(sympy.discriminant(each, variable))
        flat = [each for each in within if each.is_polynomial(variable) and sympy.degree(each, variable) <= HIGHEST_OF_TWO]
        made += [sympy.resultant(one, other, variable) for place, one in enumerate(flat) for other in flat[:place]]
    except Exception:  # noqa: BLE001 - what SymPy fails at here leaves those that are found
        state.restore()
    parted = {}
    for each in (*made, *breaks(sympy.Tuple(*values, found))):
        if each.has(variable) or each.has(sympy.nan, sympy.zoo, sympy.oo):
            continue
        for factor in _factors(each):
            parted.setdefault(_but_for_a_number(factor), factor)
    return list(parted)


def with_one_logarithm(found, line, variable):
    """An antiderivative with each logarithm in it of what is a number times what another is of as that one, from which it
    differs by a number on each side of where both are of 0: x·ln(p − x) − p·ln(x − p) as (x − p)·ln(p − x). Those of
    the line are kept."""
    kept = []
    for logarithm in (part for value in (line, found) for part in sorted(value.atoms(sympy.log), key=sympy.default_sort_key)):
        if logarithm.has(variable) and logarithm not in kept:
            other = next((other for other in kept if not sympy.cancel(logarithm.args[0] / other.args[0]).has(variable)), None)
            if other is None:
                kept.append(logarithm)
            else:
                found = found.xreplace({logarithm: other})
    return found
