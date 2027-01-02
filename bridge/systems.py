"""Equations in several unknowns, or in an unknown matrix, solved together where they are linear in them: every case, or
a word that some are left out.

Each equation is read as typed (`_Reader`): a polynomial in the unknowns whose coefficients are numbers, or have other
names in them, which are letters and stand for real numbers. One that is not of the first degree in the unknowns
together, or that divides by an unknown, or has one in a function, is not solved here: all of them are then handed to
polynomials.py as they were typed. Where a matrix is among them they are said not to be solved.

An unknown matrix is its entries, each an unknown, and an equation of matrices is one for each entry. What an unknown is
times there is a matrix, so a product is multiplied in the order typed, and nothing is asked of where the matrix stands.

How many solutions there are is told by the rank (`linear.Worked`), and never by a list. Let d be the determinant of
the pivots, and r what is left of an equation with no pivot.

- Where an r is not 0 there is no solution, as no value of the letters makes the rank of the equations greater than
  it is in general.
- Where each r is 0 and d is not, each unknown with a pivot is what `linear.Worked` has for it, and each other is any
  number, the numbers left free of the answer. Where all are any number, that is said by a sentence, but of a matrix.
- Where a letter decides which, both are worked out (`Cases`): which cases there are, where each holds and which are one
  is what places.py says, as for one equation. A letter that is given by the others, or by a number, is put into the
  equations as they were read, which are worked again. So nothing found where d is not 0 is used where it is.

An equation has no value where something typed in it divides by 0, or has the logarithm of 0, and that case is said to have
none. Where an integral, a sum, a product, a limit or a derivative has a letter in it that it does not run over (asked.py)
no case turns on that letter, and the answer says that others are not given.

A case is left out, and the answer says that others are not given, where no letter is given by the others, as in
sin a = 0; where nothing shows whether a number in it is 0; and past places.MOST_WORKED, or what an answer may hold. Where
that is so of the equations as they were asked there is no answer at all.
"""

import sympy

from . import asked, build, cases, coding, decide, lengths, linear, nested, places, polynomials, shared, templates, write
from .sentences import Failed

# The most terms of an equation multiplied out as it is read, and of an entry of a matrix's power, and the marks one value
# of an answer is drawn with at most.
MOST_READ, MOST_MARKS = 400, 1_000
RELATIONS = ("eq", "ne", "lt", "gt", "le", "ge")
NO_SOLUTION, EVERY_NUMBER, NOT_DEFINED = "no-solution", "every-number", "not-defined"


def solve(expression, names, size, checks):
    """The cases of an equation, or of a system of them, for `names`, the first a matrix of `size` where that is not None,
    as cases.of_several takes them, whether they are all there are and how they were checked; or Failed."""
    reader = _Reader(names, size, checks)
    those = expression[1:] if isinstance(expression, list) and expression[0] == "system" else [expression]
    try:
        lines = [one for line in those for one in reader.equations(line)]
    except Failed as failed:
        # What is handed on is read as numbers, and a matrix is none.
        if failed.key == "cannot-solve" and not size and not templates.holds(expression, ("matrix",)):
            return polynomials.solve(those, names, reader.number, checks, _structure)
        raise
    taken = {str(name) for name in cases.free_names(expression)}
    for is_plain in (False, True):
        # Some cases of many are no answer to read: then those alone in which a letter is given by a number and no other.
        found = Cases(lines, reader, names, size, taken, is_plain)
        found.work(places.Place())
        if not found.is_past:
            break
    # What is worked out here is exact. An integral of numbers in it may have been shown at points alone.
    checked = checks.how() if checks.passed else "symbolically"
    return *found.written(), checked


