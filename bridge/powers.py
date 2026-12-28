"""The roots of one power equal to something with a name in it, as (1 + r)¹² = A/P has: the
numbers y with yⁿ = w, written as they are by hand and in order. The row of a whole power
(inner.py) and a polynomial that is one multiplied out (roots.py) are given them from here.

They are written with one root of w alone, ⁿ√w, as u·ⁿ√w for each of the n roots u of 1.
That is right whatever w comes to, however a root is read:

- ⁿ√w is some number whose nth power is w. An even root is read as the principal one, and
  an odd root of a number below 0 as the real one, and the nth power of either is w. So
  (u·ⁿ√w)ⁿ is uⁿ·w, which is w;
- where w is not 0 neither is ⁿ√w, and its products with numbers that differ, differ. So
  no root is there twice, and as there are n of them none is missing. Where w is 0 each
  is 0, which is then the one root.

Neither is so of roots written with roots of roots. SymPy solves (x + 1)⁶ = −c as a cubic
in (x + 1)², whose root ∛(−c) it gives the square root ⁶√(−c). With c = 8, ∛(−8) is read
as −2, and ⁶√(−8) is no square root of −2: two roots came twice and two were missing.

Where w is vᵏ and k divides n, the root of v of index n/k is taken for ⁿ√w, as its nth
power is w too, and where w is vⁿ·u, v·ⁿ√u is: x⁴ = 16a⁴ has the roots 2a, −2a, −2ia and
2ia, and x² = a²b has a√b and −a√b.

The root with u = 1 comes first, as a formula is written by hand, then for an even n the
one with u = −1, then the others by the real part and then the imaginary part of u. For
an even n the sign of a line a·x + b whose power it is, which is that of −a·x − b too, is
the one that puts +ⁿ√w first (`solved_for`): (b − x)² = a has b + √a, then b − √a.

They are all given where n is no more than MOST_LISTED, each u times one letter is no more
than MOST_OPERATIONS long, and neither is ⁿ√w. A name has no decimal to give in place of
a longer one, so otherwise the first is given alone, or the first two for an even n, and
it is said that there are others (`Found.is_whole`), but for a square, which has no more
than those two. That there are others is not so of (x + a)³⁶⁰ = b where b is 0.

Where w is a number, as in (x + b)⁵ = 2, the roots of yⁿ = w are written as those of an
equation of numbers are (binomials.py), the greatest real one first, and where none is
real in the order of numbers, but for two, of which the one with +i is first. Where w is
a number times vⁿ they are v times those: x² = −a² has ia and −ia. Where they are too
long as those of an equation of numbers, and w is below 0 and n even, they are ⁿ√(−w)
times each number whose nth power is −1. With ⁿ√w SymPy would write i·³⁰√(−2) as
³⁰√2·(−1)^(8/15), which is read as ³⁰√2, as an odd root of a number below 0 is the real
one.
"""

import sympy

from . import decimals, isolate, write
from .sentences import Failed

# The most operations, as SymPy counts them, in u·ⁿ√w with ⁿ√w for one letter, and in
# ⁿ√w. It is roots.MAXIMUM_EXACT.
MOST_OPERATIONS = 50
# The most in ⁿ√w where the others are not given.
MOST_ALONE = 150
# The largest n whose roots are all given, which is the largest degree of a polynomial of
# numbers alone that is solved for all of its roots.
MOST_LISTED = isolate.MOST_DEGREE


class Found:
    """The roots, each with its factor in the reading, and whether they are all of them."""

    def __init__(self, roots, is_whole):
        self.roots, self.is_whole = roots, is_whole


