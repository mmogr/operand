"""A power or a factorial of numbers that would take long to make is not
made.

SymPy works a power of a fraction out exactly, whatever its size: 1.000001
to the power 10⁸ is a fraction of 600 million digits, which it makes before
anything looks at how large it is, in one multiplication that a cancel
cannot stop. What is too large to read back is refused where it is written
(write.py, coding.py), once it is made, and that bound is not this one:
SymPy holds 5000! and 2⁴⁰⁰⁰⁰ in no time, and the quotient of two such is
an ordinary answer. This is for what would take long to make at all.

- SymPy's own making of a power of a whole number or a fraction, of a
  factorial, and of Γ of a whole number and a half, is stood in for here
  (`_power`, `_factorial`, `_gamma`), once as the bridge loads and before
  SymPy's state is recorded (state.py). Where the count of the result's
  bits is more than MOST_BITS it raises TooLarge, which leaves as
  too-large, and otherwise it is SymPy's. That holds wherever SymPy would make one, as a
  request is built and while it is worked out. Γ(n + ½) SymPy makes one
  odd number at a time, which takes far longer than a factorial of its
  size, so it has a bound of its own, MOST_HALF.
- As a request is built (build.py), one past that is refused before SymPy
  is given it, but for Approximate. There a power of a number above 0 is
  held as its base and its exponent (`Held`), and the factorial of a whole
  number under 2⁶⁴ as that number (`HeldFactorial`), and each is worked
  out in decimals alone: 1.000001 to the power 10⁸ is e¹⁰⁰ less a little.
  What is held is a number for sums, products, quotients and powers of
  fractions to be made of, and for nothing else: a function of one, and a
  power to one, is refused (build.py).

The bits are counted and not worked out, so the bound is on the count
and not on the bits. A power's count is the bits of the larger of the
fraction's numerator and denominator, times the exponent: it is never
under the bits by more than one, and is over by less than a twenty-fifth,
so a power whose bits are within a twenty-fifth under MOST_BITS may be
refused, as 3 to the power 3,100,000 is, of 4,913,384 bits. A power
that is not a whole number has a bound of its own, MOST_FRACTION. A
factorial's count is n times two bits fewer than n has, which is within
a twentieth of its bits either way: at this bound the largest made,
294,117!, has 4,918,628 bits, and 300,000!, of 5,025,583, is refused. A
power of 0, 1 or −1 has no bits to
count, and nor has a number to a power of 1 or less either way: its
reciprocal and its roots are no larger than it is. A square is a power as
any other is.

SymPy makes the float of a fraction through mpmath, which is slow for a
long one that ends in many noughts, as one made of factorials does: that
is stood in for too (`fraction`), and gives the same float.
"""

import sympy

# The most a count of bits may be for the number to be made. In the
# embedded interpreter on a Mac a power of 3 of that many bits takes 0.4 s
# to make, a power of 1.000001 with that many in its numerator 0.8 s, and
# the factorial of 300,000, of 5,025,583 bits, 0.7 s. At 2,000,000 bits
# the three take 0.1 s, 0.2 s and 0.2 s, at 8,000,000 1.0 s, 1.9 s and
# 1.6 s, and at 10,000,000 1.5 s, 2.4 s and 2.2 s; a power of 3 of
# 50,000,000 bits takes 15 s.
MOST_BITS = 5_000_000
# The most for a power that is not a whole number. To add two fractions
# SymPy takes the largest whole number that goes into both denominators,
# which takes four times as long for twice the bits and is not stopped by
# a cancel: for two of 1,000,000 and 2,000,000 bits 5 s, and for two of
# 2,000,000 and 4,000,000, 21 s. Whole numbers are added in no time. It
# is also the most for any power that Approximate has made, which holds
# one past it: a quotient of two whole powers that share no factor is as
# slow to make as a sum of fractions, 16 s for 3 to the power 3,000,000
# over 2 to the power 4,700,000, and its decimal takes none of that. A
# factorial over factorials is made at once, as one divides the other.
MOST_FRACTION = 2_000_000
# The largest n of which Γ(n + ½) is made: at 20,000 it takes 0.15 s and has
# 280,000 bits, at 50,000 a second, and at 131,071 six.
MOST_HALF = 20_000
# What the bits of a base under 2⁶⁴ are counted to: those of its 16th power.
FINER = 16
# The most bits of a whole number whose factorial is held, and of the
# numerator and the denominator of a power that what is held is raised to.
HELD_BITS = 64
# The most bits of the numerator and of the denominator of the exponent of
# a power that is held: the logarithm of its base is worked out to as many
# more.
HELD_EXPONENT = 4096
# The bits of a numerator or a denominator past which a fraction's float
# is made here and not by mpmath (`_float`).
LONG = 4096


