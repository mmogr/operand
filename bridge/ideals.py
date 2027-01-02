"""How many different solutions polynomial equations in several unknowns have, those that are not real among them, and
all of them as the roots of one polynomial.

The coefficients are whole numbers. SymPy adds and multiplies the polynomials, and solves linear equations in fractions.
Its Gröbner basis, its resultant and its solvers are not asked.

- `basis` puts the equations together two at a time, as Buchberger does, until what every two make is 0 once those there
  are have been taken from it. Each polynomial there is made of the equations by sums and products alone, so it is 0 at
  every solution. Where a number comes out there is no solution.
- A product of unknowns that no first term divides is left over. Where there is no end of those there is no end of
  solutions. Otherwise each unknown has a least polynomial of its own: that polynomial without its repeated factors is 0
  at every solution too, and is put with the rest (A. Seidenberg, 1974). Of the products then left over there are D.
- For the first whole number k at which 1, u, …, u^(D − 1) are independent, where u is x + k·y + k²·z + …, u has one
  polynomial m of degree D, and each unknown is a polynomial X in u.

What is given is held to its own proof (`_hold`), whatever was done on the way:

- there are no more than D solutions, as every polynomial is, but for what is 0 at each solution, a sum of the D products
  left over: were there more solutions, some polynomial would be 0 at D of them and 1 at another. That is so of a
  basis that lacks something as well, as each step from a product to such a sum takes a multiple of a polynomial there, and
  so an unknown's own polynomial is 0 at each solution: that it adds up is looked at again (`_Tables.own`);
- there are no fewer, as m is of degree D and has no root twice, each equation with the X in it is 0 but for a multiple of
  m, and u with the X in it is u: so each root of m is a solution, and no two are one.

Where that does not hold the answer is that it could not be confirmed. That there is no end of solutions is said once
every two of the last polynomials are put together again, with none passed over (`_is_done`).
"""

import sympy
from sympy.polys.matrices import DomainMatrix
from sympy.polys.matrices.exceptions import DMNonInvertibleMatrixError

from .sentences import Failed

# The most that `basis` is let take: the terms that are added, times how many 64 binary digits their first numbers have.
# What taking polynomials into factors may cost (endless.py) is taken from the same.
MOST_WORK = 3_000_000
# The most products left over where a solution that is one several times over is counted so.
MOST_LEFT = 100
# The most that is let be worked with the products left over: how many there are to the fourth power, times the square of
# the binary digits that a number of theirs has. Two equations of degree 5 with numbers of 3 digits come to 3·10¹⁰ and take
# half a second, and with numbers of 20 digits to 10¹² and take 7 s.
MOST_TABLES = 10 ** 11
# A prime unlikely to be typed: a number that it divides counts as 0 in `_rank`, and the answer may then be refused.
PRIME = 1_618_033_988_749_894_853

QQ = sympy.QQ


class Points:
    """The solutions of some equations: the roots of `polynomial`, and what each unknown is at one, a polynomial in it. `own`
    is a polynomial of each unknown alone, with no root twice, whose roots are what it is at the solutions, and `weights` how
    many times each unknown there is in the number that is the root."""

    def __init__(self, polynomial, values, own, weights):
        self.polynomial, self.values, self.own, self.weights = polynomial, values, own, weights


def points(equations, most, beside=0):
    """The solutions of polynomials in one ring over the whole numbers, each to be 0, or None where there is none. The first
    `beside` of its letters are given by the others, and are not in u. too-large past `most` of them, and
    no-end-of-solutions."""
    found = basis(equations)
    if any(one.is_ground for one in found):
        return None
    if not found or not _has_an_end(found):
        if not _is_done(found, equations):
            raise Failed("check-failed")
        raise Failed("no-end-of-solutions")
    own = _Tables(found, MOST_LEFT).own()
    apart = [one.sqf_part() for one in own]
    if any(one.degree() < whole.degree() for one, whole in zip(apart, own)):
        ring = found[0].ring
        found = basis(found + [in_ring(one, ring, place) for place, one in enumerate(apart)])
    polynomial, values, weights = _Tables(found, most).told_apart(beside)
    _hold(equations, polynomial, values, weights)
    return Points(polynomial, values, apart, weights)


