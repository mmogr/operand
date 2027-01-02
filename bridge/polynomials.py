"""Polynomial equations in several unknowns, solved together: every solution, those that are not real among them, or a
word that says why not.

Each equation is read as typed (`_Reader`), as polynomials whose coefficients are fractions; a decimal is the fraction it
is. What is divided by is kept, though it cancel, as x in x²/x: with w one more unknown, w times all that is divided by is
1, so none of it is 0 at a solution. An equation with a letter in it, with a coefficient that is no fraction, or with an
unknown in a function, is said not to be solved.

How many solutions there are is counted first (`ideals.points`), which gives them as the roots of one polynomial in a
number u, and each unknown as a polynomial X in u. So a solution comes of one root, and no value of one unknown is ever
put beside one of another:

- that polynomial is taken as its factors, and each root u of one is held in a disc that holds no other (isolate.py);
- X at each number of that disc is in a disc too (`_at`). What the unknown is there is a root of the unknown's own
  polynomial, and those are held in discs as well: it is the one whose disc meets that of X. Where more than one does,
  all is done again with twice the digits.

Each is written as a root of a polynomial in one unknown is (roots.py): all of them exactly, or where one has no writing
short enough to read that is shown to be the root, each as a decimal of as many digits as tell the solutions apart, but
for those that are fractions.
The real solutions are first, by the first unknown and then by the next, and the others after them.

Where they have no end, endless.py finds them as families, and `_Families` writes those: an unknown that is any number as
a number left free, the numbers in a family as those above, and what is not to be 0 beside it. A sentence says that there
is no end of them where it finds none.
"""

import sympy
from sympy.polys.orderings import grevlex
from sympy.polys.rings import ring

from . import cases, coding, decimals, endless, ideals, isolate, lengths, roots, write
from .sentences import Failed

# The most unknowns there are, and the most solutions, by how many unknowns there are.
MOST_UNKNOWNS, MOST_SOLUTIONS = 4, {1: 25, 2: 25, 3: 18, 4: 18}
# The most that the highest degrees of as many equations as there are unknowns come to, multiplied: there are no more
# solutions than that where there is an end of them, each counted as often as it is one. And the highest degree, the most
# terms and the most binary digits in a number, of an equation multiplied out.
MOST_DEGREES, MOST_DEGREE, MOST_TERMS, MOST_BITS = 300, 100, 400, 2_000
# The digits a decimal has, as one of an equation in one unknown, and the most it has where fewer do not tell two apart.
DIGITS, MOST_DIGITS = roots.DIGITS, 480
# The most marks a value is drawn with where it is given exactly.
MOST_MARKS = 40
# The same of what an unknown is where others are left free, and of what is said not to be 0.
MOST_IN_A_FAMILY = 100
NO_END = "no-end-of-solutions"


def solve(rows, names, number, checks, structure):
    """The solutions of some rows for `names`, as cases.of_several takes them, whether they are all there are and how they
    were checked; or Failed. `number` works out a part with no unknown in it, and `structure` writes a value with others."""
    letters = [name for row in rows for name in cases.free_names(row) if name not in names]
    if letters or any(not isinstance(row, list) or row[0] != "eq" for row in rows):
        raise Failed("cannot-solve")
    reader = _Reader(names, number)
    equations, beside = reader.equations(rows)
    if len(names) > MOST_UNKNOWNS:
        raise Failed("too-large")
    try:
        found = ideals.points(equations, MOST_SOLUTIONS[len(names)], beside)
    except Failed as failed:
        if failed.key != NO_END:
            raise
        return _Families(reader, names, checks, structure).cases()
    if found is None:
        return [((), "no-solution")], True, "symbolically"
    written, is_exact = _Solutions(found, beside, checks).written()
    solved = [_solved(names, values) for values in written]
    answer = ["list", *solved] if len(solved) > 1 else solved[0]
    # That each solves the equations is shown in fractions. An integral of numbers in them may have been shown at points.
    checks.passed.append("symbolically" if is_exact else "numerically")
    return [((), answer)], True, checks.how()


def _solved(names, values):
    found = [["eq", name, value] for name, value in zip(names, values)]
    return ["system", *found] if len(found) > 1 else found[0]


