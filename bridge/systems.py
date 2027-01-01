"""Equations in several unknowns, solved together where they are linear in them: every case, or a word that some are
left out.

Each equation is read as typed (`_Reader`): a polynomial in the unknowns whose coefficients are numbers, or have other
names in them, which are letters and stand for real numbers. One that is not of the first degree in the unknowns
together is said not to be solved, and so is one that divides by an unknown, or has one in a function.

How many solutions there are is told by the rank (`linear.Worked`), and never by a list. Let d be the determinant of
the pivots, and r what is left of an equation with no pivot.

- Where an r is not 0 there is no solution, as no value of the letters makes the rank of the equations greater than
  it is in general.
- Where each r is 0 and d is not, each unknown with a pivot is what `linear.Worked` has for it, and each other is any
  number, the numbers left free of the answer. Where all are any number, that is said by a sentence.
- Where a letter decides which, both are worked out (`Cases`). A case in which an expression is 0 is one in which a
  letter is given by the others, or by a number: that is put into the equations as they were read, which are worked
  again. So nothing found where d is not 0 is used where it is.

What is not to be 0 is said, a factor at a time, and what never is, as a² + 1, is not. An equation has no value where
something typed in it divides by 0, or has the logarithm of 0, and that case is said to have none. Cases with one answer
that hold together where one thing need not be asked are one case. No two cases hold at once. Where an integral, a sum, a
product, a limit or a derivative has a letter in it that it does not run over (asked.py) no case turns on that letter, and
the answer says that others are not given.

A case is left out, and the answer says that others are not given, where no letter is given by the others, as in
sin a = 0; where nothing shows whether a number in it is 0; and past MOST_WORKED, or what an answer may hold. Where
that is so of the equations as they were asked there is no answer at all.
"""

import sympy

from . import asked, build, cases, coding, decide, lengths, linear, nested, roots, rows, shared, templates, write
from .sentences import Failed

# The most unknowns that hang together, each in an equation with another. Equations that share none are worked apart.
MOST_UNKNOWNS = 10
# How many times the equations are worked, once for each case that a letter is put into. Two in two unknowns with six
# letters are worked 24 times, in 0.2 s. Three in three with twelve have more cases than an answer may hold.
MOST_WORKED = 40
# The most terms of an equation multiplied out as it is read, and the marks one value of an answer is drawn with at most.
MOST_READ, MOST_MARKS = 400, 1_000
# The most marks of what is said of a letter in a case where one is given. One of the cases of ten equations is
# a = (√520944337 − 25055)/2856 with c given by b in 150 marks, which is no answer to read.
MOST_SAID = 60
# The most operations a number is written with that is put in the place of a letter.
MOST_OPERATIONS = 12
# The most terms, times the letters and functions of them, of what is taken apart into factors. The determinant of nine
# letters has 54, and that of four equations with ten functions of two letters in them 240, which took 4 s.
MOST_FACTORED = 150
# The most quotients by letters that are made one: 1/(1 + a) + 1/(2 + a) + ... with 30 has no answer short enough to write,
# and with 100 took 20 s to be found so.
MOST_QUOTIENTS = 30
RELATIONS = ("eq", "ne", "lt", "gt", "le", "ge")
NO_SOLUTION, EVERY_NUMBER, NOT_DEFINED = "no-solution", "every-number", "not-defined"


def solve(expression, names, checks):
    """The cases of an equation, or of a system of them, for `names`, as cases.of_several takes them, whether they are all
    there are and how they were checked; or Failed."""
    reader = _Reader(names, checks)
    is_system = isinstance(expression, list) and expression[0] == "system"
    try:
        lines = [reader.equation(line) for line in (expression[1:] if is_system else [expression])]
    except Failed as failed:
        if failed.key != NOT_DEFINED:
            raise
        # A number typed has no value, whatever the letters are.
        return [((), NOT_DEFINED)], True, "symbolically"
    taken = {str(name) for name in cases.free_names(expression)}
    found = Cases(lines, reader, names, taken)
    found.work(Place())
    if found.is_past:
        # Some cases of many are no answer to read: those alone in which a letter is given by a number and no other.
        found = Cases(lines, reader, names, taken, is_plain=True)
        found.work(Place())
    written = _joined(found)
    # What is worked out here is exact. An integral of numbers in it may have been shown at points alone.
    checked = checks.how() if checks.passed else "symbolically"
    return *_written(written, found), checked