def of_two_terms(checks, factor, letter, count):
    """The numbers y (`Found`) with yⁿ a root of `factor`, c·z − d with z for `letter` and
    n for `count`, in order and each put back into c·yⁿ − d. None where one is not shown
    to be one of n that differ."""
    power = sympy.Poly(factor, letter)
    first, last = power.nth(1), power.nth(0)
    if not is_shown_not_zero(first):
        return None
    if last == 0:
        checks.root(letter**count, letter, sympy.S.Zero)
        return Found([sympy.S.Zero], True)
    if not is_shown_not_zero(last):
        return None
    whole = sympy.cancel(-last / first)
    found = of_a_power(whole, count)
    if found is None:
        return None
    y = sympy.Dummy("y")
    try:
        for root in found.roots:
            # The power is worked out before c·yⁿ is, which is as long as c.
            checks.root(y**count - whole, y, root)
    except Failed:
        return None
    return found


def of_a_power(whole, count, root=sympy.root):
    """The numbers (`Found`) whose power to `count` is `whole`, which is not 0, in order, or None where
    ⁿ√`whole` is too long to give. `root` makes a root of a part of it with a name in it, of an index."""
    times = _roots_of(1, count)
    number, outside, inside = _taken_out(whole, count)
    found = _of_a_number(number, count) if inside == 1 and times is not None else None
    if found is not None:
        return Found([_times(one, outside) for one in found], True)
    ones, as_it_came = [_root(number, inside, count, root)], sympy.together(whole / outside**count)
    over, under = as_it_came.as_numer_denom()
    if under.is_number or not outside.free_symbols or not sympy.gcd(over, under).free_symbols:
        # What is under it multiplied out, or as it came, as (a + b + c)³ + d is.
        ones.append(root(as_it_came, count))
    one = outside * min(ones, key=sympy.count_ops)
    with_it = one
    if inside == 1 and number.is_negative and count % 2 == 0:
        times, with_it = times and _roots_of(-1, count), outside * sympy.root(-number, count)
    if times is not None and sympy.count_ops(one) <= MOST_OPERATIONS:
        return Found([_times(turn, with_it) for turn in times], True)
    # A square has two roots, and they are both here.
    return Found([one] if count % 2 else [one, -one], count == 2) if sympy.count_ops(one) <= MOST_ALONE else None


def solved_for(line, variable, value, count):
    """The variable where a `line` in it is `value`, one of the roots of its power to `count`, or for an even
    `count` where it is −1 times that if that is what writes a root in `value` with no −1 before it."""
    first, last = sympy.Poly(line, variable).all_coeffs()
    over, under = sympy.together(first).as_numer_denom()
    times, less = under / over, sympy.cancel(last / first)
    if count % 2 == 0 and times.could_extract_minus_sign():
        value = -value
    terms = [times * term for term in sympy.Add.make_args(value)]
    if len(terms) > 1 or sympy.denom(times).is_number and sympy.denom(less).is_number:
        return sympy.Add(*terms, -sympy.expand(less))
    # By hand, (ⁿ√c − b)/a and not ⁿ√c/a − b/a.
    under = sympy.denom(sympy.together(times + less))
    return (terms[0] * under - sympy.cancel(less * under)) / under


def _of_a_number(whole, count):
    """The roots of yⁿ = `whole`, a number, as those of an equation of numbers alone are
    written, or None where one is longer than those are given exactly."""
    y = sympy.Dummy("y")
    found = sympy.polys.polyroots.roots_binomial(sympy.Poly(y**count - whole, y))
    if not all(sympy.count_ops(root) <= MOST_OPERATIONS and _is_written(root) for root in found):
        return None
    in_order = sorted(found, key=_order)
    # The real ones, of which the greatest is the first. There are none for an even n
    # where the number is below 0, and of two then the one with +i is.
    real = in_order if count == 2 else [root for root in in_order if not _order(root)[0]]
    return real[::-1] + in_order[len(real):]


