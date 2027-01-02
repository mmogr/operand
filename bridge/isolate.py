"""The roots of a polynomial with rational coefficients, each once, as a number
whose real and imaginary parts are rational where they both are, and otherwise
as a decimal every digit of which is shown to be right.

The polynomial is taken as its factors that do not factor further over the
rationals, each apart. A root whose parts are both rational is a root of one of
degree 1, or of degree 2, as (x − a)² + b² with a and b rational is, so those are
given exactly and no other root has two such parts.

Of any other factor f, of degree n, SymPy's `nroots` gives n numbers near its
roots. They are not taken on its word. Let z₁, …, zₙ be any n numbers that all
differ, c the leading coefficient of f, and

    rᵢ = n·|f(zᵢ)| / |c·∏ⱼ≠ᵢ(zᵢ − zⱼ)|.

The roots of f are the eigenvalues of a matrix whose Gershgorin circles are in
the discs of centre zᵢ and radius rᵢ, so where no two of the discs meet each holds
exactly one root (B. T. Smith, "Error Bounds for Zeros of a Polynomial Based Upon
Gerschgorin's Theorems", Journal of the ACM 17, 1970). The zᵢ are read as the
fractions they are and every rᵢ is worked out in fractions, with no rounding, and
taken up to a power of 2. Of the one root in a disc that meets no other:

- the conjugate of a root of f is one too. If the centre is real, the conjugate
  is in the same disc, so it is the same root, and the root is real. If the disc
  is clear of the real axis, the root is not real;
- if f(−x) is ±f(x), then −1 times the conjugate of a root is a root too, so one
  in a disc whose centre is on the imaginary axis is on it. If f(−x) is not
  ±f(x), no root is on that axis: −1 times it would be its conjugate, and f and
  f(−x) would have a root in common, and as f does not factor be the same;
- a part of it is no further from that of the centre than the radius, and its
  decimal is given where every number that near is rounded to the same one.

Where any of these is not so, it is all done again with numbers of twice as many
digits, up to MOST. The digits given are therefore the root's, rounded once.

Each root comes with the factor it is a root of and the number near it, from
which `is_root_to_last_place` shows again, by a proof of its own, that a decimal
is a root's: check.py asks that of each before it is given.

A polynomial whose coefficients are real numbers that are not all fractions is taken
by the same discs (`held`). A coefficient is then known as a fraction a and how far
from it the number may be, e: so |f(z)| is no more than its size with each a in the
place of the number and the sum of each e·|z|ᵏ, and |c| no less than |a| less e, and
rᵢ is worked out of those, in fractions, and is no less than it was. As the numbers
are real, a root's conjugate is still a root. Nothing is said of whether such a
polynomial factors: where a root is one twice, no two discs are ever apart, so it is
asked for with fewer digits, and nothing is given.
"""

import sympy
from sympy.polys.polytools import NoConvergence

from . import decimals
from .sentences import Failed

# The highest degree of a polynomial that is taken for one.
MOST_DEGREE = 200
# The digits the numbers near the roots first have past those asked for, and the
# most they have.
MORE = 20
MOST = 3200
# The same of a polynomial whose coefficients are not all fractions, which may have a root twice.
MOST_OF_NUMBERS = 200
# The most steps SymPy takes to them.
STEPS = 500


def polynomial(difference, variable):
    """`difference` as a SymPy Poly in `variable` over the rationals, or None
    where it is not one of a degree from 1 to MOST_DEGREE. It is read as it is
    written, part by part, and may have been built with nothing worked out,
    which SymPy's own Poly does not take: 4 − x⁴ less x is then a sum in a
    sum."""
    found = _polynomial(difference, variable)
    return found if found is not None and found.degree() > 0 else None


def _polynomial(part, variable):
    if part == variable:
        return sympy.Poly(variable, variable, domain="QQ")
    if not part.has(variable):
        with sympy.evaluate(True):
            number = part.doit() if part.is_number else part
        return sympy.Poly(number, variable, domain="QQ") if number.is_Rational else None
    if part.is_Add or part.is_Mul:
        found = None
        for item in part.args:
            other = _polynomial(item, variable)
            if other is None:
                return None
            found = other if found is None else found + other if part.is_Add else found * other
            if found.degree() > MOST_DEGREE:
                return None
        return found
    if part.is_Pow and not part.exp.has(variable):
        with sympy.evaluate(True):
            exponent = part.exp.doit()
        found = _polynomial(part.base, variable) if exponent.is_Integer and 0 <= exponent <= MOST_DEGREE else None
        return found ** int(exponent) if found is not None and found.degree() * exponent <= MOST_DEGREE else None
    return None