class _Reader:
    """Reads equations as polynomials in the unknowns with fractions for coefficients: each part as one of those and what it
    is divided by, a dictionary of polynomials and how many times each."""

    def __init__(self, names, number):
        # The first letter is what is 1 over all that is divided by.
        self.ring, _, *own = ring([sympy.Dummy() for _ in [None, *names]], sympy.QQ, grevlex)
        self.own, self.number, self.under = dict(zip(names, own)), number, {}

    def equations(self, rows):
        """The equations as polynomials with whole numbers that are each to be 0, and how many letters there are before
        the unknowns."""
        found = self.read = []
        for _, left, right in rows:
            over, _ = self._sum([self._read(left), self._negative(self._read(right))])
            found.append(over)
        degrees = sorted((max(map(sum, one)) for one in found if one), reverse=True)[:len(self.own)]
        if int(sympy.prod(degrees)) > MOST_DEGREES:
            raise Failed("too-large")
        under = self.ring.one
        for one in self.under:
            under = self._held(under * one)
        if under != 1:
            return [_whole(one) for one in [*found, self.ring.gens[0] * under - 1]], 1
        # With nothing divided by there is no such letter.
        only = self.ring.drop(0)
        return [_whole(only.from_dict({powers[1:]: times for powers, times in one.items()})) for one in found], 0

    def _read(self, part):
        if isinstance(part, coding.Name) and part in self.own:
            return self.own[part], {}
        if not self._has_an_unknown(part):
            return self.ring.ground_new(self._fraction(part)), {}
        head, *parts = part if isinstance(part, list) else [None]
        if head == "add":
            return self._sum(map(self._read, parts))
        if head == "mul":
            # √2·x·√2 is 2x.
            numbers = [one for one in parts if not self._has_an_unknown(one)]
            alone = [self._read(["mul", *numbers] if len(numbers) > 1 else numbers[0])] if numbers else []
            return self._product(alone + [self._read(one) for one in parts if self._has_an_unknown(one)])
        if head == "div":
            return self._product([self._read(parts[0]), self._over(self._read(parts[1]))])
        if head == "pow" and not self._has_an_unknown(parts[1]):
            power = self._fraction(parts[1])
            if power.denominator == 1:
                return self._to_a_power(self._read(parts[0]), int(power))
        raise Failed("cannot-solve")

    def _has_an_unknown(self, part):
        return any(name in self.own for name in cases.free_names(part))

    def _fraction(self, part):
        found = self.number(part)
        found = found if found.is_Rational else sympy.expand(found)
        if not found.is_Rational:
            raise Failed("cannot-solve")
        return sympy.QQ(int(found.p), int(found.q))

    def _held(self, one):
        """A polynomial, or too-large where it is one of more than is taken."""
        if len(one) > MOST_TERMS or one and max(map(sum, one)) > MOST_DEGREE or any(
                int(times.numerator).bit_length() + int(times.denominator).bit_length() > MOST_BITS for times in one.values()):
            raise Failed("too-large")
        return one

    def _sum(self, those):
        """The sum, over as little as each of them is over."""
        those, under = list(those), {}
        for _, own in those:
            for one, count in own.items():
                under[one] = max(under.get(one, 0), count)
        found = self.ring.zero
        for over, own in those:
            for one, count in under.items():
                for _ in range(count - own.get(one, 0)):
                    over = self._held(over * one)
            found += over
        return self._held(found), under

    def _product(self, those):
        found, under = self.ring.one, {}
        for over, own in those:
            found = self._held(found * over)
            for one, count in own.items():
                under[one] = under.get(one, 0) + count
        return found, under

    @staticmethod
    def _negative(part):
        return -part[0], part[1]

    def _over(self, part):
        """1 over a part, which is noted as not to be 0."""
        over, under = part
        if not over:
            raise Failed("not-defined")
        found = self.ring.one
        for one, count in under.items():
            for _ in range(count):
                found = self._held(found * one)
        times, over = over.LC, over.monic()
        if over != 1:
            self.under[over] = None
        return found.mul_ground(1 / times), {over: 1} if over != 1 else {}

    def _to_a_power(self, part, count):
        if abs(count) > MOST_DEGREE:
            raise Failed("too-large")
        return self._product([part if count >= 0 else self._over(part)] * abs(count))


def _whole(one):
    return one.clear_denoms()[1].set_ring(one.ring.clone(domain=sympy.ZZ)) if one else one.set_ring(one.ring.clone(domain=sympy.ZZ))