class _Reader:
    """Reads equations as polynomials in the unknowns: a dictionary of what each product of them is times, by the places
    of the unknowns in it."""

    def __init__(self, names, checks):
        self.places, self.checks = {name: place for place, name in enumerate(names)}, checks
        # What is not to be 0, each once, with whether it is sure that an equation has no value where it is (asked.py), and
        # the unknowns that stand alone on a side.
        self.needs, self.alone = {}, []
        # The letters in an integral, a sum, a product, a limit or a derivative that it does not run over.
        self.open = set()

    def equation(self, line):
        """The coefficient of each unknown, and what their sum is equal to."""
        if not isinstance(line, list) or line[0] not in RELATIONS:
            raise Failed("arguments-do-not-fit")
        if line[0] != "eq":
            raise Failed("cannot-solve")
        self.alone += [self.places[side] for side in line[1:] if isinstance(side, coding.Name) and side in self.places]
        left, right = map(self._read, line[1:])
        found = self._sum([left, self._product([{(): sympy.S.NegativeOne}, right])])
        for places, times in found.items():
            if len(places) > 1 and decide.is_zero(sympy.expand(times)) is not True:
                raise Failed("cannot-solve")
        return [found.get((place,), sympy.S.Zero) for place in range(len(self.places))] + [-found.get((), sympy.S.Zero)]

    def _read(self, part):
        if part in self.places if isinstance(part, coding.Name) else False:
            return {(self.places[part],): sympy.S.One}
        if not isinstance(part, list) or not any(name in self.places for name in cases.free_names(part)):
            return {(): self._number(part)}
        head, parts = part[0], part[1:]
        if head == "add":
            return self._sum(map(self._read, parts))
        if head == "mul":
            return self._product(map(self._read, parts))
        if head == "div" and self._has_none(parts[1]):
            return self._product([self._read(parts[0]), {(): self._number(["div", 1, parts[1]])}])
        if head == "degrees":
            return self._product([self._read(parts[0]), {(): self._number([head, 1])}])
        if head == "pow" and isinstance(parts[1], int) and 0 < parts[1] <= MOST_READ:
            return self._product([self._read(parts[0])] * parts[1])
        raise Failed("cannot-solve")

    def _has_none(self, part):
        return not any(name in self.places for name in cases.free_names(part))

    def _sum(self, those):
        found = {}
        for one in those:
            for places, times in one.items():
                found[places] = found.get(places, sympy.S.Zero) + times
        return found

    def _product(self, those):
        found = {(): sympy.S.One}
        for one in those:
            made = {}
            for places, times in found.items():
                for others, beside in one.items():
                    both = tuple(sorted(places + others))
                    made[both] = made.get(both, sympy.S.Zero) + times * beside
            if len(made) > MOST_READ:
                raise Failed("cannot-solve")
            found = made
        return found

    def _number(self, part):
        """A part with no unknown in it, worked out as the app reads it, once what it needs to have a value is noted."""
        those, before = asked.open_in(part), len(self.checks.asked)
        self.open.update(sympy.Symbol(str(name)) for one in those for name in cases.free_names(one))
        for one in those:
            for value in asked.of_the_open(one, self.checks):
                self._need(value, False)
        # An open one that comes to a number is not one typed: what is typed about it is asked with it in its place.
        placed = part if those else templates.placed(part, self.checks)
        value = templates.settle(build.build(placed), self.checks)
        if not isinstance(value, sympy.Expr) or isinstance(value, sympy.MatrixExpr) \
                or value.has(*build.TEMPLATES, *decide.NO_VALUE, sympy.Piecewise):
            raise Failed("cannot-solve")
        for one, is_sure in [*asked.of(build.as_typed(placed)), *(asked.of(value) if those else ())]:
            self._need(one, is_sure and not those)
        for one in self.checks.asked[before:]:
            if one.relation != decide.NE:
                raise Failed("cannot-solve")
            self._need(one.value - one.bound, False)
        # √(3 + 2√2) is 1 + √2, which is in one field with √2.
        return nested.plain(value) if decide.is_short(value) and _has_square_roots_alone(value) else value

    def _need(self, value, is_sure):
        """Notes what is not to be 0. A number typed to be divided by is asked now, and so is what is 0 whatever the letters
        are."""
        value = templates.settle(value, self.checks)
        with sympy.evaluate(True):
            value = build.as_read(value.doit())
        is_zero = decide.is_zero(value)
        if is_zero is not False:
            raise Failed("not-defined" if is_zero and is_sure else "could-not-do-this")
        if value.free_symbols:
            self.needs[value] = self.needs.get(value, False) or is_sure