# The digits a root that is held with no writing is told from the others to.
HELD = 30


def roots(whole, digits):
    """The roots of `whole`, a Poly over the rationals: each root whose parts are
    rational, or None for any other, its decimal of `digits` significant digits,
    how many times over it is one, and the factor it is a root of with the parts,
    as fractions, of a number near it."""
    found = []
    for factor, times in whole.factor_list()[1]:
        exact = _with_rational_parts(factor)
        if exact is None:
            found += [(None, root, times, (factor, near)) for root, near in _decimals(factor, digits)]
        else:
            found += [(root, decimals.decimal(root, digits), times, (factor, root.as_real_imag())) for root in exact]
    return found


def placed(whole, digits):
    """The roots of `whole` as `roots` gives them, each with the radius of a disc about the number near it that holds it
    and no other root of the factor it is of."""
    found = roots(whole, digits)
    near = {}
    for _, _, _, (factor, at) in found:
        near.setdefault(factor, []).append(at)
    radii = {(factor, at): radius for factor, those in near.items() for at, radius in zip(those, _radii(factor, those))}
    return [(*one, radii[one[-1]]) for one in found]


def discs(factor, digits, near=None):
    """The number near each root of a factor that does not factor further, worked out with `digits` digits or with more,
    and the radius of a disc about it that holds that root and no other. `near` is numbers near them that are known."""
    exact = _with_rational_parts(factor)
    if exact is not None:
        return [(root.as_real_imag(), sympy.S.Zero) for root in exact]
    while digits <= MOST:
        near = _nearer(factor, near, digits) if near else _near(factor, digits)
        radii = None if near is None else _radii(factor, near)
        if radii is not None:
            return list(zip(near, radii))
        near, digits = None, 2 * digits
    raise Failed("could-not-do-this")


def held(factor):
    """The roots of a factor that does not factor further, each held as the one
    root near a number (decimals.Isolated). SymPy's own isolating of the roots
    that are not real took 2.6 s for t⁸ + 10³⁰·t + 1, and `roots` 0.02 s. The
    coefficients may be real numbers that are not all fractions, of a polynomial
    of any degree and any factors: Failed where its roots are not told apart."""
    if not factor.domain.is_QQ:
        return [decimals.Isolated(*near, *factor.all_coeffs()) for near in _near_numbers(factor)]
    return [decimals.Isolated(*near, *factor.all_coeffs()) for _, _, _, (_, near) in roots(factor, HELD)]


def _with_rational_parts(factor):
    """The roots of a factor of degree 1, or of one of degree 2 whose roots have
    rational parts; None for any other."""
    if factor.degree() == 1:
        first, last = factor.all_coeffs()
        return [-last / first]
    if factor.degree() == 2:
        first, middle, last = factor.all_coeffs()
        height = sympy.sqrt(last / first - (middle / first / 2) ** 2)
        if height.is_Rational:
            return [-middle / first / 2 + way * height * sympy.I for way in (-1, 1)]
    return None


def _decimals(factor, digits):
    """The decimals of the roots of a factor whose roots each have a part that is
    not rational, each with the number near the root."""
    count = digits + MORE
    while count <= MOST:
        found = _shown(factor, count, digits)
        if found is not None:
            return found
        count *= 2
    raise Failed("could-not-do-this")