class _Families:
    """The solutions where there is no end of them, as endless.py finds them, or the sentence where it does not."""

    def __init__(self, reader, names, checks, structure):
        self.reader, self.names, self.checks, self.structure, self.is_exact = reader, names, checks, structure, True

    def cases(self):
        only = self.reader.ring.drop(0)
        equations, typed = ([only.from_dict({product[1:]: times for product, times in one.items()}) for one in those if one]
                            for those in (self.reader.read, self.reader.under))
        try:
            worked, found = endless.families(equations or [only.zero], typed)
            solved = self._in_order([one for place, is_of_another in found for one in self._of(worked, place)
                                     if one[0] or not is_of_another])
        except endless.Unfinished:
            raise Failed(NO_END) from None
        except Failed as failed:
            # That there is no end of them has been shown, and is what is said of one too large.
            raise Failed("check-failed" if failed.key == "check-failed" else NO_END) from None
        if not solved:
            raise Failed("check-failed")
        if len(solved) > endless.MOST_FAMILIES:
            raise Failed(NO_END)
        self.checks.passed.append("symbolically" if self.is_exact else "numerically")
        return [((), ["list", *solved] if len(solved) > 1 else solved[0])], True, self.checks.how()

    def _in_order(self, found):
        """The real ones first, and those with fewer unknowns left free before those with more."""
        kept = {}
        for is_real, free, order, written in sorted(found, key=lambda one: (not one[0], *one[1:3])):
            kept.setdefault(repr(written), written)
        return list(kept.values())

    def _of(self, worked, place):
        """The families a place is, one for each value of the numbers in it: whether it is real, how many unknowns are
        free, what it is put in its order by, and as it is written."""
        inside = sorted({at for one in place.equations for product in one for at, count in enumerate(product) if count})
        values = worked.values(place, inside) if inside else None
        if values and values.polynomial.degree() > endless.MOST_FAMILIES:
            raise endless.Unfinished
        field = _Field(values, inside)
        size = len(self.names)
        given = {at: field.quotient(*place.given[at]) if at in place.given
                 else field.quotient(worked.ring.gens[at], worked.ring.one) for at in range(endless.ROOT + 1, size + 1)}
        count, free = len(field.asked), [at for at in given if at not in place.given and at not in inside]
        # Of numbers in a field each begins with a whole number, as what is divided by does.
        asked = [field.quotient(one, one if values else worked.ring.one)[1 if values else 0] for one in worked.asked(place)
                 if any(product[at] for product in one for at in free)]
        for numbers, is_real in self._numbers(field, count):
            letters = dict(zip(free, (sympy.Symbol(one) for one in "abcdefgh" if one not in self.names)))
            unknowns = [field.written(given[at], numbers, letters) for at in given]
            sides = [self._asked(field.written((one, None), numbers, letters)) for one in asked]
            if any((lengths.of(value) or (0, MOST_IN_A_FAMILY + 1))[1] > MOST_IN_A_FAMILY
                   for value in [*unknowns, *(side for both in sides for side in both)]):
                raise Failed("too-large")
            named = {}
            solved = [["eq", name, self._named(self.structure(value), named)] for name, value in zip(self.names, unknowns)]
            held = [["ne", *(self._named(self.structure(side), named) for side in both)] for both in sides]
            order = [(0, *decimals.decimal(value, DIGITS).as_real_imag()) if not value.free_symbols else (1, str(value)) for value in unknowns]
            yield is_real, len(free), order, cases.where(["system", *solved] if len(solved) > 1 else solved[0], held)

    def _numbers(self, field, count):
        """The numbers a field has been asked for, at each root there is, and whether the first `count` are real."""
        if not field.asked:
            return [({}, True)]
        found = _Solutions(ideals.of_numbers(field.polynomial, list(field.asked)), 0, self.checks)
        numbers, is_exact = found.numbers()
        self.is_exact = self.is_exact and is_exact
        return [(dict(zip(field.asked, those)), is_real) for those, is_real in zip(numbers, found.are_real(count))]

    def _named(self, part, named):
        """A structure with a number left free in the place of each letter, counted in the order they are first there."""
        if isinstance(part, coding.Name):
            return list(named.setdefault(part, ["free", len(named) + 1]))
        return [part[0]] + [self._named(item, named) for item in part[1:]] \
            if isinstance(part, list) and part[0] not in ("constant", "decimal") else part

    @staticmethod
    def _asked(value):
        """The two sides of what says that a value is not 0: t is not 2, and t² − s is not 0."""
        number, rest = sympy.expand(value).as_independent(*value.free_symbols, as_Add=True)
        if rest.is_Add:
            return value, sympy.S.Zero
        times, rest = rest.as_independent(*value.free_symbols, as_Add=False)
        return rest, sympy.expand(-number / times)