class _Never(Exception):
    """Nothing holds what a place asks."""


class Place:
    """Where a case holds: the letters that are given by others or by numbers (`fixed`), and what is not 0 there (`apart`),
    in the other letters, each as `_plain` has it."""

    def __init__(self, fixed=(), apart=()):
        self.fixed, self.apart = dict(fixed), dict.fromkeys(apart)

    def key(self):
        return frozenset(self.fixed.items()), frozenset(self.apart)

    def put(self, value):
        """A value with what is given put in it."""
        found = value.xreplace(self.fixed)
        return found.replace(rows.OddRoot, rows.odd_root, simultaneous=False) if found.has(rows.OddRoot) else found

    def but(self, *factors):
        """The same place where each of some factors is not 0 as well."""
        return Place(self.fixed, [*self.apart, *factors])

    def less(self, factor):
        return Place(self.fixed, [one for one in self.apart if one != factor])

    def giving(self, letter, value):
        """The same where a letter is `value`; _Never where something that is not to be 0 is then."""
        found = Place({letter: value})
        fixed = {one: _cancelled(found.put(other)) for one, other in self.fixed.items()}
        return Place({**fixed, letter: value}, [part for one in self.apart for part in found.factors(one)])

    def factors(self, value):
        """The factors of a value that are not shown never to be 0 here: with each not 0, neither is it. _Never where it
        is 0, and Failed where that is not shown of a number."""
        over = _over(self.put(value))
        if over.has(*decide.NO_VALUE):
            raise Failed("could-not-do-this")
        over = _told(over)
        if not over.free_symbols:
            is_zero = decide.is_zero(over)
            if is_zero is None:
                raise Failed("could-not-do-this")
            if is_zero:
                raise _Never
            return []
        found = [one for factor in _multiplied(over) if factor.free_symbols for one in _undone(factor)]
        return [one for one in dict.fromkeys(map(_plain, found)) if one not in self.apart and not _is_never_0(one)]


def _told(value):
    """A value, multiplied out, with each number that a letter in it is times told from 0, and left out where it is 0: at
    a = 1 it is a − 1 that is 0 of (sin 2 − 2·sin 1·cos 1)a² + a − 1."""
    letters = _letters(value)
    polynomial = _polynomial(value, *letters) if letters else None
    if not letters or polynomial is not None and all(times.is_Rational for times in polynomial.coeffs()):
        return value
    kinds = linear.Kinds([value], letters)
    return shared.at_its_least(kinds.value(kinds.told(kinds.quotient(value)[0])))


def _multiplied(value):
    """What is multiplied together in a value, as far as that is worked out: where it is not, that the whole is not 0 says
    the same."""
    pieces = {part for part in sympy.preorder_traversal(value) if part.is_Symbol or part.is_Function}
    if len(sympy.Add.make_args(value)) * len(pieces) > MOST_FACTORED or decide.degree(value) > decide.limits.MOST_MULTIPLIED:
        return [value]
    try:
        if not shared.is_small(value):
            return [value]
        return [factor for factor, _ in shared.factor_list(value)[1]]
    except sympy.PolynomialError:
        # SymPy has no factors of 2^a, which it reads as a power of 2 to no whole number.
        parts = sympy.Mul.make_args(sympy.factor_terms(value))
        return [part.base if part.is_Pow and part.exp.is_Integer else part for part in parts]