def _near_numbers(whole):
    """The number near each root of a polynomial of real numbers, the real ones first, each in a disc
    that holds one root, off the real axis or with its centre on it."""
    count = HELD + MORE
    while count <= MOST_OF_NUMBERS:
        about = [decimals.decimal(coefficient, count) for coefficient in whole.all_coeffs()]
        if any(part.as_real_imag()[1] != 0 for part in about):
            break
        off = [sympy.S.Zero if part.is_Rational else decimals.last_place(part) for part in about]
        rounded = sympy.Poly.from_list([sympy.Rational(sympy.sstr(part, full_prec=True)) for part in about],
                                       whole.gen, domain="QQ")
        near = _near(rounded, count) if abs(rounded.LC()) > off[0] and rounded.degree() == whole.degree() else None
        radii = None if near is None else _radii(rounded, near, off)
        if radii is not None and all(at[1] == 0 or abs(at[1]) > radius and radius * 10**HELD < abs(at[0]) + abs(at[1])
                                     for at, radius in zip(near, radii)):
            return sorted(near, key=lambda at: at[1] != 0)
        count *= 2
    raise Failed("could-not-do-this")


def _near(factor, count):
    """The parts, as fractions, of a number near each root of a polynomial over the rationals, worked out
    with `count` digits; or None where SymPy does not come to them."""
    # SymPy's steps settle to so many places after the point, whatever the size
    # of the roots, so it is given the polynomial whose roots are those over a
    # power of 2 none of them is larger than.
    size = _larger_than_roots(factor)
    small = sympy.Poly.from_list([coefficient * size**power for coefficient, power in zip(
        factor.all_coeffs(), range(factor.degree(), -1, -1))], factor.gen, domain="QQ")
    try:
        return [_plain(number, count, size) for number in small.nroots(n=count, maxsteps=STEPS)]
    except NoConvergence:
        # SymPy's steps did not settle.
        return None