class _Reader:
    """Reads equations as polynomials in the unknowns: a dictionary of what each product of them is times, by the places
    of the unknowns in it. In one that is a matrix each is times a matrix."""

    def __init__(self, names, size, checks):
        self.checks = checks
        # The places of each unknown, and what it is as a polynomial in them.
        self.places = {name: [place] for place, name in enumerate(names)}
        self.unknowns = {name: {(place,): sympy.S.One} for name, (place,) in self.places.items()}
        if size:
            (name,), (rows, columns) = names, size
            self.places = {name: list(range(rows * columns))}
            self.unknowns = {name: {(place,): sympy.ImmutableMatrix(
                rows, columns, lambda row, column, its=place: int(row * columns + column == its)) for place in self.places[name]}}
        self.count = sum(map(len, self.places.values()))
        # What is not to be 0, each once, with whether it is sure that an equation has no value where it is (asked.py), and
        # the unknowns that stand alone on a side.
        self.needs, self.alone = {}, []
        # The letters in an integral, a sum, a product, a limit or a derivative that it does not run over.
        self.open = set()

    def equations(self, line):
        """What a line says, an equation for each entry of its sides: the coefficient of each unknown, and what their sum
        is equal to."""
        if not isinstance(line, list) or line[0] not in RELATIONS:
            raise Failed("arguments-do-not-fit")
        if line[0] != "eq":
            raise Failed("cannot-solve")
        self.alone += [place for side in line[1:] if isinstance(side, coding.Name) for place in self.places.get(side, ())]
        left, right = map(self._read, line[1:])
        found = {places: _entries(times)
                 for places, times in self._sum([left, self._product([{(): sympy.S.NegativeOne}, right])]).items()}
        for places, entries in found.items():
            if len(places) > 1 and any(decide.is_zero(sympy.expand(entry)) is not True for entry in entries):
                raise Failed("cannot-solve")
        none = [sympy.S.Zero] * len(next(iter(found.values())))
        columns = [found.get((place,), none) for place in range(self.count)] + [[-entry for entry in found.get((), none)]]
        return list(map(list, zip(*columns)))

    def _read(self, part):
        if isinstance(part, coding.Name) and part in self.unknowns:
            return self.unknowns[part]
        if self._is_a_number(part):
            return {(): self.number(part)}
        head, parts = part[0], part[1:]
        if head == "matrix":
            return self._matrix([list(map(self._read, row)) for row in parts])
        if head == "add":
            return self._sum(map(self._read, parts))
        if head == "mul":
            return self._product(map(self._read, parts))
        if head == "div" and self._is_a_number(parts[1]):
            return self._product([self._read(parts[0]), {(): self.number(["div", 1, parts[1]])}])
        if head == "degrees":
            return self._product([self._read(parts[0]), {(): self.number([head, 1])}])
        if head == "pow" and isinstance(parts[1], int) and abs(parts[1]) <= MOST_READ:
            return self._power(self._read(parts[0]), parts[1])
        raise Failed("cannot-solve")

    def _is_a_number(self, part):
        """Whether a part has no unknown in it, and no matrix."""
        return not templates.holds(part, ("matrix",)) and not any(name in self.unknowns for name in cases.free_names(part))

    @staticmethod
    def _matrix(rows):
        """A matrix of polynomials as a polynomial whose coefficients are matrices."""
        if any(_shape(one) for row in rows for one in row):
            raise Failed("cannot-solve")
        return {places: sympy.ImmutableMatrix([[one.get(places, sympy.S.Zero) for one in row] for row in rows])
                for places in dict.fromkeys(places for row in rows for one in row for places in one)}

    def _sum(self, those):
        """A sum. The number 0 is nothing beside a matrix, as it is wherever the app adds one."""
        those = [one for one in those if _shape(one) or any(times != 0 for times in one.values())] or [{(): sympy.S.Zero}]
        if len({_shape(one) for one in those}) > 1:
            raise Failed("shapes-do-not-fit")
        found = {}
        for one in those:
            for places, times in one.items():
                found[places] = found[places] + times if places in found else times
        return found

    def _product(self, those):
        found = {(): sympy.S.One}
        for one in those:
            first, second, made = _shape(found), _shape(one), {}
            if first and second and first[1] != second[0]:
                raise Failed("shapes-do-not-fit")
            for places, times in found.items():
                for others, beside in one.items():
                    both = tuple(sorted(places + others))
                    made[both] = made[both] + times * beside if both in made else times * beside
            if len(made) > MOST_READ:
                raise Failed("cannot-solve")
            found = made
        return found

    def _power(self, value, count):
        """A whole power, one below 1 of a matrix with no unknown in it alone."""
        shape = _shape(value)
        if shape and shape[0] != shape[1]:
            raise Failed("not-square")
        if not shape or len(value) > 1 or () not in value:
            if count < 1:
                raise Failed("cannot-solve")
            return self._product([value] * count)
        its, under = (value[()], sympy.S.One) if count >= 0 else self._inverse(value[()])
        found = sympy.ImmutableMatrix.eye(shape[0])
        for _ in range(abs(count)):
            first, second = ([[len(sympy.Add.make_args(entry)) for entry in row] for row in one.tolist()] for one in (found, its))
            if max(sum(one * other for one, other in zip(row, column)) for row in first for column in zip(*second)) > MOST_READ:
                raise Failed("too-large")
            found = (found * its).applyfunc(sympy.expand)
        return {(): found * under ** count}

    def _inverse(self, matrix):
        """What the inverse of a matrix is over its determinant, and that, which is noted as what is not to be 0. They are
        left apart, so that a sum of entries has no other divisor to find."""
        rows, size = matrix.tolist(), matrix.rows
        kinds, columns = linear.Kinds(matrix.flat(), matrix.free_symbols), []
        for place in range(size):
            lines = [_whole(kinds, [*row, sympy.Integer(own == place)]) for own, row in enumerate(rows)]
            worked = linear.Worked(kinds, lines, list(range(size)))
            if worked.free:
                raise Failed("no-inverse")
            given = dict(worked.pivots)
            columns.append([kinds.value(worked.rows[given[own]][-1]) for own in range(size)])
        under = kinds.value(worked.divisor)
        self._need(under, True)
        return sympy.ImmutableMatrix(columns).T, under

    def number(self, part):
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
        return nested.plain(value) if decide.is_short(value) and places.has_square_roots_alone(value) else value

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


def _shape(polynomial):
    """The rows and columns of what is a matrix, or None of what is a number."""
    first = next(iter(polynomial.values()))
    return first.shape if isinstance(first, sympy.MatrixBase) else None