def _undone(factor):
    """A factor, or what are each not 0 where a function of the letters is not something: ln a + 1 is not 0 where a is not
    1/e."""
    if _polynomial(factor, *_letters(factor)) is not None:
        return [factor]
    shown = decide.asks(factor, decide.NE)
    if shown is None:
        raise _Never
    return [one.value - one.bound for one in shown] if all(one.relation == decide.NE for one in shown) else [factor]


def _over(value):
    """The upper part of a value as one quotient, multiplied out, but for a number that is not 0. too-large where it is of
    more quotients than an answer has room for."""
    if sum(1 for part in value.atoms(sympy.Pow) if part.free_symbols and part.exp.is_negative) > MOST_QUOTIENTS:
        raise Failed("too-large")
    return shared.at_its_least(shared.by_symbols(lambda whole: sympy.expand(sympy.fraction(sympy.together(whole))[0]), value)) \
        if value.free_symbols else value


def _with_no_root_below(value):
    """A number with no root divided by, where it is short and its roots are square ones: what that takes doubles with each
    root, and radsimp does not end for 1/(1 + √2 + ∛2)."""
    return sympy.radsimp(value) if decide.is_short(value) and _has_square_roots_alone(value) else value


def _has_square_roots_alone(value):
    # e^(1/3) is a root of e, and is no Pow of SymPy's.
    return all(power.exp.q <= 2 for power in value.atoms(sympy.Pow, sympy.exp) if power.exp.is_Rational)


def _cancelled(value):
    if value.free_symbols:
        return shared.by_symbols(sympy.cancel, value)
    # A long number with e^(−0.5) in it is not multiplied out, which took 10 s: nobody would read it.
    return value if sympy.count_ops(value) > 4 * MOST_SAID and shared.Shared([value]) else sympy.expand(value)


def _letters(value):
    return sorted(value.free_symbols, key=str)


def _polynomial(value, *letters):
    """A value as a polynomial in some letters, or None where it is none."""
    powers, below = shared.Shared([value]), {}
    if powers:
        # One symbol for each sum of such powers that is divided by, or each step is a quotient cancelled.
        value = powers.put(value)
        below = {part: sympy.Dummy() for part in sorted(value.atoms(sympy.Pow), key=str)
                 if part.exp.is_negative and part.base.is_Add and all(one in powers for one in part.free_symbols)}
        value = value.xreplace(below)
    try:
        found = sympy.Poly(value, *letters)
    except sympy.PolynomialError:
        return None
    found = _WithPowers(found, powers, below) if powers else found
    return None if any(times.has(*letters) for times in found.coeffs()) else found


class _WithPowers:
    """A polynomial whose coefficients have symbols for powers to decimals in them, read with the powers in their places.
    SymPy's own with those for coefficients cancels each again, with e^(−0.693) as a 693rd power."""

    def __init__(self, polynomial, powers, below):
        self._of, self.gens = polynomial, polynomial.gens
        self._powers, self._below = powers, {symbol: powers.back(part) for part, symbol in below.items()}

    def _back(self, times):
        return sympy.expand(self._powers.back(times)).xreplace(self._below)

    def degree(self):
        return self._of.degree()

    def terms(self):
        return [(counts, self._back(times)) for counts, times in self._of.terms()]

    def coeffs(self):
        return list(map(self._back, self._of.coeffs()))

    def all_coeffs(self):
        return list(map(self._back, self._of.all_coeffs()))

    def nth(self, *counts):
        return self._back(self._of.nth(*counts))

    def LC(self):
        return self._back(self._of.LC())


def _plain(factor):
    """A factor times the number that makes its first term have none, so that one thing is said one way."""
    found = _polynomial(factor, *_letters(factor))
    if found is None:
        return -factor if factor.could_extract_minus_sign() else factor
    first = found.LC()
    return sympy.Add(*(_with_no_root_below(times / first) * sympy.Mul(*(one ** count for one, count in zip(found.gens, counts)))
                       for counts, times in found.terms()))