def _nearer(factor, near, count):
    """What Newton's steps make of numbers near the roots, each to `count` digits. Nothing is taken as known of them."""
    slopes, found = factor.diff(), []
    for real, imaginary in near:
        places = 4 * count + max(0, -_bits_above(abs(real) + abs(imaginary))) if real or imaginary else 4 * count
        for _ in range(count.bit_length()):
            slope = _value(slopes, (real, imaginary))
            size = _size(slope)
            if size == 0:
                return None
            over, across = _value(factor, (real, imaginary))
            step = (over * slope[0] + across * slope[1]) / size, (across * slope[0] - over * slope[1]) / size
            real, imaginary = (sympy.Rational(int(part.p) * 2 ** places // int(part.q), 2 ** places)
                               for part in (real - step[0], imaginary - step[1]))
            if all(abs(part) * 2 ** (2 * count) < 1 for part in step):
                break
        found.append((real, imaginary))
    return found


def _shown(factor, count, digits):
    """The decimals, each with the number near the root it comes of, of `count`
    digits; or None where those do not show them."""
    near = _near(factor, count)
    radii = None if near is None else _radii(factor, near)
    if radii is None:
        return None
    is_even = _is_even_or_odd(factor)
    found = []
    for (real, imaginary), radius in zip(near, radii):
        parts = [sympy.S.Zero if part == 0 and is_known
                 else decimals.of_all_between(part - radius, part + radius, digits)
                 for part, is_known in ((real, is_even), (imaginary, True))]
        if None in parts:
            return None
        decimal = parts[0] + parts[1] * sympy.I
        if not is_root_to_last_place(factor, (real, imaginary), decimal):
            return None
        found.append((decimal, (real, imaginary)))
    return found


def is_root_to_last_place(factor, near, decimal):
    """Whether it is shown that `factor`, a Poly over the rationals, has a root
    each part of which is no further from that part of `decimal`, as it is
    written, than half of one in its last digit, and is 0 where that is 0.

    It is shown from `near`, the parts of a number z as fractions, and all of it
    in fractions. Nothing is taken as known of z: one that is no help shows
    nothing. For a polynomial f of degree n with the roots zᵢ, f′/f at z is the
    sum of 1/(z − zᵢ), which is no more in size than n over the distance d to the
    nearest root, so d is no more than r = n·|f(z)/f′(z)|. Where every number
    within r of z has parts so near the decimal's, that root has.

    That a part of the root is 0 is shown too where that of the decimal is.
    On the real axis f changes sign, or is 0, from z − r to z + r, so it has a
    real root between. On the imaginary axis the same is asked of f(iy), which
    for f with even powers alone, or odd ones alone, is a real polynomial in y,
    but for a factor i."""
    slope = _value(factor.diff(), near)
    if slope == (0, 0):
        return False
    reach = _root_above(factor.degree()**2 * _size(_value(factor, near)) / _size(slope))
    for part, centre in zip(decimal.as_real_imag(), near):
        if part == 0:
            if centre != 0:
                return False
        elif abs(sympy.Rational(sympy.sstr(part, full_prec=True)) - centre) + reach > decimals.last_place(part) / 2:
            return False
    if decimal.as_real_imag()[1] == 0:
        ends = [_value(factor, (near[0] + way * reach, sympy.S.Zero))[0] for way in (-1, 1)]
    elif decimal.as_real_imag()[0] == 0:
        if not _is_even_or_odd(factor):
            return False
        ends = [_value(factor, (sympy.S.Zero, near[1] + way * reach))[factor.degree() % 2] for way in (-1, 1)]
    else:
        return True
    return ends[0] * ends[1] <= 0


def _is_even_or_odd(factor):
    """Whether every power in it is even, or every one odd."""
    return all(power % 2 == factor.degree() % 2 for (power,), _ in factor.terms())


def _value(factor, at):
    """The parts of a polynomial's value at the number with the parts `at`,
    exactly. It is worked out in whole numbers, over the denominators multiplied
    together, as to cancel each fraction on the way takes most of the time."""
    under = int(sympy.ilcm(at[0].q, at[1].q))
    real, imaginary = (int(part.p) * (under // int(part.q)) for part in at)
    cleared, whole = factor.clear_denoms(convert=True)
    over, across, scale = 0, 0, 1
    for coefficient in whole.all_coeffs():
        over, across = over * real - across * imaginary + int(coefficient) * scale, over * imaginary + across * real
        scale *= under
    below = int(cleared) * scale // under
    return sympy.Rational(over, below), sympy.Rational(across, below)


def _size(value):
    """The square of the size of a number of two parts."""
    return value[0] ** 2 + value[1] ** 2


def _larger_than_roots(factor):
    """A power of 2 no root of a polynomial is larger than: twice the largest of
    the kth roots of |cₖ/c₀|, where cₖ is the coefficient k places after the first,
    is no less than any (M. Fujiwara, 1916)."""
    first, *others = factor.all_coeffs()
    # 2 to the power of its bits is more than a whole number.
    bits = [-(-_bits_above(other / first) // place) for place, other in enumerate(others, 1) if other != 0]
    return sympy.Integer(2) ** (1 + max(bits))


def _bits_above(fraction):
    """A power that 2 to it is more than the size of a fraction."""
    return int(abs(fraction.p)).bit_length() - int(fraction.q).bit_length() + 1


def _plain(number, count, size):
    """The parts of a float times `size` as fractions, one that is small beside the
    other as 0: rounding may leave a little where a root has none. Where the root
    has a little, the discs are too wide until there are digits enough to tell."""
    parts = [sympy.Rational(part) * size for part in number.as_real_imag()]
    return tuple(sympy.S.Zero if abs(part) * 10 ** (count * 3 // 4) < abs(other) else part
                 for part, other in zip(parts, reversed(parts)))


def _radii(factor, near, off=None):
    """The radius of the disc about each number that holds exactly one root of
    `factor`, or None where they are not shown to. `off` is how far each of its
    coefficients may be from the number it stands for, where one is no fraction."""
    count = len(near)
    first = abs(factor.LC()) - (off[0] if off else 0)
    radii = []
    for place, at in enumerate(near):
        under = first ** 2
        for other, centre in enumerate(near):
            if other != place:
                under *= _apart(at, centre)
        if under == 0:
            return None
        over = _size(_value(factor, at))
        if off:
            far = _root_above(_size(at))
            # The square of a sum is no more than twice the sum of the squares.
            over = 2 * (over + sum(each * far**power for each, power in zip(reversed(off), range(count + 1))) ** 2)
        radii.append(_root_above(count**2 * over / under))
    for place, centre in enumerate(near):
        if any((radii[place] + radii[other]) ** 2 >= _apart(centre, near[other]) for other in range(place)):
            return None
    return radii


def _apart(one, other):
    """The square of how far apart two numbers are."""
    return _size((one[0] - other[0], one[1] - other[1]))


def _root_above(square):
    """A power of 2 no less than the square root of a fraction, or 0 for 0."""
    if square == 0:
        return square
    return sympy.Integer(2) ** ((_bits_above(square) + 1) // 2)
