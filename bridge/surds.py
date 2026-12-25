"""Whether a number written with roots is 0, or is a root of a polynomial with
rational coefficients, or what is written with roots and names is 0, shown by exact
arithmetic in a time that is short.

SymPy shows it by simplifying the polynomial at the number, which tries many
ways to write it: for ⁷√2·(cos 2π/7 + i sin 2π/7) and x⁷ − 2 it took 5 s and
did not come to 0, and for the roots of x³ + x² + x + 2 it searched for the
polynomials of numbers that hold them and did not end in two minutes.

Here the number is written as a polynomial in letters, each of which stands for
one root:

- z for e^(2πi/N), which holds i, each root of −1, and the sine and the cosine
  of each rational multiple of π. Φ(z) = 0, where Φ is the Nth cyclotomic
  polynomial;
- for each prime p under a root, g for the real root ᵏ√p. gᵏ = p; or where k is
  even and z holds √p, the power k/2 of g is that. √2 is e^(πi/4) + e^(−πi/4),
  and for an odd p Gauss's sum of (a/p)·e^(2πia/p) for a from 1 to p − 1, where
  (a/p) is Legendre's symbol, is √p if p is 1 more than a multiple of 4, and
  i√p if it is 3 more. The root of a fraction is the quotient of those of its
  primes, and that of a negative number is that of its size times the root of −1;
- for any other number B under a root, w for the principal root ᵏ√B times D,
  where B is U/D for two polynomials in the letters before it. wᵏ = U·Dᵏ⁻¹;
- for a number that is none of these, as π, ln 2 and sin 1 are, a letter of its
  own that no equation is about. A power of e, or of a number above 0, to a real
  exponent is a root of another such, and to a sum is a product: e^((1 + √2)/7) is
  ⁷√e·⁷√(e^√2);
- for a name, a letter no equation is about too, so what is shown to be 0 with a
  name in it is 0 at every value of the name at which it has a value: ⁵√(a/b) is
  w with w⁵ = a·b⁴/b⁵.

The sine and the cosine of a·atan t, with a rational and t real, are written with
the power a of the number of size 1 whose angle is atan t (`_with_angle`): as
that is between −π/2 and π/2, the principal power is e^(i·a·atan t).

So ⁷√π is w with w⁷ = π, and is shown to be a root of x⁷ = π whatever π is.

One letter has one k, the least common multiple of the indices of the roots of
its number: the principal root ᵃ√B is the power k/a of the principal root ᵏ√B.

Each equation is true of the numbers the letters stand for, so whatever is
equal to 0 by those equations alone is 0. The polynomial is worked out at the
number and each product replaced by its remainder on division by the equations.
If nothing remains, the value is a sum of multiples of what is 0, so it is
exactly 0, and the number is a root. No digit is rounded and nothing is compared
with a tolerance, so this shows as much as a simplification to 0 does. A quotient
is held as two polynomials, the lower of which is a product of numbers divided
by: each is shown not to be 0 by its decimals (`decimals.is_told_from_0`), but for
one with a name in it, which is only not to come to 0 by the equations. So is
each number with a letter of its own, which shows it to have a value.

What remains when something does shows nothing: √6 − √(2 + √3)·(3 − √3) is 0 by
no equation above. Then, and for a number written any other way, `is_root` and
`is_zero` are False, which is not to say that the number is no root, or not 0.
"""

import sympy

from . import decimals

HALF = sympy.Rational(1, 2)
# The most pairs of terms in a product of two polynomials in the letters, and
# the largest N. A number past either is not worked out.
MOST_PAIRS = 100_000
MOST_TURNS = 1_000
# The largest number a prime is looked for up to. What is left of a number once
# those are taken out is taken for one more, which no equation above needs to be
# prime.
MOST_PRIME = 2**15


class _Unknown(Exception):
    """The number is not one of those above, or is too long."""


