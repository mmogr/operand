"""Compares the two sides of an equation as typed at sample numbers, real and
complex, so that neither that every number solves it nor that none does is
said on SymPy's word alone. SymPy's `Complexes`, its empty set and an
equation it decides as it is built are no proof: it takes √(x²) = x as true
of every number, though it is false of -1, and finds no root of
(2x + 2)/(x + 1) = 2, which every number but -1 solves.

The equation is worked out from the innermost part outwards, each part a
decimal of 50 digits or more before the next is built from it, so nothing in it
is cancelled or joined and a part with no value leaves the whole with none.
An odd root of a negative number is the real one, as solve takes it.

The numbers are below -1, between -1 and 0, between 0 and 1 and above 1, and
complex in each quadrant, off both axes, small and large in each (GROUPS), as
√((x + 100)²) = x + 100 fails only below -100. Any name but the variable is
given a number from the same groups. A number at which the equation has no
value is passed over, and nothing is said when too few have one.
"""

import sympy

# The digits worked to, in turn, for as long as a sum loses more than half of
# them: (eˣ + 1) - eˣ loses 355 at 9001/11, and tanh 10x - 1 64 at 37/5. A sum
# that still does at the last is 0, as sin² x + cos² x - 1 is.
DIGITS = (50, 400, 3000)
# How large a number a function or an exponent is worked out at: e^(e^1000)
# would take more memory than there is.
MAXIMUM = 100_000
# How near two workings of a value are, against its size, to agree, and the
# digits they are worked to in turn: the second and the fourth each have a
# working a little past them to agree with, as the gamma function 10⁻³² from
# a pole loses 32 of its first 50 digits, and 1 − cos(x⁴) loses 256 there.
# A value that is given was worked out to the second of them or more. As
# the gamma function's first working to 1000 digits takes seconds, it and
# the factorial are worked out to SLOW_DIGITS at most, and have no value
# past that.
AGREE = sympy.Rational(1, 10**20)
SETTLED = (50, 400, 450, 3000, 3050)
SLOW = (sympy.gamma, sympy.factorial)
SLOW_DIGITS = 450
# The samples nearer 0 than this are the small ones. At the others two sides
# may be too near to be told apart, as tanh 1000 and 1 are.
SMALL = 9


def _groups():
    ratio = sympy.Rational
    real = [
        [ratio(-7, 3), ratio(-29, 4), ratio(-8017, 7), ratio(-1000003, 9)], [ratio(-5, 7), ratio(-2, 19)],
        [ratio(4, 11), ratio(1, 23)], [ratio(13, 6), ratio(37, 5), ratio(9001, 11), ratio(1000003, 7)],
    ]
    first = [(ratio(3, 7), ratio(2, 9)), (ratio(5, 3), ratio(17, 4)), (ratio(23, 6), ratio(5, 13)),
             (ratio(900, 7), ratio(7001, 9))]
    return real + [[right * x + up * y * sympy.I for x, y in first] for right in (1, -1) for up in (1, -1)]


GROUPS = _groups()


class _Lost(Exception):
    """A sum has lost more than half its digits."""


def always_equal(equation, variable):
    """Whether the two sides of `equation` are equal at every sample at which
    it has a value, there being one in each group."""
    for group, numbers in enumerate(GROUPS):
        valued = False
        for at in _names(equation, variable, group, numbers):
            found = _equal(equation, at, near=True)
            if found is False:
                return False
            valued = valued or found
        if not valued:
            return False
    return True


def never_equal(equation, variable):
    """Whether the two sides of `equation` differ at every small sample at
    which it has a value, there being one in each group."""
    for group, numbers in enumerate(GROUPS):
        found = [_equal(equation, at)
                 for at in _names(equation, variable, group, [number for number in numbers if abs(number) < SMALL])]
        if True in found or False not in found:
            return False
    return True


def _names(equation, variable, group, numbers):
    """What each name of `equation` is at each of `numbers`, a group's: the
    variable the number, and any other name a number of another group."""
    others = sorted(equation.free_symbols - {variable}, key=lambda name: name.name)
    for index, number in enumerate(numbers):
        at = {variable: number}
        for shift, name in enumerate(others, 1):
            other = GROUPS[(group * 3 + shift * 5 + index) % len(GROUPS)]
            at[name] = other[(index + shift) % 2]
        yield at