def _real_roots(factor, letter):
    """The real numbers at which a polynomial in one letter is 0, or None where not all of them are written."""
    found = _polynomial(factor, letter)
    if found is None or found.degree() > decide.limits.MOST_MULTIPLIED:
        return None
    if found.degree() == 2:
        first, second, third = found.all_coeffs()
        under = sympy.expand(second ** 2 - 4 * first * third)
        side = decide.side(under)
        if side not in (decide.ABOVE, decide.BELOW, decide.ZERO):
            return None
        ways = {decide.ABOVE: (1, -1), decide.BELOW: (), decide.ZERO: (0,)}[side]
        return [_short(sympy.expand((way * sympy.sqrt(under) - second) / (2 * first))) for way in ways]
    if all(times.is_Rational for times in found.all_coeffs()):
        if found.count_roots() == 0:
            return []
    elif len(found.terms()) > 2 and found.degree() > 2 and not roots.is_a_moved_power(factor, letter):
        # The formula for a cubic with 2^0.9 in it takes 2 s, and with e^(−0.693) minutes, and gives no number to read.
        return None
    if shared.Shared([factor]) and len(found.terms()) <= 2:
        listed = _of_a_power(_short(sympy.expand(-found.nth(0) / found.LC())), found.degree())
    else:
        listed = roots.written_in_full(factor, letter, real=True)
    listed = listed and [root for root in listed if decide.side(root) != decide.NOT_REAL]
    return listed if listed and all(sympy.count_ops(root) <= MOST_OPERATIONS for root in listed) else None


def _of_a_power(number, count):
    """The real numbers whose power to a whole count is a number, or None where its sign is not told."""
    if count == 1:
        return [number]
    side = decide.side(number)
    if side == decide.ABOVE:
        root = sympy.root(number, count)
        return [root] if count % 2 else [root, -root]
    if side == decide.BELOW:
        return [-sympy.root(-number, count)] if count % 2 else []
    return None


def _is_never_0(factor):
    """Whether a factor is shown to be 0 at no real values of its letters."""
    if decide.holds(decide.Asked(factor, decide.NE)):
        return True
    letters = _letters(factor)
    return len(letters) == 1 and _polynomial(factor, *letters) is not None and _real_roots(factor, letters[0]) == []


def _given(factor):
    """A letter that a factor gives where it is 0, by a number and no other: the one whose value is the shortest."""
    found = []
    for letter in _letters(factor):
        polynomial = _polynomial(factor, letter)
        if polynomial is not None and polynomial.degree() == 1 and not polynomial.LC().free_symbols:
            value = sympy.expand(_with_no_root_below(-polynomial.nth(0) / polynomial.LC()))
            fractions = sum(not term.as_coeff_Mul()[0].is_Integer for term in sympy.Add.make_args(value))
            found.append((fractions, str(letter), letter, value))
    return min(found)[2:] if found else None


