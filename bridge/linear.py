"""Linear equations in several unknowns by elimination without fractions, over the kinds of number that are in them.

Each coefficient is written as a quotient of two polynomials in its kinds (`Kinds`): the letters, and each number
or function of the letters that is no sum, product or whole power of others, as π, ln 2 and sin a are. The roots of
fractions, and i, are no letters: they are in the field the coefficients of those polynomials are of, so √2·√3 is √6
and 1/(1 + √2) is √2 − 1. The logarithms of fractions, and their roots, are written by numbers with no factor in
common, so ln 6 is ln 2 + ln 3 where one of those is there too, and no number is taken apart into its primes.

- One polynomial that is another as it is multiplied out is that one whatever its letters stand for, so what
  elimination makes is right with the numbers back. That one is not 0 shows nothing of the number: it is asked
  (`Kinds.is_zero`), of the number itself, and nothing is divided by that is not shown not to be 0.
- An entry of a system partly worked is a determinant of the entries of the system it came from, and each step
  divides by the last pivot, which leaves nothing over. So no entry is larger than a determinant, and how many
  terms one may have is worked out before the first step (`Kinds.terms`).
- Where the unknowns that are given by a pivot are x and those left free t, each x is (n − Σ m·t)/d, with one d for
  all: the determinant of the pivots' rows and columns. That holds wherever d is not 0 and what is left over of each
  other row is 0, whatever the pivots on the way were there (`Worked`).
"""

import sympy
from sympy.polys.numberfields import primitive_element

from . import decide, factors
from .sentences import Failed
from .shared import Shared, powers

# The most that elimination is let take: the entries there are, times the steps, times the square of the terms that one
# may have on the way, each counted as many times as the field has dimensions. Ten equations in ten unknowns with √2 and
# π in each number come to half a million and take 1.1 s, those with π and e to 4.8 million and take 1.1 s, and those
# with √2, √3 and π to 2.1 million and take 2.6 s.
MOST_WORK = 8_000_000
# The most dimensions of the field the roots are in, as √2, ∛2 and i have 12 between them. Past it each root is a kind of
# its own, and whether a sum of them is 0 is asked of it as of any number.
MOST_IN_FIELD = 16
# The most binary digits an entry may have on the way, by the size of the determinant it is. An answer of numbers longer
# than what is given (systems.py) comes of fewer.
MOST_BITS = 40_000
# The most that elimination is let take by the length of its numbers: the entries there are, times the steps, times the
# square of the binary digits that a determinant of them may have (`Kinds.length`). A·X − X·B = C, ten by ten, comes to
# 3·10¹¹ with whole numbers of one digit, which takes 6 s, and to 5·10¹² with fractions of them, which takes 12 s and is
# answered. With fractions of two digits it comes to 10¹⁴: worked out, that takes a minute and is too long to read.
MOST_LENGTH = 10 ** 13

SQUARES = ((sympy.cos, 1, sympy.sin), (sympy.cosh, -1, sympy.sinh))


def _is_root(part):
    return part.is_Pow and part.base.is_Rational and part.base > 0 and part.exp.is_Rational


def _is_logarithm(part):
    return isinstance(part, sympy.log) and part.args[0].is_Rational and part.args[0] > 0


def _is_power(part):
    return part.is_Pow or isinstance(part, sympy.exp) or part is sympy.E


