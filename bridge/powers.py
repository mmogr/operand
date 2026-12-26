"""An equation with its variable in one power, of a·x + b, and nowhere else, and another
name in it, as A = P(1 + r/12)¹² has r: its n roots, each once at every value of the
other names.

What is written with (a·x + b)ⁿ is read with a letter z in place of that power, as typed.
It is then a quotient of polynomials in z and the other names, and each factor of the
upper one that is kept (parameters.py) is c·z − d. So the equation says that (a·x + b)ⁿ
is w = d/c, or one of several such, and nothing else of the variable. Nothing is
multiplied out, so n may be 360.

Its roots are written with one root of w alone, ⁿ√w, as (u·ⁿ√w − b)/a for each of the n
roots u of 1. That is right whatever w comes to, however a root is read:

- ⁿ√w is some number whose nth power is w. An even root is read as the principal one, and
  an odd root of a number below 0 as the real one, and the nth power of either is w. So
  (u·ⁿ√w)ⁿ is uⁿ·w, which is w;
- where w is not 0 neither is ⁿ√w, and its products with numbers that differ, differ. So
  no root is there twice, and as there are n of them none is missing. Where w is 0 each
  is −b/a, which is then the one root.

Neither is so of roots written with roots of roots. SymPy solves (x + 1)⁶ = −c as a cubic
in (x + 1)², whose root ∛(−c) it gives the square root ⁶√(−c). With c = 8, ∛(−8) is read
as −2, and ⁶√(−8) is no square root of −2: two roots came twice and two were missing.

Where w is vᵏ and k divides n, the root of v of index n/k is taken for ⁿ√w, as its nth
power is w too, and where w is vⁿ·u, v·ⁿ√u is: x⁴ = 16a⁴ has the roots 2a, −2a, −2ia and
2ia, and x² = a²b has a√b and −a√b.

The root with u = 1 comes first, as a formula is written by hand, then for an even n the
one with u = −1, then the others by the real part and then the imaginary part of u. For
an even n the sign of the line a·x + b, whose power is that of −a·x − b, is the one that
puts +ⁿ√w first: (b − x)² = a has b + √a, then b − √a.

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

from . import decimals, isolate, parameters, quotients, write
from .sentences import Failed

# The most operations, as SymPy counts them, in u·ⁿ√w with ⁿ√w for one letter, and in
# ⁿ√w. It is roots.MAXIMUM_EXACT.
MOST_OPERATIONS = 50
# The most in ⁿ√w where the others are not given.
MOST_ALONE = 150
# The largest n whose roots are all given, which is the largest degree of a polynomial of
# numbers alone that is solved for all of its roots.
MOST_LISTED = isolate.MOST_DEGREE


class _Other(Exception):
    """The equation is of another kind."""


class Found:
    """The roots, each with its factor in the reading, and whether they are all of them."""

    def __init__(self, roots, is_whole):
        self.roots, self.is_whole = roots, is_whole


def read(difference, variable):
    """The equation `difference` = 0 (`Power`), or None where it is not of the kind above,
    or not shown to be."""
    names = parameters.names_of(difference, variable)
    if not names:
        return None
    line = _Line(difference, variable, names)
    try:
        with sympy.evaluate(False):
            rest = line.put_into(difference)
    except _Other:
        return None
    count = int(sympy.igcd(0, 0, *line.exponents))
    if count < 2:
        return None
    letter = sympy.Dummy("z")
    with sympy.evaluate(False):
        rest = rest.replace(lambda part: part.is_Pow and part.base == line.letter,
                            lambda part: sympy.Pow(letter, int(part.exp) // count))
    reading = parameters.Reading(rest, letter, names, line.divided_by)
    if not reading.factors or any(sympy.degree(factor, letter) != 1 for factor in reading.factors) \
            or not any(part.has(*names) for part in reading.factors + [line.first, line.last, line.under]):
        return None
    return Power(reading, letter, count, line)


class Power:
    """`reading` is that of the equation with `letter` in place of the power."""

    def __init__(self, reading, letter, count, line):
        self.reading, self.letter, self.count, self.line = reading, letter, count, line

    def solutions(self, checks):
        """The roots (`Found`), in order and checked, or None where one is not shown to be
        a root or cannot be written."""
        passed = len(checks.passed)
        roots, is_whole = {}, True
        for factor in self.reading.factors:
            found = of_two_terms(checks, factor, self.letter, self.count)
            if found is None:
                del checks.passed[passed:]
                return None
            roots.update((self.line.solved_for(value, self.count), factor) for value in found.roots)
            is_whole = is_whole and found.is_whole
        return Found(roots, is_whole) if all(map(_is_written, roots)) else None


class _Line:
    """The line in the variable, as 1 + r/12 is, one power of which is all a difference
    has of it: over/under, two polynomials, the lower without the variable. It is the
    first one there is, and another is to be a rational number times it."""

    def __init__(self, difference, variable, names):
        self.variable, self.letter = variable, sympy.Dummy("y")
        numbers = sorted(parameters.irrationals(difference), key=sympy.default_sort_key)
        self.letters = {number: sympy.Dummy() for number in numbers}
        self.gens = [variable] + names + list(self.letters.values())
        self.first, self.divided_by, self.exponents = None, (), []

    def put_into(self, part):
        """`part` with a power of `letter` in place of each power of the line."""
        if not part.has(self.variable):
            return part
        if part.is_Add or part.is_Mul:
            return part.func(*map(self.put_into, part.args))
        if not part.is_Pow or part.exp.free_symbols:
            raise _Other()
        with sympy.evaluate(True):
            exponent = part.exp.doit()
        if not exponent.is_Integer or exponent == 0:
            raise _Other()
        with sympy.evaluate(True):
            times = self._times(part.base)
        if times is not None:
            return self._power(times, exponent)
        base = self.put_into(part.base)
        if base.is_Pow and base.base == self.letter and (base.exp > 0 or exponent > 0):
            # (y²)³ is y⁶. (y⁻²)⁻³ is that too, but has no value where y is 0.
            self.exponents.remove(int(base.exp))
            return self._power(1, int(base.exp) * int(exponent))
        return sympy.Pow(base, exponent)

    def _power(self, times, exponent):
        self.exponents.append(int(exponent))
        power = sympy.Pow(self.letter, exponent)
        if times == 1:
            return power
        with sympy.evaluate(True):
            times = times**exponent
        return sympy.Mul(times, power)

    def _times(self, part):
        """The rational number the line is multiplied by to be `part`, or None where
        `part` is no line in the variable."""
        found = quotients.read(part, self._whole, parameters.MOST_TERMS)
        if found is None:
            return None
        over, under, gaps = found
        if over.degree() != 1 or any(gap.degree() > 0 for gap in (under,) + gaps):
            return None
        self.divided_by += tuple(self._with_numbers(gap) for gap in gaps)
        if self.first is None:
            self.over_under = over, under
            whole = sympy.Poly(over.as_expr(), self.variable)
            self.first, self.last, self.under = map(self._with_numbers, (whole.nth(1), whole.nth(0), under))
            if not is_shown_not_zero(self.first):
                raise _Other()
            return sympy.S.One
        first_over, first_under = self.over_under
        times = sympy.cancel((over * first_under).as_expr() / (first_over * under).as_expr())
        if not times.is_Rational:
            raise _Other()
        return times

    def _whole(self, part):
        if part.free_symbols:
            return self._polynomial(part) if part in self.gens else None
        with sympy.evaluate(True):
            number = part.doit()
        return self._polynomial(self.letters.get(number, number)) \
            if number in self.letters or number.is_Rational else None

    def _polynomial(self, part):
        return sympy.Poly(part, self.gens, domain="QQ")

    def _with_numbers(self, part):
        return part.as_expr().xreplace({letter: number for number, letter in self.letters.items()})

    def solved_for(self, value, count):
        """The variable where the line is `value`, or for an even `count` where it is
        −1 times that if that is what writes a root in `value` with no −1 before it."""
        times, less = (sympy.cancel(part / self.first) for part in (self.under, self.last))
        if count % 2 == 0 and times.could_extract_minus_sign():
            value = -value
        terms = [times * term for term in sympy.Add.make_args(value)]
        if len(terms) > 1 or sympy.denom(times).is_number and sympy.denom(less).is_number:
            return sympy.Add(*terms, -sympy.expand(less))
        # By hand, (ⁿ√c − b)/a and not ⁿ√c/a − b/a.
        under = sympy.denom(sympy.together(times + less))
        return (terms[0] * under - sympy.cancel(less * under)) / under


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
    times = _roots_of(1, count)
    is_whole = True
    number, outside, inside = _taken_out(whole, count)
    found = _of_a_number(number, count) if inside == 1 and times is not None else None
    if found is not None:
        found = [_times(root, outside) for root in found]
    else:
        one = outside * _root(number, inside, count)
        with_it = one
        if inside == 1 and number.is_negative and count % 2 == 0:
            times, with_it = times and _roots_of(-1, count), outside * sympy.root(-number, count)
        if times is not None and sympy.count_ops(one) <= MOST_OPERATIONS:
            found = [_times(root, with_it) for root in times]
        elif sympy.count_ops(one) <= MOST_ALONE:
            # A square has two roots, and they are both here.
            found, is_whole = [one] if count % 2 else [one, -one], count == 2
        else:
            return None
    y = sympy.Dummy("y")
    try:
        for root in found:
            # The power is worked out before c·yⁿ is, which is as long as c.
            checks.root(y**count - whole, y, root)
    except Failed:
        return None
    return Found(found, is_whole)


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
    multiple of n."""
    number, outside, inside = sympy.S.One, [], []
    for part, sign in zip(whole.as_numer_denom(), (1, -1)):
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


def _root(number, inside, count):
    """ⁿ√(`number`·`inside`) for n = `count`, or where that is vᵏ and k divides n the root
    of v of index n/k. That of a number below 0 for an odd n is the real one."""
    if inside == 1:
        return -sympy.root(-number, count) if number.is_negative and count % 2 else sympy.root(number, count)
    parts = [part.as_base_exp() for part in sympy.Mul.make_args(inside)]
    for index in sympy.divisors(sympy.igcd(count, *(power for _, power in parts)))[:0:-1]:
        # A number below 0 has no real root of an even index.
        if number.is_Rational and not (number < 0 and index % 2 == 0):
            root = sympy.root(abs(number), index)
            if root.is_Rational:
                under = sympy.Mul(root * sympy.sign(number), *(factor**(power // index) for factor, power in parts))
                return sympy.root(under, count // index)
    whole = sympy.cancel(number * inside)
    factored = sympy.factor(whole)
    return sympy.root(factored if sympy.count_ops(factored) < sympy.count_ops(whole) else whole, count)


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