def _taken_out(whole, count):
    """A number, v and u with number·vⁿ·u = `whole` for n = `count`, two quotients of
    polynomials in the names with v of all the factors whose power in `whole` is a
    multiple of n. So has bᵉ where e is no whole number and n divides e, as 2 does 2c, as (bᵉ⸍ⁿ)ⁿ is bᵉ."""
    number, outside, inside = sympy.S.One, [], []
    for factor in sympy.Mul.make_args(whole):
        base, power = factor.as_base_exp()
        if not power.is_Integer and power.as_coeff_Mul()[0].p % count == 0:
            outside.append(base ** (power / count))
            whole /= factor
    if _is_to_a_name(whole):
        return number, sympy.Mul(*outside), whole
    for part, sign in zip(sympy.cancel(whole).as_numer_denom(), (1, -1)):
        times, factors = sympy.factor_list(part)
        number *= times**sign
        for factor, power in factors:
            if not factor.free_symbols:
                number *= factor**(sign * power)
            elif power % count:
                inside.append(factor**(sign * power))
            else:
                outside.append(factor**(sign * power // count))
    return number, sympy.Mul(*outside), sympy.Mul(*inside)


def _is_to_a_name(part):
    """Whether a part has a power whose exponent has a name in it, as aᵇ has, which is not factored."""
    return any(power.exp.free_symbols for power in part.atoms(sympy.Pow))


def _root(number, inside, count, root):
    """ⁿ√(`number`·`inside`) for n = `count`, or where that is vᵏ and k divides n the root
    of v of index n/k. That of a number below 0 for an odd n is the real one."""
    if inside == 1:
        return -sympy.root(-number, count) if number.is_negative and count % 2 else sympy.root(number, count)
    if _is_to_a_name(inside):
        return root(inside, count)
    parts = [part.as_base_exp() for part in sympy.Mul.make_args(inside)]
    shared = sympy.igcd(count, *(power for _, power in parts)) if all(power.is_Integer for _, power in parts) else 1
    for index in sympy.divisors(shared)[:0:-1]:
        # A number below 0 has no real root of an even index.
        if number.is_Rational and not (number < 0 and index % 2 == 0):
            times = sympy.root(abs(number), index)
            if times.is_Rational:
                under = sympy.Mul(times * sympy.sign(number), *(factor**(power // index) for factor, power in parts))
                return root(under, count // index)
    whole = sympy.cancel(number * inside)
    factored = sympy.factor(whole)
    return root(factored if sympy.count_ops(factored) < sympy.count_ops(whole) else whole, count)


def _roots_of(one, count):
    """The `count` roots of `one`, 1 or −1, in order, or None where one multiplied by a
    letter is longer than MOST_OPERATIONS."""
    if count > MOST_LISTED:
        return None
    found, letter = [], sympy.Dummy()
    for place in range(count):
        turns = sympy.Rational(2 * place + (one == -1), count)
        root = sympy.exp(sympy.pi * sympy.I * turns).expand(complex=True)
        if sympy.count_ops(_times(root, letter)) > MOST_OPERATIONS:
            return None
        found.append(root)
    in_order = sorted(found, key=_order)
    real = sum(not _order(root)[0] for root in found)
    return in_order[:real][::-1] + in_order[real:]


def _times(root, one):
    """A root of 1 times ⁿ√w, multiplied out with nothing under a root touched."""
    letter = sympy.Dummy()
    return (letter * root).expand(power_base=False).xreplace({letter: one})


def _order(number):
    """What orders the roots of 1, or of another number: the real ones first, from least to
    greatest, then the others by real part and then by imaginary part."""
    real, imaginary = (float(part) for part in sympy.N(number, 30, chop=True).as_real_imag())
    return (imaginary != 0, real, imaginary)


def is_shown_not_zero(part):
    """Whether a polynomial in the names with numbers for coefficients is shown not to be
    0 at every value of the names."""
    names = sorted(part.free_symbols, key=lambda name: name.name)
    if not names:
        return decimals.is_told_from_0(part)
    return any(map(decimals.is_told_from_0, sympy.Poly(part, *names).coeffs()))


def _is_written(root):
    """Whether the encoded form can write `root`."""
    try:
        write.write(root)
    except Failed:
        return False
    return True