class Cases:
    """The cases of equations read, as they are found: `said` is each place with its answer, and `is_whole` whether they are
    all. `names` are the unknowns, and `taken` every name in the equations."""

    def __init__(self, lines, reader, names, taken, is_plain=False):
        self.lines, self.is_whole, self.said, self.count = lines, not reader.open, [], 0
        # What is not to be 0, first where it is sure that there is no value where it is.
        self.needs = sorted(reader.needs.items(), key=lambda need: not need[1])
        self.is_plain, self.is_past, self.open = is_plain, False, reader.open
        self.names, self.taken = names, taken
        # The cases with no value, each solution as it is written, and what where_0 has found.
        self.undefined, self.systems, self.places = [], {}, {}
        self.order = list(dict.fromkeys(sorted(reader.alone) + list(range(len(lines[0]) - 1))))
        self.letters = {name for value in [*reader.needs, *(one for line in lines for one in line)] for name in value.free_symbols}

    def work(self, place):
        """Works the equations out at a place, and at each that it comes apart into. What fails in one that is not the
        whole is left out."""
        self.count += 1
        if self.count > MOST_WORKED or len(self.said) + len(self.undefined) >= cases.MOST_CASES:
            self.is_whole, self.is_past = False, True
            return
        try:
            self._work(place)
        except Failed:
            if not place.key()[0] and not self.said:
                raise
            self.is_whole = False

    def _work(self, place):
        for need, is_sure in self.needs:
            try:
                factors = place.factors(need)
            except _Never:
                if not is_sure:
                    raise Failed("could-not-do-this") from None
                self.undefined.append((place, NOT_DEFINED))
                return
            for factor in factors:
                there = self._where_0(factor, place)
                if is_sure:
                    self.undefined += [(one, NOT_DEFINED) for one in there]
                else:
                    self.is_whole = self.is_whole and not there
                place = place.but(factor)
        worked = [linear.Worked(kinds, lines, order) for kinds, lines, order in self._parts(place)]
        left = [part.kinds.value(value) for part in worked for value in part.left]
        try:
            for value in left:
                if not place.factors(value):
                    self.said.append((place, NO_SOLUTION))
                    return
        except _Never:
            # Shown not to be 0 as a polynomial in its kinds, and 0 as it is put together again.
            raise Failed("could-not-do-this") from None
        value = left[0] if left else sympy.Mul(*(part.kinds.value(part.divisor) for part in worked))
        factors = place.factors(value)
        answer = NO_SOLUTION if left else self._solution(worked)
        if not left:
            # One too long to read is found so before any case beside it is worked.
            self.systems[answer] = _system(answer, self.names, self.taken)
        self.said.append((place.but(*factors), answer))
        for factor in factors:
            for there in self._where_0(factor, place):
                self.work(there)
            place = place.but(factor)

    def _parts(self, place):
        """The equations at a place, those that share an unknown together: the kinds of number in them, their
        polynomials and the order their unknowns are given in."""
        lines = [[place.put(value) for value in line] for line in self.lines]
        apart = []
        for line in lines:
            unknowns = {column for column, value in enumerate(line[:-1]) if value != 0}
            joined = [part for part in apart if part[0] & unknowns]
            apart = [part for part in apart if not part[0] & unknowns] + [
                (unknowns.union(*(part[0] for part in joined)), [one for part in joined for one in part[1]] + [line])]
        for unknowns, its in apart:
            if len(unknowns) > MOST_UNKNOWNS:
                raise Failed("too-large")
            order = [column for column in self.order if column in unknowns]
            kinds = linear.Kinds([value for line in its for value in line], self.letters - set(place.fixed))
            yield kinds, [_whole(kinds, [line[column] for column in order] + [line[-1]]) for line in its], order

    def _solution(self, worked):
        """What each unknown is: a number, and what each unknown left free is times in it, by its place."""
        found = {}
        for part in worked:
            for own, row in part.pivots:
                value = part.rows[row]
                found[part.order[own]] = part.kinds.over(value[-1], part.divisor), {
                    part.order[column]: part.kinds.over(-value[column], part.divisor) for column in part.free if value[column]}
        every = (found.get(place, (sympy.S.Zero, {place: sympy.S.One})) for place in range(len(self.order)))
        return tuple((number, tuple(free.items())) for number, free in every)

    def where_0(self, value, place):
        """The places in one at which a value is 0, no two of which hold at once, and whether they are all."""
        key = value, place.key()
        if key not in self.places:
            whole, self.is_whole = self.is_whole, True
            self.places[key] = self._found_where_0(value, place), self.is_whole
            self.is_whole = whole
        return self.places[key]

    def _where_0(self, value, place):
        """The places alone. `is_whole` is false from then on where some are left out."""
        found, is_all = self.where_0(value, place)
        self.is_whole = self.is_whole and is_all
        return found

    def _found_where_0(self, value, place):
        try:
            factors = place.factors(value)
        except _Never:
            return [place]
        except Failed:
            self.is_whole = False
            return []
        found = []
        for factor in factors:
            found += self._fixed(factor, place)
            place = place.but(factor)
        return found

    def _fixed(self, factor, place):
        """The same of one factor: a letter that is in it is given by the others."""
        given = _given(factor)
        letters = _letters(factor)
        if not self.open.isdisjoint(letters):
            # What a template comes to is not shown at one number for a letter in it.
            self.is_whole = False
            return []
        if given:
            return self._giving(place, [given])
        if len(letters) == 1:
            found = _real_roots(factor, letters[0])
            if found is not None:
                return self._giving(place, [(letters[0], root) for root in found])
        found = [(sympy.count_ops(polynomial.LC()), str(letter), letter, polynomial) for letter in letters
                 for polynomial in [_polynomial(factor, letter)] if polynomial is not None and polynomial.degree() == 1]
        if not found or self.is_plain:
            self.is_whole = False
            return []
        # a·x + b is 0 where a is not 0 and x is −b/a, and where both a and b are 0.
        _, _, letter, polynomial = min(found)
        times, rest = polynomial.LC(), polynomial.nth(0)
        return self._giving(place.but(*place.factors(times)), [(letter, _cancelled(-rest / times))]) + [
            there for one in self._where_0(times, place) for there in self._where_0(rest, one)]

    def _giving(self, place, those):
        found = []
        for letter, value in those:
            # A letter is a real number.
            side = None if value.free_symbols else decide.side(value)
            if value.has(sympy.I) or side not in (None, decide.ABOVE, decide.BELOW, decide.ZERO):
                self.is_whole = self.is_whole and side == decide.NOT_REAL
                continue
            try:
                there = place.giving(letter, value)
                if all(map(_is_read, there.fixed.values())):
                    found.append(there)
                else:
                    self.is_whole = False
            except _Never:
                pass
            except Failed:
                self.is_whole = False
        return found