class TooLarge(ArithmeticError):
    """A number of more than MOST_BITS bits was about to be made."""


class Kept(sympy.Function):
    """A number above 0 that would take long to make, which SymPy works
    out in decimals and does nothing else with."""

    @classmethod
    def eval(cls, *_):
        return None

    def _eval_is_extended_real(self):
        return True

    def _eval_is_positive(self):
        return True

    def _eval_is_finite(self):
        return True


class Held(Kept):
    """A power held as its base, which is above 0, and its exponent: e to
    the power of the exponent times the logarithm of the base. One part in
    2ⁿ of the base is one in 2ⁿ of that logarithm added, and the exponent
    times that of the product, so the product is worked out to as many
    more bits as the exponent has and the logarithm has before its point.
    Rounded to the digits asked for first, 1 + 10⁻²⁵ is 1, and its power 1
    for e."""

    def _eval_evalf(self, prec):
        base, exponent = self.args
        # The logarithm is of the base as a float of as many bits as are
        # worked to, which moves it by no more than they hold: mpmath,
        # given a whole number, takes the noughts off its end 8 bits at a
        # time, 0.1 s each time for 10 to the power 350,000.
        more = prec + _bits(exponent) + _bits(sympy.log(_as_float(base, 64))) + 16
        return sympy.exp((exponent * sympy.log(_as_float(base, more)))._evalf(more))._evalf(prec)


class HeldFactorial(Kept):
    """n! held as n, a whole number: Γ(n + 1), which mpmath works out
    without making it, from n to twice as many more bits as n has."""

    def _eval_evalf(self, prec):
        number = self.args[0]
        more = prec + 2 * _bits(number) + 16
        return sympy.gamma(number + 1, evaluate=False)._eval_evalf(more)._evalf(prec)


def _bits(number):
    """The bits of a real number before its point."""
    return int(abs(number)).bit_length()


def _as_float(fraction, precision):
    """A fraction as a float of `precision` bits."""
    return sympy.Float._new(fraction._as_mpf_val(precision), precision)


def holds(part):
    """Whether `part` has in it a number that is held."""
    return isinstance(part, sympy.Basic) and part.has(Kept)


def bits(base, exponent):
    """The bits of the larger of the numerator and the denominator of
    `base` to the power `exponent`, both fractions: never under by more
    than one, and over by less than a twenty-fifth. 0 for what is not
    fractions, for a power of 0, 1 or −1, and for a power of 1 or less
    either way."""
    if not (isinstance(base, sympy.Rational) and isinstance(exponent, sympy.Rational)) or abs(exponent) <= 1:
        return 0
    largest = max(abs(base.p), base.q)
    if largest == 1:
        return 0
    size = largest.bit_length()
    finer = (largest ** FINER - 1).bit_length() if size <= 64 else size * FINER
    return finer * abs(exponent.p) // (FINER * exponent.q)


def is_past(base, exponent, held=False):
    """Whether `base` to the power `exponent` would take long to make, or
    to add to another once made: past MOST_BITS for a whole number to a
    power above 0, and past MOST_FRACTION for any other, and for any
    where `held`, as for Approximate, which then holds it as it is
    written."""
    counted = bits(base, exponent)
    # Counted only of fractions, so both are fractions here.
    whole = base.q == 1 and exponent > 0 if counted else False
    return counted > (MOST_BITS if whole and not held else MOST_FRACTION)


def is_past_factorial(number):
    """Whether n! would take long to make: it has n times the bits of n/e,
    which are counted here as two less than those of n."""
    return isinstance(number, sympy.Integer) and number > 2 and int(number) * (_bits(number) - 2) > MOST_BITS