class Kinds:
    """The kinds of number in some values, and each value as a quotient of two polynomials in them. `letters` are the names
    whose values are not known."""

    def __init__(self, values, letters):
        self.letters, self._indexes, self._units = sorted(letters, key=str), {}, {}
        self._others, self._has_i = {}, False
        # A power to a decimal is of a few that all of those here are made of, each a kind.
        self._shared = Shared(values)
        parts = sorted({part for value in map(self._shared.put, values) for part in self._looked_at(value)}, key=sympy.default_sort_key)
        roots = [part for part in parts if _is_root(part)]
        self._of_roots = factors.with_none_in_common(number for part in roots for number in factors.parts(part.base))
        self._of_logarithms = factors.with_none_in_common(
            number for part in parts if not _is_root(part) for number in factors.parts(part.args[0]))
        for part in roots:
            for one, count in factors.counts(part.base, self._of_roots).items():
                self._indexes[one] = int(sympy.ilcm(self._indexes.get(one, 1), (part.exp * count).q))
        roots = [sympy.root(one, self._indexes[one]) for one in self._of_roots if self._indexes.get(one, 1) > 1]
        roots += [sympy.I] * self._has_i
        # In a field where that is small, and otherwise each a letter of its own.
        self.dimensions = int(sympy.prod(self._indexes.values())) * (1 + self._has_i)
        self.dimensions = self.dimensions if self.dimensions <= MOST_IN_FIELD else 1
        in_field, beside = (roots, []) if self.dimensions > 1 else ([], roots)
        names = [*self.letters, *map(sympy.log, self._of_logarithms),
                 *(sympy.Pow(base, rest * unit) for (base, rest), unit in self._units.items()), *self._others, *beside]
        self.field = sympy.QQ.algebraic_field(*in_field) if in_field else sympy.QQ
        self.names = list(map(self._shared.back, names))
        # With no letter of any kind there is one that is in no value.
        self.ring, *made = sympy.ring([sympy.Dummy() for _ in names or [0]], self.field)
        self._made = dict(zip(names, made))
        if in_field:
            for root, places in zip(in_field, primitive_element(in_field, ex=True, polys=True)[2]):
                self._made[root] = self.ring.ground_new(self.field(places))
        # (sin u)² + (cos u)² is 1, and (cosh u)² − (sinh u)² is: what is so of two kinds that are there together.
        self._squares = [made ** 2 + times * self._made[other(*one.args)] ** 2 - 1 for one, made in self._made.items()
                         for kind, times, other in SQUARES if isinstance(one, kind) and other(*one.args) in self._made]
        self._told = {}

    def _looked_at(self, value):
        """The roots and the logarithms of fractions in a value. Every other part of it that is no sum, product, whole
        power or fraction is noted."""
        if value.is_Rational or value in self.letters:
            return
        if value.is_Add or value.is_Mul or value.is_Pow and value.exp.is_Integer and value.base is not sympy.E:
            for part in value.args:
                yield from self._looked_at(part)
        elif value is sympy.I:
            self._has_i = True
        elif _is_root(value) or _is_logarithm(value):
            yield value
        elif _is_power(value):
            its = powers(value)
            for base, times, rest in its:
                if len(its) > 1:
                    yield from self._looked_at(sympy.Pow(base, times * rest))
                else:
                    self._units[base, rest] = sympy.Rational(1, sympy.ilcm(self._units.get((base, rest), sympy.S.One).q, times.q))
        else:
            self._others[value] = None

    def quotient(self, value):
        """The two polynomials whose quotient is `value`."""
        return self._quotient(self._shared.put(value))

    def _quotient(self, value):
        one = self.ring.one
        if value.is_Rational:
            return self.ring.ground_new(self.field.from_sympy(value)), one
        if value in self._made:
            return self._made[value], one
        if value.is_Add:
            # Those over one polynomial first, as the entries of an inverse all are over its determinant.
            over, under, by_divisor = self.ring.zero, one, {}
            for first, second in map(self._quotient, value.args):
                by_divisor[second] = by_divisor.get(second, self.ring.zero) + first
            for second, first in by_divisor.items():
                over, under = over * second + first * under, under * second
            return over, under
        if value.is_Mul:
            return self._product(map(self._quotient, value.args))
        if value.is_Pow and value.exp.is_Integer and value.base is not sympy.E:
            return self._to_a_power(self._quotient(value.base), value.exp)
        if _is_logarithm(value):
            counts = factors.counts(value.args[0], self._of_logarithms).items()
            return sum((self._made[sympy.log(part)] * count for part, count in counts), self.ring.zero), one
        if _is_root(value):
            # The root of a power of a number: what is whole comes out, and what is left is a root there is.
            return self._product(self._to_a_power((self._made[sympy.root(part, index)] if index > 1 else self.ring.ground_new(part), one),
                                                  value.exp * count * index)
                                 for part, count in factors.counts(value.base, self._of_roots).items() for index in [self._indexes[part]])
        its = powers(value)
        if len(its) > 1:
            return self._product(self._quotient(sympy.Pow(base, times * rest)) for base, times, rest in its)
        (base, times, rest), = its
        unit = self._units[base, rest]
        return self._to_a_power((self._made[sympy.Pow(base, rest * unit)], one), times / unit)

    def _product(self, quotients):
        over, under = self.ring.one, self.ring.one
        for first, second in quotients:
            over, under = over * first, under * second
        return over, under

    @staticmethod
    def _to_a_power(quotient, count):
        over, under = quotient if count >= 0 else quotient[::-1]
        return over ** int(abs(count)), under ** int(abs(count))

    def value(self, polynomial):
        """The number, or the expression in the letters, that a polynomial stands for."""
        polynomial = polynomial.rem(self._squares) if self._squares else polynomial
        found = [self.field.to_sympy(times) * sympy.Mul(*(one ** count for one, count in zip(self.names, counts)))
                 for counts, times in polynomial.terms()]
        return sympy.expand_mul(sympy.Add(*found))

    def over(self, one, other):
        """The quotient of two polynomials with what divides both taken out, as an expression."""
        if not other.is_ground:
            if self._squares:
                one, other = one.rem(self._squares), other.rem(self._squares)
            shared = one.gcd(other)
            one, other = one.exquo(shared), other.exquo(shared)
        times = self.field.quo(self.field.one, other.LC)
        return self.value(one.mul_ground(times)) / self.value(other.mul_ground(times))

    def is_zero(self, polynomial):
        """Whether what a polynomial stands for is 0, whatever the letters are: True, False where it is not 0 at some
        values of them, and None where neither is shown."""
        if not polynomial or polynomial.is_ground:
            return not polynomial
        if polynomial not in self._told:
            self._told[polynomial] = self._is_zero(polynomial)
        return self._told[polynomial]

    def _is_zero(self, polynomial):
        count = len(self.letters)
        if any(counts[place] and self.names[place].free_symbols for counts in polynomial for place in range(count, len(counts))):
            return decide.is_zero(self.value(polynomial))
        # A polynomial in the letters is 0 whatever they are where each number in it is.
        told = [self._is_number_zero(number) for _, number in self._numbers(polynomial)]
        return False if False in told else None if None in told else True

    def _numbers(self, polynomial):
        """The numbers that what holds a letter is times in a polynomial, each beside that."""
        of_letters = [bool(symbol.free_symbols) for symbol in self.names] or [False]
        numbers = {}
        for counts, times in polynomial.terms():
            own = tuple(count if is_one else 0 for count, is_one in zip(counts, of_letters))
            number = self.ring.term_new(tuple(count - part for count, part in zip(counts, own)), times)
            numbers[own] = numbers.get(own, self.ring.zero) + number
        return [(self.ring.term_new(own, self.field.one), number) for own, number in numbers.items()]

    def _is_number_zero(self, number):
        return False if number.is_ground else decide.is_zero(self.value(number))

    def told(self, polynomial):
        """A polynomial without what is times a number that is 0 and does not look it, as sin 2 − 2·sin 1·cos 1 is: what
        is left of it has the degree it seems to have. Failed where one is not told from 0."""
        found = self.ring.zero
        for beside, number in self._numbers(polynomial):
            is_zero = self._is_number_zero(number)
            if is_zero is None:
                raise Failed("could-not-do-this")
            found += beside * number if not is_zero else self.ring.zero
        return found

    def is_number(self, polynomial):
        """Whether no letter is in what a polynomial stands for."""
        return not any(count and symbol.free_symbols for counts in polynomial for count, symbol in zip(counts, self.names))

    def terms(self, rows):
        """The most terms a determinant of entries of `rows` may have, the last column of each being what its equation is
        equal to: by the degree of each kind in it, and of all together, which is at most what the rows, or the columns,
        have between them. A kind in the last column alone is there once at most."""
        columns, size = list(zip(*rows)), min(len(rows), len(rows[0]))

        def degree(places):
            def of(line):
                return max((sum(counts[place] for place in places) for entry in line for counts in entry), default=0)
            return min(sum(sorted(map(of, lines), reverse=True)[:size]) for lines in (rows, columns))

        used = [place for place in range(len(self.names)) if degree([place])]
        of_unknowns = [counts for column in columns[:-1] for entry in column for counts in entry]
        inside = [place for place in used if any(counts[place] for counts in of_unknowns)]
        beside = {tuple(counts[place] for place in used if place not in inside) for entry in columns[-1] for counts in entry}
        by_kind = sympy.prod([1 + degree([place]) for place in inside])
        by_all = sympy.binomial(degree(inside) + len(inside), len(inside))
        by_product = 1
        for count in sorted((len({counts for entry in column for counts in entry}) for column in columns), reverse=True)[:size]:
            by_product *= max(count, 1)
        return min(min(by_kind, by_all) * max(len(beside), 1), by_product) * self.dimensions

    @staticmethod
    def length(rows):
        """About the most binary digits a number in a determinant of entries of `rows` may have. Each row, or each column,
        gives it those of its longest number over what all of its numbers can be put over, and those of that."""
        def of(line):
            parts = [part for entry in line for number in entry.itercoeffs()
                     for part in (number.to_list() if hasattr(number, "to_list") else [number])]
            under = int(sympy.ilcm(1, 1, *(int(part.denominator) for part in parts))).bit_length()
            over = max((int(part.numerator).bit_length() - int(part.denominator).bit_length() for part in parts), default=0)
            return 2 * under + over

        size = min(len(rows), len(rows[0]))
        return min(sum(sorted(map(of, lines), reverse=True)[:size]) for lines in (rows, list(zip(*rows))))

    @staticmethod
    def bits(entry):
        """The binary digits of the largest number in a polynomial."""
        def of(number):
            return max((int(part.numerator).bit_length() + int(part.denominator).bit_length()
                        for part in (number.to_list() if hasattr(number, "to_list") else [number])), default=0)
        return max(map(of, entry.itercoeffs()), default=0)