class _Field:
    """The numbers in a family: fractions, or polynomials in a root of one polynomial with no factors. `asked` are those that
    are no fractions."""

    def __init__(self, values, inside):
        self.polynomial = values and values.polynomial
        self.inside, self.values, self.asked = inside, values.values if values else [], {}

    def quotient(self, over, under):
        """A quotient of polynomials in the unknowns, each as a dictionary of what each product of the free ones is times,
        with whole numbers in lowest terms."""
        over, under = self._parted(over), self._parted(under)
        first = under[max(under, key=lambda product: (sum(count for _, count in product), product))]
        by = first.invert(self.polynomial) if self.polynomial else 1 / first
        over, under = ({product: (times * by).rem(self.polynomial) if self.polynomial else times * by for product, times in one.items()}
                       for one in (over, under))
        # With whole numbers again, and none that both are times, where what is divided by is no number.
        whole = sympy.ilcm(1, *(part.q for one in (over, under) for times in one.values()
                                for part in (times.all_coeffs() if self.polynomial else [times]))) if any(under) else 1
        over, under = ({product: times * whole for product, times in one.items()} for one in (over, under))
        for one in (over, under):
            for times in one.values():
                if self.polynomial and times.degree() > 0:
                    self.asked[times] = None
        return over, under

    def _parted(self, one):
        found = {}
        for product, times in one.items():
            rest = tuple((at, count) for at, count in enumerate(product) if count and at not in self.inside)
            times = sympy.Rational(int(times))
            if self.polynomial:
                times = sympy.Poly(times, self.polynomial.gen, domain=sympy.QQ)
                for at, value in zip(self.inside, self.values):
                    times = (times * value ** product[at]).rem(self.polynomial)
            found[rest] = found.get(rest, 0) + times
        return {product: times for product, times in found.items() if times != 0} or {(): found[max(found)] if found else sympy.S.Zero}

    def written(self, quotient, numbers, letters):
        def of(one):
            return sympy.Add(*((numbers[times] if times in numbers else times.as_expr()) * sympy.Mul(
                *(letters[at] ** count for at, count in product)) for product, times in one.items()))
        over, under = quotient
        return of(over) if under is None else of(over) / of(under)