def _equal(equation, at, near=False):
    """Whether the sides are equal at the numbers `at`, or None where one has
    no value. With `near` two that agree to half of the first digits are
    equal, which is no proof: tanh 1000 and 1 do."""
    for digits in DIGITS:
        try:
            left, right = _value(equation.lhs, at, digits), _value(equation.rhs, at, digits)
            if left is None or right is None:
                return None
        except _Lost:
            continue
        try:
            return _sum([left, -right], digits) == 0
        except _Lost:
            if near:
                return True
    return None


def settled(part, at, most, strict=False):
    """The decimal `part` is at the numbers `at`, one for each of its names,
    worked out part by part as a side of an equation is, to each of SETTLED
    in turn until two workings running agree to AGREE of their size: what a
    working loses to rounding, as 1 + x² does its x² at an x of 10⁻³², the
    next shows. A function or an exponent is worked out at a number up to
    `most` in size, a power of e among them. With `strict`, a term too small
    to show in its sum at the digits worked to, as an x of e^(−10³²) is
    beside 1, makes the working no working: no number of digits here would
    show what it comes to. None where it has no value, or no two workings
    agree."""
    before = None
    for digits in SETTLED:
        try:
            found = _value(part, at, digits, most, strict)
        except _Lost:
            before = None
            continue
        if found is None:
            return None
        if before is not None and abs(found - before) <= AGREE * max(1, abs(found)):
            return found
        before = found
    return None


def _sum(terms, digits, strict=False):
    """The sum of numbers worked out to `digits`. With `strict` it is lost
    when a term is too small to show in it, and is never taken for 0."""
    found = sympy.N(sympy.Add(*terms), digits)
    largest = max(map(abs, terms))
    if strict and any(term != 0 and abs(term) * 10 ** digits < largest for term in terms):
        raise _Lost
    if abs(found) * 10 ** (digits // 2) > largest:
        return found
    if (strict or digits != DIGITS[-1]) and any(terms):
        raise _Lost
    return sympy.S.Zero


def _value(part, at, digits, most=None, strict=False):
    """The decimal `part` is at the numbers `at`, or None where it has no
    value or one too large to work out: a function or an exponent past
    MAXIMUM, though a power of e is worked out at any number; or, where
    `most` is given, anything past `most` but a logarithm or an absolute
    value, which are worked out at a number of any size, and a function of
    SLOW past SLOW_DIGITS."""
    if part in at:
        return sympy.N(at[part], digits)
    if not all(isinstance(item, sympy.Expr) for item in part.args):
        # As the derivative of f(x), which holds what it is taken by.
        return None
    if most is not None and digits > SLOW_DIGITS and isinstance(part, SLOW):
        return None
    if not part.args:
        found = sympy.N(part, digits)
    else:
        values = [_value(item, at, digits, most, strict) for item in part.args]
        if None in values:
            return None
        if isinstance(part, sympy.Pow):
            found = _power(part, *values, digits, most or MAXIMUM)
        elif isinstance(part, sympy.Add):
            found = _sum(values, digits, strict)
        elif isinstance(part, sympy.Mul):
            found = sympy.N(sympy.expand(sympy.Mul(*values)), digits)
        elif isinstance(part, (sympy.log, sympy.Abs) if most else sympy.exp) \
                or all(abs(value) <= (most or MAXIMUM) for value in values):
            found = sympy.N(part.func(*values), digits)
        else:
            return None
    return found if found is not None and found.is_number and found.is_finite else None


def _power(power, base, exponent, digits, most):
    size = abs(exponent)
    if size > most or base != 0 and size * abs(sympy.log(abs(base))) > most:
        return None
    if base == 0:
        return sympy.S.One if exponent == 0 else sympy.S.Zero if sympy.re(exponent) > 0 else None
    exact = None if power.exp.free_symbols else power.exp.doit()
    if isinstance(exact, sympy.Rational):
        exponent = exact
        if exact.q > 1 and exact.q % 2 == 1 and base.is_real and base < 0:
            return sympy.N((-1 if exact.p % 2 else 1) * (-base) ** exact, digits)
    return sympy.N(base ** exponent, digits)