def is_past_half(number):
    """Whether Γ of `number`, a whole number and a half, would take long
    to make."""
    return isinstance(number, sympy.Rational) and number.q == 2 and abs(number.p) // 2 > MOST_HALF


def is_small(exponent):
    """Whether what is held may be raised to `exponent`: a fraction whose
    numerator and denominator have HELD_BITS bits or fewer."""
    return isinstance(exponent, sympy.Rational) and max(_bits(exponent.p), _bits(exponent.q)) <= HELD_BITS


def power(base, exponent, held):
    """What build.py makes of a power of fractions past MOST_BITS, whose
    base is above 0: a `Held` for Approximate, where `held`, and the
    exponent's numerator and denominator have HELD_EXPONENT bits or fewer,
    and otherwise TooLarge."""
    if not held or max(_bits(exponent.p), _bits(exponent.q)) > HELD_EXPONENT:
        raise TooLarge()
    return Held(base, exponent)


def factorial(number, held):
    """n!, held for Approximate, where `held`, if it would take long to
    make and n is under 2 to the power HELD_BITS, and TooLarge if it is
    not under."""
    if not is_past_factorial(number):
        return sympy.factorial(number)
    if not held or _bits(number) > HELD_BITS:
        raise TooLarge()
    return HeldFactorial(number)


def gamma(number, held):
    """Γ(n), which for a whole number is (n − 1)!, as `factorial` makes
    that; and TooLarge for a whole number and a half past MOST_HALF."""
    if is_past_half(number):
        raise TooLarge()
    return factorial(number - 1, held) if is_past_factorial(number - 1) else sympy.gamma(number)


def _power(own):
    def power(self, exponent):
        if is_past(self, exponent):
            raise TooLarge()
        return own(self, exponent)
    return power


def _factorial(own):
    def factorial(cls, number):
        if is_past_factorial(number):
            raise TooLarge()
        return own(cls, number)
    return classmethod(factorial)


def _gamma(own):
    def gamma(cls, number):
        if is_past_half(number):
            raise TooLarge()
        return own(cls, number)
    return classmethod(gamma)


def fraction(numerator, denominator, precision, rounding="d"):
    """The float of a fraction as mpmath makes it (`from_rational`), to
    `precision` bits, rounded towards 0 or, for "n", to the nearest. For
    a long numerator or denominator it is made here by one division:
    mpmath first takes the noughts off the end of each, 8 bits at a time,
    moving the whole number each time, and 100000! ends in 100,000 of
    them, which took 2.4 s each time SymPy worked such a fraction out."""
    if max(abs(numerator), denominator).bit_length() <= LONG or rounding not in ("d", "n"):
        return SYMPYS[5](numerator, denominator, precision, rounding)
    # The quotient to 2 bits or more past those asked for, and whether
    # anything is left over.
    moved = precision + 2 + denominator.bit_length() - abs(numerator).bit_length()
    over = abs(numerator) << moved if moved >= 0 else abs(numerator) >> -moved
    left = moved < 0 and abs(numerator) & ((1 << -moved) - 1) != 0
    quotient, rest = divmod(over, denominator)
    if rounding == "n":
        # With a last bit for what is left over, rounded once.
        quotient, moved = (quotient << 1) | (1 if rest or left else 0), moved + 1
    else:
        past = quotient.bit_length() - precision
        quotient, moved = quotient >> past, moved - past
    sign, mantissa, exponent, bits = sympy.Integer(quotient if numerator > 0 else -quotient)._as_mpf_val(precision)
    return sign, mantissa, exponent - moved, bits


def _float(self, precision):
    return fraction(self.p, self.q, precision, "n")


# SymPy's own, which these stand in place of.
SYMPYS = (sympy.Integer._eval_power, sympy.Rational._eval_power, sympy.factorial.eval.__func__,
          sympy.gamma.eval.__func__, sympy.Rational._as_mpf_val, sympy.core.evalf.from_rational)
sympy.Integer._eval_power = _power(SYMPYS[0])
sympy.Rational._eval_power = _power(SYMPYS[1])
sympy.factorial.eval = _factorial(SYMPYS[2])
sympy.gamma.eval = _gamma(SYMPYS[3])
sympy.Rational._as_mpf_val = _float
sympy.core.evalf.from_rational = fraction
