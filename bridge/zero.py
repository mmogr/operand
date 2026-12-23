"""Whether a number written with rational numbers and roots is 0, shown in a
time that is bounded. SymPy's `is_zero` looks for the minimal polynomial of
one that rounding cannot tell from 0, which can take minutes.

A number E of that kind that is not 0 is not too near it. Let D be the product
of the indices of its roots, nested ones too, where the roots of one number
count once, by the least common multiple of their indices: each is a power of
the root of that index. E is U/L, where U and L are algebraic integers in the
field its roots generate, whose degree is at most D, and no conjugate of them is
larger than u and l:

- p/q has p and q,
- a sum has U₁L₂ + U₂L₁ and L₁L₂, a product U₁U₂ and L₁L₂,
- 1/E has L and U, and
- the kth root of E has the kth root of U·L^(k − 1), and L.

The product of the conjugates of U is a whole number, so if it is not 0 then
|U| is at least 1/u^(D − 1), and |E| at least 1/(u^(D − 1)·l). E is therefore 0
if it is within that of 0. The bound is that of C. Burnikel, S. Funke,
K. Mehlhorn, S. Schirra and S. Schmitt, "A Separation Bound for Real Algebraic
Expressions" (ESA 2001).
"""

import sympy

from . import bounds, sample

# The most binary digits it may take to show a number to be 0, with those that
# cancel. The number is then worked out in no more than 686 decimal digits. The
# slowest of some thousands drawn at random took about what an exact step is
# counted as (points.EXACT_WORK).
MOST_BITS = 2_000
# More than the rounding of a few doubles takes away.
SLACK = 1e-9


class _Unknown(Exception):
    """The number is not one of rational numbers and roots alone, or has a
    root of one not shown to be above 0."""


def is_shown(number):
    """Whether a SymPy number is shown to be 0. It may be, and not be."""
    try:
        over, most = _sizes(number)[0], bits(number)
        if not most + over <= MOST_BITS:
            return False
        # Three binary digits are fewer than one of ten, and the rest are for
        # what the parts of the number are before they cancel.
        rules = bounds.Rules(bounds.Precise(int((most + over) / 3) + 20))
        low, high = _between(number, rules)
        nearest = sympy.Rational(1, 2 ** (int(most) + 1))
        return bool(-nearest < low and high < nearest)
    except (_Unknown, bounds.Undefined, OverflowError):
        return False


def is_of_roots(number):
    """Whether a SymPy number is made of rational numbers and roots alone."""
    if number.is_Add or number.is_Mul:
        return all(map(is_of_roots, number.args))
    return bool(number.is_Rational or number.is_Pow and number.exp.is_Rational and is_of_roots(number.base))


def bits(number):
    """The binary digits past the point that show whether a number is 0: no
    other is within 2 to the power of minus this of it."""
    over, under = _sizes(number)
    degree, indices = 1, {}
    for part in number.atoms(sympy.Pow):
        indices[part.base] = sympy.ilcm(indices.get(part.base, 1), part.exp.q)
    for index in indices.values():
        degree *= int(index)
    return (degree - 1) * over + under


def _sizes(number):
    """The logarithms to base 2 of u and l, or a little more."""
    if number.is_Rational:
        return _logarithm(abs(number.p)), _logarithm(number.q)
    if number.is_Add or number.is_Mul:
        over, under = _sizes(number.args[0])
        for part in number.args[1:]:
            first, second = _sizes(part)
            if number.is_Mul:
                over += first
            else:
                least, most = sorted((over + second, first + under))
                over = most + _logarithm(1 + 2.0 ** (least - most))
            under += second
        return over, under
    if number.is_Pow and number.exp.is_Rational:
        over, under = _sizes(number.base)
        power, index = int(number.exp.p), int(number.exp.q)
        over = (over + (index - 1) * under) / index + SLACK
        return (over * power, under * power) if power > 0 else (under * -power, over * -power)
    raise _Unknown()


def _logarithm(size):
    return sample.FUNCTIONS["ln"](size) / sample.FUNCTIONS["ln"](2) * (1 + SLACK) + SLACK if size > 1 else 0.0


def _between(number, rules):
    """The bounds of a number whose sizes are known."""
    if number.is_Rational:
        return rules.ratio(int(number.p), int(number.q))
    if number.is_Add or number.is_Mul:
        found = _between(number.args[0], rules)
        for part in number.args[1:]:
            found = (rules.add if number.is_Add else rules.mul)(found, _between(part, rules))
        return found
    base = _between(number.base, rules)
    if not number.exp.is_Integer and not base[0] > 0:
        # SymPy's root of a negative number is not the real one.
        raise _Unknown()
    return rules.power(base, int(number.exp.p), int(number.exp.q))