class Worked:
    """A system worked by elimination: `rows` are polynomials, those of each row the coefficients of the unknowns and then
    what their sum is equal to, and `order` is what the unknowns are called. They are given by a pivot in the order they
    stand in, but one that is given by dividing by a number goes before one given by dividing by what has a letter in it.

    - `pivots`, the unknown and the row of each pivot; `free`, the unknowns with none;
    - `divisor`, the determinant of the pivots, 1 where there is none;
    - `left`, what is left over of the rows with no pivot, but for what is 0: there is a solution only where each is."""

    def __init__(self, kinds, rows, order):
        self.kinds, self.rows, self.order = kinds, [list(row) for row in rows], order
        size, most = min(len(rows), len(rows[0])), max(kinds.bits(entry) for row in rows for entry in row)
        steps = len(rows) * len(rows[0]) * size
        if (steps * kinds.terms(rows) ** 2 > MOST_WORK or size * most > MOST_BITS
                or steps * kinds.length(rows) ** 2 > MOST_LENGTH):
            raise Failed("too-large")
        self.pivots, self.divisor, waiting = [], kinds.ring.one, list(range(len(order)))
        while waiting and len(self.pivots) < len(rows):
            pivot = self._pivot(waiting)
            if pivot is None:
                break
            waiting.remove(pivot[0])
            self._step(*pivot)
        self.free = [column for column in range(len(order)) if column not in dict(self.pivots)]
        used = {row for _, row in self.pivots}
        told = [(row[-1], kinds.is_zero(row[-1])) for place, row in enumerate(self.rows) if place not in used]
        if any(is_zero is None for _, is_zero in told):
            raise Failed("could-not-do-this")
        self.left = [entry for entry, is_zero in told if not is_zero]
        self._hold(rows)

    def _pivot(self, waiting):
        """The column and the row of the next pivot: the first column that has a number in it that is not 0, or where none
        has the first with what is not 0 whatever the letters are; and in it the shortest. None where there is none."""
        used, found = {row for _, row in self.pivots}, None
        for column in waiting:
            told = [(self.kinds.is_zero(self.rows[row][column]), not self.kinds.is_number(self.rows[row][column]),
                     len(self.rows[row][column]), row) for row in range(len(self.rows)) if row not in used]
            shown = [each[1:] for each in told if each[0] is False]
            if not shown and any(each[0] is None for each in told):
                raise Failed("could-not-do-this")
            if shown and not min(shown)[0]:
                return column, min(shown)[-1]
            found = found or shown and (column, min(shown)[-1])
        return found or None

    def _step(self, column, row):
        pivot, last = self.rows[row][column], self.divisor
        for place, other in enumerate(self.rows):
            if place != row:
                times = other[column]
                self.rows[place] = [(pivot * entry - times * beside).exquo(last) if times else (pivot * entry).exquo(last)
                                    for entry, beside in zip(other, self.rows[row])]
        self.pivots.append((column, row))
        self.divisor = pivot

    def _hold(self, rows):
        """Puts what each unknown is into the rows as they were: each unknown left free, and the number beside them, is to
        leave 0 of a row, but for what is left over."""
        if self.left:
            return
        for row in rows:
            for column in [*self.free, -1]:
                found = row[column] * self.divisor - sum(
                    (row[own] * self.rows[place][column] for own, place in self.pivots), self.kinds.ring.zero)
                if not self.kinds.is_zero(found):
                    raise Failed("check-failed")