def of_numbers(polynomial, values):
    """Some numbers in the field of a root of a polynomial with no factors, each a polynomial in that root, as Points: at the
    roots of a polynomial of their own, which are as many as there are different ways for all of them to be."""
    size = polynomial.degree()

    def powers(one):
        found = [_polynomial([QQ.one])]
        for _ in range(size):
            found.append((found[-1] * one).rem(polynomial))
        return [[QQ.from_sympy(part.nth(power)) for power in range(size)] for part in found]

    def least(rows):
        degree = _rank(rows)
        return _polynomial([-times for times in _sums_of(rows[:degree], [rows[degree]])[0]] + [QQ.one])
    own = [least(powers(one)) for one in values]
    for k in range(size * size * len(values) + 1):
        weights = [QQ(k) ** place for place in range(len(values))]
        rows = powers(sum((one.mul_ground(weight) for one, weight in zip(values, weights)), _polynomial([])))
        mine = least(rows)
        if all(one.degree() <= mine.degree() for one in own):
            try:
                made = _sums_of(rows[:mine.degree()], [[QQ.from_sympy(one.nth(power)) for power in range(size)] for one in values])
            except DMNonInvertibleMatrixError:
                continue
            return Points(mine, list(map(_polynomial, made)), own, weights)
    raise Failed("check-failed")


def _sums_of(rows, wanted):
    """How many times each of some independent rows there is in each of those wanted; DMNonInvertibleMatrixError where one is
    no sum of them."""
    made = _made_of(rows, wanted)
    if any(sum((times * row[place] for times, row in zip(its, rows)), QQ.zero) != one[place]
           for its, one in zip(made, wanted) for place in range(len(one))):
        raise DMNonInvertibleMatrixError
    return made