class _Solutions:
    """The solutions as they are given. `own` is for each unknown the roots of its own polynomial, as isolate.placed has
    them, and `places` for each solution which of those each unknown is."""

    def __init__(self, found, beside, checks):
        self.polynomials, self.checks = found.own[beside:], checks
        parts = [(factor, [one.rem(factor) for one in found.values[beside:]]) for factor, _ in found.polynomial.factor_list()[1]]
        digits, self.places = DIGITS, []
        while not self.places or not self._are_apart():
            if digits > MOST_DIGITS:
                raise Failed("could-not-do-this")
            self.own = [isolate.placed(one, digits) for one in self.polynomials]
            self.places = [place for part in parts for place in self._places(*part, digits)]
            digits *= 2
        if len(set(self.places)) != found.polynomial.degree():
            raise Failed("check-failed")
        self.places.sort(key=self._order)

    def _places(self, factor, values, digits):
        """Which root of its own polynomial each unknown is, at each root of a factor. Where that is not told the
        numbers near those are worked out to twice the digits."""
        whole = max((abs(times.p) // times.q for one in values for times in one.all_coeffs()), default=0)
        digits = 2 * digits + len(str(whole)) if factor.degree() > 1 else digits
        # Where u is an unknown, the numbers near its roots are known.
        near = [at for *_, (one, at), _ in self.own[0] if one == factor]
        while True:
            scale = 4 * digits + int(whole).bit_length()
            own = [[_disc(at, radius, scale) for *_, (_, at), radius in those] for those in self.own]
            found, discs = [], isolate.discs(factor, digits, near)
            for at, radius in discs:
                there = _disc(at, radius, scale)
                met = [[place for place, one in enumerate(those) if _meet(one, value)]
                       for those, value in zip(own, (_at(one, there, scale) for one in values))]
                if not all(met):
                    raise Failed("check-failed")
                found.append(tuple(those[0] for those in met) if all(len(those) == 1 for those in met) else None)
            if None not in found:
                return found
            near, digits = [at for at, _ in discs], 2 * digits

    def _are_apart(self):
        """Whether no two solutions have one decimal for each unknown."""
        return len({tuple(those[place][1] for those, place in zip(self.own, one)) for one in self.places}) == len(self.places)

    def _order(self, places):
        parts = [those[place][1].as_real_imag() for those, place in zip(self.own, places)]
        return any(imaginary != 0 for _, imaginary in parts), parts

    def written(self):
        """What each unknown is at each solution, written, and whether all of them are exact."""
        found, is_exact = self.numbers()
        return [[write.write(value, True) for value in one] for one in found], is_exact

    def are_real(self, count):
        """Of each solution, whether the first `count` unknowns are real."""
        return [not self._order(places[:count])[0] for places in self.places]

    def numbers(self):
        """What each unknown is at each solution, and whether all of them are exact."""
        used = [sorted({one[column] for one in self.places}) for column in range(len(self.own))]
        exact = [self._exact(column, those) for column, those in enumerate(used)]
        if None in exact:
            exact = [{place: self._decimal(column, place) for place in those} for column, those in enumerate(used)]
            return self._each(exact), False
        return self._each(exact), True

    def _each(self, written):
        return [[those[place] for those, place in zip(written, one)] for one in self.places]

    def _decimal(self, column, place):
        root, decimal, _, shown, _ = self.own[column][place]
        if root is not None and _is_short(root):
            return root
        return self.checks.decimal_of_a_root(self.polynomials[column], shown, decimal)

    def _exact(self, column, places):
        """The roots at some places, each written exactly, or None where one is not, or is long."""
        found, own = {}, self.own[column]
        for factor in {own[place][3][0] for place in places}:
            those = [place for place, one in enumerate(own) if one[3][0] == factor]
            if own[those[0]][0] is not None:
                found.update((place, own[place][0]) for place in those)
                continue
            listed = roots.written(factor.as_expr(), factor.gen)
            if listed is None or not all(map(_is_short, listed)):
                return None
            for root in listed:
                near = [place for place in those if _is_near(root, own[place])]
                if len(near) != 1 or near[0] in found or not self._is_shown(factor, root):
                    return None
                found[near[0]] = root
        return {place: found[place] for place in places} if all(map(_is_short, (found[place] for place in places))) else None

    def _is_shown(self, factor, root):
        """Whether a writing is shown to be a root, and not at points alone: where it is not, its decimal is."""
        try:
            self.checks.root(factor.as_expr(), factor.gen, root)
        except Failed:
            return False
        return self.checks.passed[-1] == "symbolically"


def _is_short(root):
    return (lengths.of(root) or (0, MOST_MARKS + 1))[1] <= MOST_MARKS


def _is_near(root, own):
    """Whether what a root comes to is in a disc, or is out of it by no more than its last digits."""
    at = [sympy.Rational(sympy.sstr(part, full_prec=True)) for part in decimals.decimal(root, DIGITS).as_real_imag()]
    *_, (_, near), radius = own
    off = sum((abs(one - other) for one, other in zip(at, near)), sympy.S.Zero)
    return off <= 2 * radius + sum(map(abs, at)) / 10 ** (decimals.FEWEST - 1)


# A disc is its centre's two parts and its radius, each a whole number over 2 to the power `scale`.

def _disc(near, radius, scale):
    real, imaginary = (int(part.p) * 2 ** scale // int(part.q) for part in near)
    return real, imaginary, int(radius.p) * 2 ** scale // int(radius.q) + 3


def _at(polynomial, disc, scale):
    """A disc that holds what a polynomial is at each number of a disc."""
    own, other, radius = disc
    size = abs(own) + abs(other)
    real, imaginary, wide = 0, 0, 0
    for times in polynomial.all_coeffs():
        wide = ((abs(real) + abs(imaginary)) * radius + size * wide + wide * radius >> scale) + 4
        real, imaginary = real * own - imaginary * other >> scale, real * other + imaginary * own >> scale
        real += int(times.p) * 2 ** scale // int(times.q)
    return real, imaginary, wide


def _meet(one, other):
    return (one[0] - other[0]) ** 2 + (one[1] - other[1]) ** 2 <= (one[2] + other[2]) ** 2