def _is_read(value):
    """Whether what is said of a letter is short enough that anybody reads it."""
    if sympy.count_ops(value) > 4 * MOST_SAID:
        # What has that many has more marks, and to write one of thousands took 10 s.
        return False
    marks = (lengths.of(value) or (0, MOST_SAID + 1))[1]
    return marks <= MOST_SAID


def _whole(kinds, line):
    """The coefficients of an equation as polynomials, once it is multiplied by what they divide by."""
    quotients = list(map(kinds.quotient, line))
    under = kinds.ring.one
    for _, one in quotients:
        if one != under:
            under = under * one.exquo(under.gcd(one)) if not one.is_ground else under
    return [over * under.exquo(one) for over, one in quotients]


def _joined(found):
    """The cases found, each two with one answer that are one place but for what is not 0 in the one being 0 in the other,
    as one."""
    said, is_changed = found.said + found.undefined, True
    while is_changed:
        is_changed = False
        for place, answer in said:
            for factor in place.apart:
                wider = place.less(factor)
                there, is_all = found.where_0(factor, wider)
                others = [(other, its) for other, its in said if other.key() in {one.key() for one in there}]
                if there and is_all and len(others) == len(there) and all(its == _at(answer, other) for other, its in others):
                    gone = {other.key() for other, _ in others} | {place.key()}
                    said = [(wider, answer) if one is place else (one, its) for one, its in said
                            if one is place or one.key() not in gone]
                    is_changed = True
                    break
            if is_changed:
                break
    return said


def _at(answer, place):
    """An answer with what is given at a place put in it."""
    if isinstance(answer, str):
        return answer
    return tuple((_cancelled(place.put(number)), tuple((column, _cancelled(place.put(times))) for column, times in free))
                 for number, free in answer)


def _written(said, found):
    """The cases as cases.of_several takes them, and whether they are all there are."""
    written = []
    for place, answer in said:
        where = [["eq", coding.Name(letter.name), _structure(_short(value))] for letter, value in place.fixed.items()]
        where += [_apart(factor) for factor in _few(list(place.apart), cases.MOST_STATEMENTS - len(where))]
        if len(where) > cases.MOST_STATEMENTS or place.fixed and not all(map(_is_read, place.apart)):
            found.is_whole = False
            continue
        written.append((where, found.systems.get(answer, answer)))
    if not written:
        raise Failed("too-large")
    return written, found.is_whole


def _few(factors, most):
    """What is not to be 0, no more than `most`: past that the letters that are each not 0 are said to be so in one, as
    a·b·c ≠ 0, and where that is not enough all of them are."""
    for those in ([], [factor for factor in factors if factor.is_Symbol], factors):
        found = [factor for factor in factors if factor not in those] + [sympy.Mul(*those, evaluate=False)] * bool(those)
        if len(found) <= most:
            break
    return found


def _structure(value):
    if any(marks > MOST_MARKS for marks in (lengths.of(value) or [0])):
        raise Failed("too-large")
    return _begun_with_more(write.write(value, True))