class Work:
    """What the putting together of some equations has left of the most that it may take."""

    def __init__(self):
        self.left = MOST_WORK

    def take(self, one, other):
        self._less((len(one) + len(other)) * (1 + int(one.LC).bit_length() // 64 + int(other.LC).bit_length() // 64))

    def take_factors(self, one):
        """What taking a polynomial into factors may cost, before it is: by how many terms one of its degrees can have, its
        degree twice and the length of its numbers. That is high for most, and not for those that take long."""
        terms = sympy.prod([1 + most for most in one.degrees() if most > 0])
        self._less(int(terms) * (1 + max(map(sum, one))) ** 2 * (1 + max(abs(int(times)).bit_length() for times in one.values())))

    def _less(self, count):
        self.left -= count
        if self.left < 0:
            raise Failed("too-large")


def basis(equations, work=None):
    """Polynomials that are 0 wherever some are, made of them, such that each that is made of them has a first term that
    the first term of one divides; or [1] where that is one."""
    work, ring = work or Work(), equations[0].ring
    order, divides, together = ring.order, ring.monomial_div, ring.monomial_lcm
    every, used, pairs = [], [], []
    waiting = [one.primitive()[1] for one in equations if one]

    def first(place):
        return every[place].LM

    while waiting or pairs:
        if waiting:
            waiting.sort(key=lambda one: order(one.LM), reverse=True)
            made = waiting.pop()
        else:
            pairs.sort(key=lambda pair: order(pair[2]), reverse=True)
            made = _of_two(*(every[place] for place in pairs.pop()[:2]))
        made = reduced(made, [every[place] for place in used], work)
        if not made:
            continue
        if made.is_ground:
            return [ring.one]
        own, place = made.LM, len(every)
        every.append(made)
        # What two make is not looked at where the two with this one between them make the same (R. Gebauer and H. M. Möller,
        # 1988), nor where their first terms share no unknown.
        pairs = [(one, other, both) for one, other, both in pairs if not divides(both, own)
                 or both in (together(first(one), own), together(first(other), own))]
        beside = [(one, together(first(one), own)) for one in used]
        pairs += [(one, place, both) for at, (one, both) in enumerate(beside)
                  if both != ring.monomial_mul(first(one), own)
                  and not any(divides(both, other) and (other != both or its < at) for its, (_, other) in enumerate(beside))]
        used = [one for one in used if not divides(first(one), own)] + [place]
    return [reduced(every[one], [every[other] for other in used if other != one], work) for one in used]


def _of_two(one, other):
    """What two polynomials make that has the first term of neither."""
    ring = one.ring
    both, shared = ring.monomial_lcm(one.LM, other.LM), ring.domain.gcd(one.LC, other.LC)
    return one.mul_term((ring.monomial_div(both, one.LM), other.LC // shared)) \
        - other.mul_term((ring.monomial_div(both, other.LM), one.LC // shared))


def reduced(one, others, work):
    """A polynomial times a number, less multiples of others, with no term that the first term of one of those divides."""
    left, _ = divided(one, others, work)
    return left.primitive()[1] if left else left


def divided(one, others, work):
    """A polynomial times a whole number, less multiples of others, as `reduced` has it, and that number."""
    ring, left, by_all = one.ring, one.ring.zero, 1
    others = sorted(((other.LM, other) for other in others), key=lambda other: ring.order(other[0]))
    while one:
        own = one.LM
        by, other = next(((by, other) for first, other in others for by in [ring.monomial_div(own, first)] if by is not None),
                         (None, None))
        if by is None:
            left[own] = one[own]
            one = one - ring.term_new(own, one[own])
            continue
        work.take(one, other)
        shared = ring.domain.gcd(one[own], other.LC)
        times = other.LC // shared
        one, left = one.mul_ground(times) - other.mul_term((by, one[own] // shared)), left.mul_ground(times)
        by_all *= times
    return left, by_all


def _is_done(found, equations):
    """Whether every two of some polynomials make one that is 0 less multiples of them, and each equation is."""
    work = Work()
    made = [_of_two(one, other) for place, one in enumerate(found) for other in found[:place]]
    return not any(reduced(one, found, work) for one in [*made, *equations] if one)


def _has_an_end(found):
    """Whether a power of each unknown alone is the first term of a polynomial."""
    alone = {place for one in found for place, count in enumerate(one.LM) if count == sum(one.LM)}
    return len(alone) == found[0].ring.ngens


def in_ring(own, ring, place):
    """A polynomial of one unknown as one of several with whole numbers."""
    whole = own.clear_denoms(convert=True)[1]
    return ring.from_dict({tuple(count if at == place else 0 for at in range(ring.ngens)): times
                           for (count,), times in whole.rep.to_dict().items()})


class _Tables:
    """The products left over by some polynomials as what every polynomial is a sum of, and what each of those times each
    unknown is so. too-large where there are more than `most`."""

    def __init__(self, found, most):
        self.ring = found[0].ring
        self.first = {one.LM: one for one in found}
        none = (0,) * self.ring.ngens
        self.left = [none]
        for one in self.left:
            for place in range(len(none)):
                beside = _times(one, place)
                if beside not in self.left and not any(self.ring.monomial_div(beside, first) for first in self.first):
                    self.left.append(beside)
            if len(self.left) > most:
                raise Failed("too-large")
        self.places, self.told = {one: place for place, one in enumerate(self.left)}, {}
        self.one = self._of(none)
        self.by = [[self._of(_times(one, place)) for one in self.left] for place in range(len(none))]
        digits = max(int(part).bit_length() for table in self.by for row in table for one in row
                     for part in (one.numerator, one.denominator))
        if len(self.left) ** 4 * digits ** 2 > MOST_TABLES:
            raise Failed("too-large")

    def _of(self, product):
        """A product as a sum of those left over: how many times each."""
        if product not in self.told:
            found = [QQ.zero] * len(self.left)
            if product in self.places:
                found[self.places[product]] = QQ.one
            elif product in self.first:
                polynomial = self.first[product]
                for other, times in polynomial.items():
                    if other != product:
                        found[self.places[other]] = QQ(-times, polynomial.LC)
            else:
                # It is an unknown times one that is not left over either, and that is a sum of less.
                place = next(place for place, count in enumerate(product) if count and _times(product, place, -1) not in self.places)
                for other, times in zip(self.left, self._of(_times(product, place, -1))):
                    if times:
                        found = [one + times * more for one, more in zip(found, self._of(_times(other, place)))]
            self.told[product] = found
        return self.told[product]

    def _powers(self, table, count):
        """1 and the powers of what `table` says how to multiply by, up to one, a row each."""
        rows = [self.one]
        for _ in range(count):
            row = [QQ.zero] * len(self.left)
            for times, by in zip(rows[-1], table):
                if times:
                    row = [one + times * more if more else one for one, more in zip(row, by)]
            rows.append(row)
        return rows

    def own(self):
        """The least polynomial of each unknown alone."""
        size, found = len(self.left), []
        for table in self.by:
            rows = self._powers(table, size)
            degree = _rank(rows)
            try:
                (last,) = _sums_of(rows[:degree], [rows[degree]])
            except DMNonInvertibleMatrixError:
                raise Failed("check-failed") from None
            found.append(_polynomial([-times for times in last] + [QQ.one]))
        return found

    def told_apart(self, beside):
        """The polynomial of the first u whose powers are independent, each unknown as one in u, and how many times u has
        each."""
        size, count = len(self.left), len(self.by) - beside
        # Of any two solutions no more than count − 1 numbers k have u the same at both.
        for k in range(size * size * count):
            weights = [QQ.zero] * beside + [QQ(k) ** place for place in range(count)]
            table = [[sum((weight * times for weight, times in zip(weights, one) if weight), QQ.zero) for one in zip(*rows)]
                     for rows in zip(*self.by)]
            rows = self._powers(table, size)
            try:
                last, *values = _made_of(rows[:size], [rows[size]] + [table[0] for table in self.by])
            except DMNonInvertibleMatrixError:
                continue
            return _polynomial([-times for times in last] + [QQ.one]), list(map(_polynomial, values)), weights
        raise Failed("check-failed")


def _times(product, place, count=1):
    return tuple(one + count if at == place else one for at, one in enumerate(product))


def _rank(rows):
    """How many of some rows are independent, by what a prime leaves of them: it is no more than there are, and were it
    fewer what is asked of them next would have no answer."""
    whole = DomainMatrix(rows, (len(rows), len(rows[0])), QQ).clear_denoms_rowwise(convert=True)[1]
    return whole.convert_to(sympy.GF(PRIME)).rank()


def _made_of(rows, wanted):
    """How many times each of some rows there is in each of those wanted, which are sums of them."""
    size = len(rows[0])
    table = DomainMatrix(rows, (len(rows), size), QQ).transpose()
    return table.lu_solve(DomainMatrix(wanted, (len(wanted), size), QQ).transpose()).transpose().to_list()


U = sympy.Dummy("u")


def _polynomial(times):
    """The polynomial in u with some numbers, the first times 1."""
    return sympy.Poly.from_list(times[::-1] or [QQ.zero], U, domain=QQ)


def _hold(equations, polynomial, values, weights):
    """check-failed where the roots of a polynomial are not shown each to be another solution."""
    own = sum((one.mul_ground(weight) for one, weight in zip(values, weights)), _polynomial([]))
    if not polynomial.is_sqf or not (own - _polynomial([QQ.zero, QQ.one])).rem(polynomial).is_zero:
        raise Failed("check-failed")
    known = {(0,) * len(values): _polynomial([QQ.one])}

    def of(product):
        if product not in known:
            place = next(place for place, count in enumerate(product) if count)
            known[product] = (of(_times(product, place, -1)) * values[place]).rem(polynomial)
        return known[product]
    for one in equations:
        if not sum((of(product).mul_ground(QQ(times)) for product, times in one.items()), _polynomial([])).is_zero:
            raise Failed("check-failed")