def _entries(value):
    return value.flat() if isinstance(value, sympy.MatrixBase) else [value]


class Cases(places.Cases):
    """The cases of equations read. `names` are the unknowns, `size` that of the one that is a matrix, and `taken` every name
    in the equations."""

    def __init__(self, lines, reader, names, size, taken, is_plain=False):
        super().__init__(reader.open, is_plain)
        self.lines, self.names, self.size, self.taken, self.is_whole = lines, names, size, taken, not reader.open
        # What is not to be 0, first where it is sure that there is no value where it is.
        self.needs = sorted(reader.needs.items(), key=lambda need: not need[1])
        # Each solution as it is written.
        self.systems = {}
        self.order = list(dict.fromkeys(sorted(reader.alone) + list(range(len(lines[0]) - 1))))
        self.letters = {name for value in [*reader.needs, *(one for line in lines for one in line)] for name in value.free_symbols}

    def at(self, place):
        for need, is_sure in self.needs:
            try:
                factors = place.factors(need)
            except places.Never:
                if not is_sure:
                    raise Failed("could-not-do-this") from None
                self.said.append((place, NOT_DEFINED))
                return place, []
            for factor in factors:
                there = self.past_0(factor, place)
                if is_sure:
                    self.said += [(one, NOT_DEFINED) for one in there]
                else:
                    self.is_whole = self.is_whole and not there
                place = place.but(factor)
        worked = [linear.Worked(kinds, lines, order) for kinds, lines, order in self._parts(place)]
        left = [part.kinds.value(value) for part in worked for value in part.left]
        try:
            for value in left:
                if not place.factors(value):
                    self.said.append((place, NO_SOLUTION))
                    return place, []
        except places.Never:
            # Shown not to be 0 as a polynomial in its kinds, and 0 as it is put together again.
            raise Failed("could-not-do-this") from None
        # The columns of an unknown matrix are often worked apart with one determinant, which is asked once.
        asks = dict.fromkeys(left[:1] or [part.kinds.value(part.divisor) for part in worked])
        factors = list(dict.fromkeys(factor for value in asks for factor in place.factors(value)))
        answer = NO_SOLUTION if left else self._solution(worked)
        if not left:
            # One too long to read is found so before any case beside it is worked.
            self.systems[answer] = _system(answer, self.names, self.size, self.taken)
        self.said.append((place.but(*factors), answer))
        return place, factors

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

    @staticmethod
    def is_the_same(answer, place, its):
        """Whether an answer is another with what is given at a place put in it."""
        if isinstance(answer, str):
            return answer == its
        return its == tuple((places.cancelled(place.put(number)), tuple(
            (column, places.cancelled(place.put(times))) for column, times in free)) for number, free in answer)

    def written(self):
        """The cases as cases.of_several takes them, those with no value last, and whether they are all there are."""
        found = sorted(self.joined(), key=lambda case: case[1] == NOT_DEFINED)
        written = [(place.where(), self.systems.get(answer, answer)) for place, answer in found]
        given = [case for case in written if case[0] is not None]
        if not given:
            raise Failed("too-large")
        return given, self.is_whole and len(given) == len(written)


def _whole(kinds, line):
    """The coefficients of an equation as polynomials, once it is multiplied by what they divide by."""
    quotients = [(over, under if over else kinds.ring.one) for over, under in map(kinds.quotient, line)]
    under = kinds.ring.one
    for _, one in quotients:
        if one != under:
            under = under * one.exquo(under.gcd(one)) if not one.is_ground else under
    return [over * under.exquo(one) for over, one in quotients]


def _structure(value):
    if any(marks > MOST_MARKS for marks in (lengths.of(value) or [0])):
        raise Failed("too-large")
    return places.begun_with_more(write.write(value, True))


def _system(answer, names, size, taken):
    """A solution as it is written, that of a matrix as one, or that every number is one, which no matrix is."""
    free = [place for place, (number, its) in enumerate(answer) if number == 0 and its == ((place, 1),)]
    if len(free) == len(answer) and not size:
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
    values = [_named(value, numbers) for value in values]
    if size:
        values = [["matrix", *(values[start:start + size[1]] for start in range(0, len(values), size[1]))]]
    solved = [["eq", name, value] for name, value in zip(names, values)]
    return ["system"] + solved if len(solved) > 1 else solved[0]


def _named(part, numbers):
    """A structure with each number left free in the place of its letter."""
    if isinstance(part, coding.Name):
        return list(numbers.get(part, [])) or part
    return [part[0]] + [_named(item, numbers) for item in part[1:]] if isinstance(part, list) and part[0] != "constant" else part


def _value(number, free):
    """What an unknown is, written: a number and what each number left free is times."""
    number = places.short(number)
    apart = number + sympy.Add(*(places.short(times) * letter for letter, times in free))
    ways = [apart]
    if free and any(times.free_symbols for times in (number, *(times for _, times in free))) \
            and shared.is_small(apart):
        ways.append(shared.by_symbols(lambda whole: sympy.cancel(sympy.together(whole)), apart))
    return _structure(lengths.shortest(ways) or apart)