def _begun_with_more(part):
    """A structure with what is taken away in each sum in it after the first term that is not: 4 − t/2."""
    if not isinstance(part, list) or part[0] == "constant":
        return part
    head, *parts = part
    parts = [_begun_with_more(item) for item in parts]
    first = next((place for place, term in enumerate(parts) if not _is_less(term)), 0) if head == "add" else 0
    return [head, parts[first], *parts[:first], *parts[first + 1:]]


def _apart(factor):
    """What says that a factor is not 0."""
    if factor.is_Mul and len(factor.args) == len([one for one in factor.args if one.free_symbols]):
        return ["ne", _structure(factor), 0]
    given = _given(factor)
    if given:
        return ["ne", coding.Name(given[0].name), _structure(_short(given[1]))]
    whole = _over(factor)
    number, rest = whole.as_independent(*factor.free_symbols, as_Add=True)
    if not rest.is_Add and rest.could_extract_minus_sign():
        number, rest = -number, -rest
    # a² is not 2, and a² − 3a + 1 is not 0.
    return ["ne", _structure(whole), 0] if rest.is_Add else ["ne", _structure(rest), _structure(-number)]


def _system(answer, names, taken):
    """A solution as it is written, or that every number is one."""
    free = [place for place, (number, its) in enumerate(answer) if number == 0 and its == ((place, 1),)]
    if len(free) == len(names):
        return EVERY_NUMBER
    letters = (one * count for count in range(1, coding.MAXIMUM_NAME) for one in "abcdefghijklmnopqrstuvwxyz")
    letters = [letter for letter in letters if letter not in taken and letter not in names]
    letters = {place: sympy.Symbol(letter) for place, letter in zip(free, letters)}
    values = [_value(number, [(letters[place], times) for place, times in its]) for number, its in answer]
    numbers = {}
    for value in values:
        for name in cases.free_names(value):
            if name in map(str, letters.values()):
                numbers.setdefault(name, ["free", len(numbers) + 1])
    solved = [["eq", name, _named(value, numbers)] for name, value in zip(names, values)]
    return ["system"] + solved if len(solved) > 1 else solved[0]


def _named(part, numbers):
    """A structure with each number left free in the place of its letter."""
    if isinstance(part, coding.Name):
        return list(numbers.get(part, [])) or part
    return [part[0]] + [_named(item, numbers) for item in part[1:]] if isinstance(part, list) and part[0] != "constant" else part


def _value(number, free):
    """What an unknown is, written: a number and what each number left free is times."""
    number = _short(number)
    apart = number + sympy.Add(*(_short(times) * letter for letter, times in free))
    ways = [apart]
    if free and any(times.free_symbols for times in (number, *(times for _, times in free))) \
            and shared.is_small(apart):
        ways.append(shared.by_symbols(lambda whole: sympy.cancel(sympy.together(whole)), apart))
    return _structure(lengths.shortest(ways) or apart)


def _is_less(term):
    return isinstance(term, int) and term < 0 or isinstance(term, list) and term[0] in ("mul", "div") and _is_less(term[1])


def _short(value):
    """An expression the shortest of a few ways it is written."""
    if value.is_Rational or not decide.is_short(value):
        return value
    ways = [value, sympy.powsimp(value), *([nested.plain(value)] if _has_square_roots_alone(value) else [])]
    if value.free_symbols:
        ways.append(shared.by_symbols(sympy.factor, value))
    else:
        ways += [_with_one_logarithm(value), shared.by_symbols(sympy.together, value), _with_no_root_below(value)]
    return lengths.shortest(ways) or value


def _with_one_logarithm(value):
    """A number with the logarithms of fractions in it as one: ln 2 + ln(3)/2 is ln(12)/2."""
    counts = {}
    for term in sympy.Add.make_args(value):
        times, rest = term.as_coeff_Mul()
        if isinstance(rest, sympy.log) and rest.args[0].is_Rational:
            counts[rest.args[0]] = times
    if len(counts) < 2:
        return value
    under = sympy.ilcm(*(times.q for times in counts.values()))
    if any(abs(times * under) > MOST_OPERATIONS for times in counts.values()):
        return value
    others = value - sympy.Add(*(times * sympy.log(of) for of, times in counts.items()))
    return others + sympy.log(sympy.Mul(*(of ** (times * under) for of, times in counts.items()))) / under