def is_root(polynomial, number):
    """Whether `number` is shown to be a root of `polynomial`, a SymPy Poly
    over the rationals. It may be, and not be shown to be."""
    try:
        letters = _Letters(number)
        over, under = letters.quotient(number)
        # The value times the lower part to the power of the degree.
        value, power = letters.ring.zero, letters.ring.one
        for coefficient in polynomial.all_coeffs():
            value = letters.times(value, over) + power * letters.rational(coefficient)
            power = letters.times(power, under)
        return not letters.times(value, letters.ring.one)
    except _Unknown:
        return False


def is_zero(number):
    """Whether `number` is shown to be exactly 0, with nothing in it divided by
    0, or, where it has names in it, to be 0 wherever it has a value. It may be 0,
    and not be shown to be."""
    try:
        return not _Letters(number).quotient(number)[0]
    except _Unknown:
        return False


class _Letters:
    """The letters one number is written in, and what each number in it is."""

    def __init__(self, number):
        # N; the k of each prime; that of each other number under a root, one
        # after those in it; and the numbers with a letter of their own.
        self.turns, self.primes, self.others, self.alone = 1, {}, {}, {}
        self._look(number)
        if self.turns > MOST_TURNS:
            raise _Unknown()
        # The last number is the first in the order of the letters, so that
        # each equation's highest term is a power of its own letter alone.
        names = [sympy.Dummy() for _ in range(1 + len(self.alone) + len(self.primes) + len(self.others))]
        self.ring, *made = sympy.ring(names, sympy.QQ, sympy.lex)
        made.reverse()
        self.turn = made.pop(0)
        self.of_alone = {number: made.pop(0) for number in self.alone}
        self.of_prime = dict(zip(self.primes, made))
        self.of_other = dict(zip(self.others, made[len(self.primes):]))
        self.found = {}
        turned = sympy.cyclotomic_poly(self.turns, polys=True).all_coeffs()
        self.equations = [sum((self.rational(part) * self.turn**place for place, part in enumerate(reversed(turned))),
                              self.ring.zero)]
        self.equations += [self._of_a_prime(prime, index) for prime, index in self.primes.items()]
        for number, index in self.others.items():
            over, under = self.quotient(number)
            self.equations.append(self.of_other[number]**index - self.times(over, self.power(under, index - 1)))

    def _look(self, number):
        """Finds the letters `number` takes."""
        if number.is_Rational:
            return
        if number is sympy.I:
            self.turns = sympy.ilcm(self.turns, 4)
        elif number.is_Add or number.is_Mul:
            for part in number.args:
                self._look(part)
        elif isinstance(number, sympy.Abs):
            self._look(_without_size(number))
        elif (powers := _powers(number)) is not None:
            for base, times in powers:
                self._look_under(base, times.q)
        elif (angles := _angles(number)) is not None:
            self.turns = sympy.ilcm(self.turns, 4)
            for times, base in angles:
                self._look_under(base, times.q)
        elif number not in self.alone:
            if not number.is_Symbol and (number.has(sympy.Float) or not _is_told_from_0(number)):
                raise _Unknown()
            self.alone[number] = None

    def _look_under(self, base, index):
        if index == 1:
            self._look(base)
            return
        fraction, rest = _split(base)
        if fraction < 0:
            self.turns = sympy.ilcm(self.turns, 2 * index)
        for prime in _primes(fraction):
            self.primes[prime] = sympy.ilcm(self.primes.get(prime, 1), index)
        if rest != 1:
            self._look(rest)
            self.others[rest] = sympy.ilcm(self.others.get(rest, 1), index)

    def _of_a_prime(self, prime, index):
        """A power of the letter of a prime less what it is equal to."""
        letter = self.of_prime[prime]
        if index % 2 or self.turns % (8 if prime == 2 else prime if prime % 4 == 1 else 4 * prime):
            return letter**index - prime
        if prime == 2:
            root = self._turned(HALF / 2) + self._turned(-HALF / 2)
        else:
            root = sum((self._turned(sympy.Rational(2 * part, prime)) * (1 if pow(part, prime // 2, prime) == 1 else -1)
                        for part in range(1, prime)), self.ring.zero)
            root = root if prime % 4 == 1 else -self.times(root, self._turned(HALF))
        return letter ** (index // 2) - root

    def rational(self, number):
        return self.ring.ground_new(sympy.QQ(int(number.p), int(number.q)))

    def times(self, one, other):
        """The remainder of the product of two polynomials."""
        if len(one) * len(other) > MOST_PAIRS:
            raise _Unknown()
        return (one * other).rem(self.equations)

    def power(self, one, exponent):
        found = self.ring.one
        for bit in bin(exponent)[2:]:
            found = self.times(found, found)
            if bit == "1":
                found = self.times(found, one)
        return found

    def quotient(self, number):
        """The two polynomials whose quotient is `number`."""
        if number not in self.found:
            self.found[number] = self._quotient(number)
        return self.found[number]

    def _quotient(self, number):
        one = self.ring.one
        if number.is_Rational:
            return self.rational(number), one
        if number is sympy.I:
            return self._turned(HALF), one
        if number.is_Add or number.is_Mul:
            over, under = self.quotient(number.args[0])
            for part in number.args[1:]:
                first, second = self.quotient(part)
                if number.is_Mul:
                    over, under = self.times(over, first), self.times(under, second)
                elif second == under:
                    over += first
                else:
                    over, under = self.times(over, second) + self.times(first, under), self.times(under, second)
            return over, under
        if isinstance(number, sympy.Abs):
            return self.quotient(_without_size(number))
        if number in self.alone:
            return self.of_alone[number], one
        if (powers := _powers(number)) is not None:
            found = one, one
            for power in powers:
                found = self._product(found, self._to_a_power(*power))
            return found
        # The sine or the cosine of an angle, from e to the power of i times
        # the angle and of −i times it.
        ahead, behind = (one, one), (one, one)
        for times, base in _angles(number):
            ahead = self._product(ahead, self._to_a_power(base, times))
            behind = self._product(behind, self._to_a_power(base, -times))
        half = self.rational(HALF)
        first, second = self.times(ahead[0], behind[1]), self.times(behind[0], ahead[1])
        under = self.times(ahead[1], behind[1])
        if isinstance(number, sympy.cos):
            return (first + second) * half, under
        return self.times(second - first, self._turned(HALF)) * half, under

    def _product(self, one, other):
        return self.times(one[0], other[0]), self.times(one[1], other[1])

    def _turned(self, halves):
        """e to the power πi·`halves`."""
        place = halves * self.turns / 2
        return self.times(self.turn ** int(place % self.turns), self.ring.one)

    def _to_a_power(self, base, exponent):
        """The quotient `base`, not 0 where `exponent` is below 0, to a
        rational power, the principal one."""
        one = self.ring.one
        # Under a root only what is left of the number has letters (`_look_under`).
        part = base if exponent.q == 1 else _split(base)[1]
        if exponent < 0 and not (self.quotient(part)[0] if base.free_symbols else _is_told_from_0(base)):
            raise _Unknown()
        count = abs(int(exponent.p))
        if exponent.q == 1:
            over, under = self.quotient(base)
            over, under = self.power(over, count), self.power(under, count)
            return (over, under) if exponent > 0 else (under, over)
        fraction, rest = _split(base)
        found = self._turned(exponent) if fraction < 0 else one
        for prime, times in _primes(fraction).items():
            index = self.primes[prime]
            whole, left = divmod(int(times * exponent * index), index)
            found = self.times(found, self.of_prime[prime] ** left * sympy.QQ(prime) ** whole)
        if rest == 1:
            return found, one
        count = int(count * self.others[rest] / exponent.q)
        over, under = self.power(self.of_other[rest], count), self.power(self.quotient(rest)[1], count)
        return self._product((found, one), (over, under) if exponent > 0 else (under, over))


def _is_told_from_0(number):
    """Whether a number is shown not to be 0. One with a name in it is not."""
    if number.is_Rational:
        return number != 0
    return number.is_number and decimals.is_told_from_0(number)


def _sign(number):
    """1 for a number above 0 and −1 for one below it, as its decimals show."""
    sign = decimals.sign(number)[0] if number.is_number else None
    if sign not in (1, -1):
        raise _Unknown()
    return sign


def _split(base):
    """A number under a root as a fraction and what is left, whose principal
    roots have the product of the two's: the fraction is above 0 unless it is
    the whole number. So 4 + 4∛2 is under a root as 1 + ∛2 is."""
    if isinstance(base, sympy.Abs):
        base = _without_size(base)
    if base.is_Rational:
        return base, sympy.S.One
    fraction, rest = base.as_content_primitive()
    return (fraction, rest) if fraction.is_Rational and fraction > 0 else (sympy.S.One, base)


def _without_size(number):
    """The number an absolute value is, which is what is in it or −1 times that,
    by the sign its decimals show that to have."""
    sign = _sign(number.args[0])
    return sign * number.args[0]


def _powers(number):
    """The numbers, each with the rational power of it, whose product is `number`:
    itself and its exponent where it is a root or a whole power. For a power of e or
    of a number above 0 to any other exponent there is one for each term of that.
    One to a real exponent is above 0, so a fraction of that exponent is that power
    of it. None for any other number, and where there is one alone, to the power 1."""
    if number.is_Pow and number.exp.is_Rational:
        return [(number.base, number.exp)]
    if not isinstance(number, (sympy.Pow, sympy.exp)):
        return None
    base, exponent = number.as_base_exp()
    if not base.is_positive:
        return None
    found = []
    for term in sympy.Add.make_args(sympy.expand_mul(exponent)):
        times, rest = term.as_coeff_Mul()
        found.append((sympy.Pow(base, rest), times) if rest.is_real else (sympy.Pow(base, term), sympy.S.One))
    return None if len(found) == 1 and found[0][1] == 1 else found


def _angles(number):
    """Of the sine or the cosine of an angle, the rational number a and the number
    B of each term of the angle, where e to the power of i times the term is B to
    the power a: −1 for a multiple of π, and for one of atan t as the docstring
    above says. None for any other number."""
    if not isinstance(number, (sympy.sin, sympy.cos)):
        return None
    found = []
    for term in sympy.Add.make_args(number.args[0]):
        times, rest = term.as_coeff_Mul()
        if times.is_Rational and rest is sympy.pi:
            found.append((times, sympy.S.NegativeOne))
        elif times.is_Rational and isinstance(rest, sympy.atan) and rest.args[0].is_real:
            found.append((times, _with_angle(rest.args[0])))
        else:
            return None
    return found


def _with_angle(tangent):
    """The number of size 1 whose angle is atan of a real number, U/D. It is
    written as (D + iU)/√(D² + U²), or −1 times that for D below 0, multiplied
    out: SymPy takes that square root where it writes the root of D + iU, and as
    √(1 + U²/D²) it would be a letter of its own."""
    over, under = tangent.as_numer_denom()
    sign = _sign(under)
    return sign * (under + sympy.I * over) / sympy.sqrt(sympy.expand(under**2 + over**2))


def _primes(number):
    """The primes up to MOST_PRIME of the size of a fraction, and what is left
    of it, each a whole number above 1 with its count, below 0 for one of the
    denominator."""
    found = {}
    for whole, sign in ((abs(int(number.p)), 1), (int(number.q), -1)):
        parts = sympy.factorint(whole, limit=MOST_PRIME, use_rho=False, use_pm1=False, use_ecm=False)
        found.update({int(prime): sign * count for prime, count in parts.items() if prime != 1})
    return found
