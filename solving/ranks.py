"""Whether an answer to linear equations in several unknowns is right, by none of the engine's code: the numbers the
equations have are read off them as typed, at numbers put in for the letters, and how many solutions there are is told
by the rank of those, by elimination in numbers of 50 digits with the largest pivot there is.

Numbers for the letters are drawn, and to them are added those where a letter decides: for each letter in turn, with
numbers for the others, those at which a determinant made of the equations is 0, found from its values, with the unknowns
on their own and beside what the equations are equal to; those at which something is divided by 0; those of each case
of the answer itself; and those beside each, where one thing that it says is not 0 is. At each set of numbers:

- the equations have a value, and one case alone holds, or none does and the answer says that others are not given;
- a case that says that there is no solution, that every number is one or that there is no value is so;
- a solution solves each equation as typed, with numbers put in for those it leaves free, and leaves as many free as the
  rank does, no two of which give one solution.

A case that holds at none of the numbers tried is counted. Numbers at which an integral is not told to the digits that are
wanted show nothing.
"""

import itertools
import random
from collections import namedtuple

import mpmath as mp

from .values import RUNS, NoValue, Unread, Untold, names, tidy, value

# How near 0 what is beside 1 is to be to be it, and the digits a determinant's values are worked out to.
NEAR, DIGITS = mp.mpf(10) ** -28, 150
# A pivot is 0 where it is below the first of these, and is one where it is not below the second.
NOTHING, SOMETHING = mp.mpf(10) ** -38, mp.mpf(10) ** -18
# The same where numbers have DIGITS: a letter's number that is a root is known to 90 of them.
NOTHING_THERE, SOMETHING_THERE = mp.mpf(10) ** -80, mp.mpf(10) ** -45
# A column whose largest number is below this is not told from what rounding leaves, and roots nearer than this are one.
ROUNDED, TOGETHER = mp.mpf(10) ** -42, mp.mpf(10) ** -12
# What is below this, beside 1, is none of what is left of a letter's number of 50 digits, and is no 0.
LOST = mp.mpf(10) ** -70
# A number for a letter past this leaves too few digits of what is beside it: b − 6 is b at 10⁵⁰.
LARGEST = mp.mpf(10) ** 12
# The sets drawn, the numbers of others at which one letter is looked at, and the highest degree of a determinant in it.
SETS, OTHERS, DEGREE = 6, 2, 12
with mp.workdps(DIGITS):
    # Where a determinant is worked out, to tell it as a polynomial.
    PLACES = [mp.mpf(place) + mp.mpf(1) / 7 for place in range(-DEGREE // 2, DEGREE // 2 + 1)]
SEED = 601
# Tried for a letter in an integral or a limit as well, whose value no determinant tells: poles pass between its ends.
BESIDE = [mp.mpf(number) / 2 for number in (4, -4, 6, -6, 1, -1, -3)]
RELATIONS = {"eq": True, "ne": False}
# kind: "right", "refused", "false" or "unjudged"; why; how many cases no numbers met; whether others are left out; and of
# numbers alone whether there is one solution, none or no end of them.
Verdict = namedtuple("Verdict", "kind why unmet others sizes", defaults=("", 0, False, ()))


class False_(Exception):
    """What is false of an answer."""


def judged(asked, unknowns, reply):
    """The verdict on a decoded reply to a structure asked of some unknowns."""
    if "failed" in reply:
        return Verdict("refused", reply["failed"])
    try:
        return _Judge(asked, unknowns, reply).verdict()
    except False_ as wrong:
        return Verdict("false", str(wrong), others="others" in reply)
    except Unread as error:
        return Verdict("unjudged", "%s" % error)


class _Judge:
    def __init__(self, asked, unknowns, reply):
        self.rows = asked[1:] if asked[0] == "system" else [asked]
        self.unknowns, self.cases, self.others = unknowns, reply["cases"], "others" in reply
        self.letters = sorted(names(asked) - set(unknowns))
        self.inside = _inside(asked)
        self.draws, self.met, self.sizes, self.valueless = random.Random(SEED), set(), set(), False

    def verdict(self):
        for at in self._sets():
            try:
                self._hold(at)
            except False_:
                # Terms that cancel leave their rounding, which can be more than what is left. So it is held again with more
                # digits, and is false unless they show that it holds.
                with mp.workdps(DIGITS):
                    if not self._hold(at):
                        raise
        if not self.sizes and not self.valueless:
            raise Unread("nothing is told at any numbers tried")
        return Verdict("right", "", len(self.cases) - len(self.met), self.others, tuple(sorted(self.sizes)))

    def _number(self):
        """A number for a letter: small, and as often below 0 as above it."""
        with mp.workdps(DIGITS):
            return mp.mpf(self.draws.choice((-1, 1)) * self.draws.randint(1, 40)) / self.draws.choice((1, 2, 3, 7))

    def _sets(self):
        if not self.letters:
            yield {}
            return
        for index in range(SETS):
            yield {name: abs(self._number()) if index < 2 else self._number() for name in self.letters}
        yield dict.fromkeys(self.letters, mp.mpf(0))
        for name, _ in itertools.product(self.letters, range(OTHERS)):
            others = {other: self._number() for other in self.letters if other != name}
            for number in [mp.mpf(0), mp.mpf(1), mp.mpf(-1), *(BESIDE if name in self.inside else ()), *self._deciding(name, others)]:
                yield {**others, name: number}
        for case in self.cases:
            for _ in range(2):
                at = self._of_case(case)
                if at:
                    yield at
            yield from self._beside(case)

    def _beside(self, case):
        """Numbers where what a case gives is so and something that it says is not 0 is 0, for each letter it gives no
        number: there another case is to hold."""
        where = case.get("where", [])
        given = {one[1] for one in where if one[0] == "eq" and isinstance(one[1], str)}
        for _, one, other in (one for one in where if one[0] == "ne"):
            for name in sorted((names(one) | names(other)) - given):
                others = {letter: self._number() for letter in self.letters}
                with mp.workdps(DIGITS):
                    try:
                        values = [value(one, at) - value(other, at) for at in ({**others, name: place} for place in PLACES)]
                    except NoValue:
                        continue
                    found = _roots(PLACES, values)
                for number in found:
                    at = self._of_case(case, {**others, name: number})
                    if at:
                        yield at

    def _of_case(self, case, at=None):
        """Numbers for the letters where a case may hold: drawn, and then each that it gives put in, and what it says of
        others again, as one may be given by another."""
        at = at or {name: self._number() for name in self.letters}
        for _ in self.letters:
            for one in case.get("where", []):
                if one[0] == "eq" and isinstance(one[1], str):
                    try:
                        with mp.workdps(DIGITS):
                            at[one[1]] = value(one[2], at).real
                    except NoValue:
                        return None
        return at

    def _deciding(self, name, others):
        """The real numbers for one letter at which a determinant made of the equations is 0."""
        found = []
        for columns in ([*range(len(self.unknowns))], [*range(len(self.unknowns) + 1)]):
            with mp.workdps(DIGITS):
                places, tables, without = [], [], []
                for place in PLACES:
                    try:
                        tables.append(self._table({**others, name: place}))
                        places.append(place)
                    except NoValue:
                        without.append(place)
                    except Untold:
                        pass
                if len(places) > len(without):
                    # Something is divided by 0 at each.
                    found += without
                size = max(((_rank([[line[column] for column in columns] for line in table]) or (0,))[0] for table in tables), default=0)
                if not size:
                    continue
                # A determinant of sums of the rows and of the columns, as many of each as the rank: it is 0 where the
                # rank is less.
                left = [[self.draws.randint(-3, 3) for _ in tables[0]] for _ in range(size)]
                right = [[self.draws.randint(-3, 3) for _ in range(size)] for _ in columns]
                if size == len(tables[0]):
                    left = [[int(row == column) for column in range(size)] for row in range(size)]
                if size == len(columns):
                    right = [[int(row == column) for column in range(size)] for row in range(size)]
                values = [self._under({**others, name: place}, size) * _determinant(_between(left, table, columns, right))
                          for place, table in zip(places, tables)]
                found += _roots(places, values)
        return found

    def _table(self, at):
        """What each unknown is times in each equation, and what their sum is equal to, as numbers. NoValue where one has no
        value, and False_ where one is not linear, which is not to be answered."""
        table, nothing = [], {**at, **dict.fromkeys(self.unknowns, mp.mpf(0))}
        # At numbers for the unknowns drawn apart, as where all are 0 what is x/x has no value.
        there = {name: mp.mpf(self.draws.randint(2, 50)) / 7 for name in self.unknowns}
        for row in self.rows:
            table += self._lines(row, nothing, there)
        return table

    def _apart(self, row, numbers):
        """The two sides of an equation at numbers for every name, for each equation that it is: one, but of matrices."""
        return [(value(row[1], numbers), value(row[2], numbers))]

    def _lines(self, row, nothing, there):
        """The lines of the table for one equation."""
        def differences(numbers):
            return [one - other for one, other in self._apart(row, {**nothing, **numbers})]
        table, every = [], [differences({name: mp.mpf(1)}) for name in self.unknowns]
        for place, (alone, drawn) in enumerate(zip(differences({}), differences(there))):
            def of(numbers, at=place):
                return differences(numbers)[at]
            line = [each[place] - alone for each in every]
            size = max([abs(alone), 1, *map(abs, line)])
            if size > LARGEST ** 2:
                raise Untold("a number so large that 1 beside it is lost")
            line = [tidy(times, size) for times in line]
            if not any(line) and abs(alone) < ROUNDED * size:
                # What rounding leaves of 0 = 0, and no equation with no solution.
                alone = mp.mpc(0)
            if 0 in [*line, alone] and any(_has_a_power_to(self.letters, side) for side in row[1:]):
                self._no_less_than_rounding(of, line, size, NEAR if "'product'" in str(row) else LOST)
            made = alone + mp.fsum(times * there[name] for times, name in zip(line, self.unknowns))
            if abs(drawn - made) > NEAR * size * 1000:
                raise False_("it is answered, and is not linear")
            table.append(line + [-alone])
        return table

    def _no_less_than_rounding(self, of, line, size, least):
        """Untold where what an unknown is times, or what the sum is equal to, is no 0, and is less than what the numbers for
        the letters leave of one: at b = −417 it is so of 2^b, and at a = 13 of 1 over the product of 60 of a, which is any
        that is less than `least`."""
        with mp.workdps(2 * DIGITS):
            alone = of({})
            for times in [alone, *(of({name: mp.mpf(1)}) - alone for name, times in zip(self.unknowns, line) if times == 0)]:
                if mp.mpf(10) ** (20 - 2 * DIGITS) < abs(times) / size < least:
                    raise Untold("a number too small to tell")

    def _hold(self, at):
        """Holds the answer to the equations at numbers for the letters, and gives whether they show anything."""
        told = " at %s" % ", ".join("%s = %s" % (name, mp.nstr(at[name], 12)) for name in self.letters) if at else ""
        try:
            those = [place for place, case in enumerate(self.cases) if all(self._is_met(one, at) for one in case.get("where", []))]
        except Untold:
            return False
        if len(those) > 1:
            raise False_("two cases hold%s" % told)
        if not those and not self.others:
            raise False_("no case holds, and it is not said that others are left out%s" % told)
        try:
            table = self._table(at)
        except Untold:
            return False
        except NoValue:
            if those and self.cases[those[0]].get("failed") != "not-defined":
                raise False_("the equations have no value, and it is not said%s" % told) from None
            self.met.update(those)
            self.valueless = True
            return True
        inside, whole = _rank([line[:-1] for line in table]), _rank(table)
        if None not in (inside, whole) and (whole[0] < min(len(table), len(table[0])) or inside[0] < whole[0]):
            # A determinant of 1 among numbers of 10²¹ is as near to 0 as rounding leaves one that is 0.
            with mp.workdps(DIGITS):
                try:
                    table = self._table(at)
                except (NoValue, Untold):
                    return False
                inside, whole = _rank([line[:-1] for line in table]), _rank(table)
        if None in (inside, whole):
            # Numbers this near to where the rank is less show nothing.
            return False
        inside, whole = inside[0], whole[0]
        self.sizes.add("none" if whole > inside else "one" if inside == len(self.unknowns) else "no end")
        self.met.update(those)
        if not those:
            return True
        case, free = self.cases[those[0]], len(self.unknowns) - inside
        if "failed" in case:
            wanted = "no-solution" if whole > inside else "every-number" if not inside and self.has_every_number else None
            if case["failed"] != wanted:
                raise False_("%s is said, and there %s%s" % (case["failed"], "is %s" % wanted if wanted else "are solutions", told))
            return True
        if whole > inside:
            raise False_("a solution is given, and there is none%s" % told)
        if len(case["forms"]) != 1:
            raise False_("more than one form")
        self._solves(case["forms"][0]["expression"], at, free, told)
        return True

    def _values(self, form):
        """What a solution says that each unknown is."""
        solved = form[1:] if form[0] == "system" else [form]
        if [one[:2] for one in solved] != [["eq", name] for name in self.unknowns]:
            raise False_("not a value for each unknown in order")
        return [one[2] for one in solved]

    # Whether "every number is a solution" is what is said where each is.
    has_every_number = True

    def _under(self, _at, _size):
        """What a determinant of so many of the equations is to be times to be a polynomial in a letter."""
        return 1

    def _is_met(self, one, at):
        if one[0] not in RELATIONS:
            raise False_("a statement of another kind: %s" % (one,))
        try:
            left, right = (value(side, at) for side in one[1:])
        except NoValue:
            # What is said of a letter has no value where another is 0, as b/a: the case that asks it does not hold there.
            return False
        if isinstance(one[1], str) and 0 < abs(left) < NEAR:
            raise Untold("a number too small to tell")
        # A number that is small is not 0 for it: ln b is −221 at b = e^(−221), which is 10⁻⁹⁶.
        size = abs(right) if 0 < abs(right) < NEAR and not names(one[2]) else max(1, abs(left))
        return (abs(left - right) <= NEAR * size) == RELATIONS[one[0]]

    def _solves(self, form, at, free, told):
        solved = self._values(form)
        numbers = sorted(set().union(*map(_free, solved)))
        if numbers != list(range(1, len(numbers) + 1)):
            raise False_("the numbers left free are not counted from 1")
        if len(numbers) != free:
            raise False_("%d numbers are left free, and there are %d%s" % (len(numbers), free, told))
        found = []
        for index in range(len(numbers) + 2):
            # All 0, each alone 1, and drawn.
            put = {number: mp.mpf(index == number) if index <= len(numbers) else self._number() for number in numbers}
            try:
                there = [value(_put(one, put), at) for one in solved]
            except NoValue:
                raise False_("a solution has no value%s" % told) from None
            found.append(there)
            numbers_there = {**at, **dict(zip(self.unknowns, there))}
            for row in self.rows:
                for left, right in self._apart(row, numbers_there):
                    size = max(1, abs(left), abs(right), *map(abs, there))
                    if abs(left - right) > NEAR * size:
                        raise False_("a solution does not solve %s%s" % (row[1:], told))
        apart = [[one - none for one, none in zip(there, found[0])] for there in found[1:len(numbers) + 1]]
        if apart and (_rank(apart) or (len(numbers),))[0] < len(numbers):
            raise False_("two numbers left free give one solution%s" % told)


def _inside(part):
    """The letters in an integral, a sum, a product, a limit or a derivative that it does not run over."""
    if not isinstance(part, list) or part[0] in ("constant", "decimal"):
        return set()
    return names(part) if part[0] in RUNS or part[0] == "derivative" else set().union(*map(_inside, part[1:]))


def _has_a_power_to(letters, part):
    if not isinstance(part, list) or part[0] in ("constant", "decimal"):
        return False
    if part[0] == "product":
        # That of 60 of a is a to the power of 60.
        return not names(part).isdisjoint(letters)
    return part[0] in ("exp", "pow") and not names(part[-1]).isdisjoint(letters) or any(
        _has_a_power_to(letters, item) for item in part[1:])


def _free(part):
    """The numbers left free in a structure."""
    if not isinstance(part, list):
        return set()
    if part[0] == "free":
        return {part[1]}
    return set().union(*map(_free, part[1:]))


def _put(part, numbers):
    if not isinstance(part, list) or part[0] == "constant":
        return part
    return numbers[part[1]] if part[0] == "free" else [part[0], *(_put(item, numbers) for item in part[1:])]


def _rank(rows):
    """The rank of rows of numbers, each column and then each row first made to have 1 for its largest, in a tuple; or None
    where what is left on the way is neither far from 0 nor as near to it as the digits the numbers have. A column of
    numbers all as small as 2⁻¹²⁵ is no column of 0, and one smaller than rounding leaves shows nothing."""
    sizes = [max(map(abs, column)) or 1 for column in zip(*rows)]
    if any(size < ROUNDED for size in sizes):
        return None
    rows = [[entry / size for entry, size in zip(row, sizes)] for row in rows]
    rows = [[entry / max(map(abs, row)) for entry in row] for row in rows if any(row)]
    nothing, something = (NOTHING_THERE, SOMETHING_THERE) if mp.mp.dps >= DIGITS else (NOTHING, SOMETHING)
    count = 0
    while rows and rows[0]:
        size, place, column = max((abs(entry), place, column) for place, row in enumerate(rows)
                                  for column, entry in enumerate(row))
        if size <= nothing:
            break
        if size < something:
            return None
        pivot = rows.pop(place)
        rows = [[entry - row[column] / pivot[column] * beside for entry, beside in zip(row, pivot)] for row in rows]
        count += 1
    return (count,)


def _between(left, table, columns, right):
    """Sums of the rows of a table and of some of its columns, by what each is times in each."""
    sums = [[mp.fsum(row[column] * line[at] for column, line in zip(columns, right)) for at in range(len(right[0]))] for row in table]
    return [[mp.fsum(times * row[at] for times, row in zip(one, sums)) for at in range(len(right[0]))] for one in left]


def _determinant(rows):
    rows, found = [list(row) for row in rows], mp.mpc(1)
    for column in range(len(rows)):
        place = max(range(column, len(rows)), key=lambda row, at=column: abs(rows[row][at]))
        if rows[place][column] == 0:
            return mp.mpc(0)
        if place != column:
            rows[place], rows[column], found = rows[column], rows[place], -found
        found *= rows[column][column]
        for row in range(column + 1, len(rows)):
            times = rows[row][column] / rows[column][column]
            rows[row] = [entry - times * beside for entry, beside in zip(rows[row], rows[column])]
    return found


def _roots(places, values):
    """The real numbers at which the polynomial that has some values at some places is 0: Newton's differences, multiplied
    out. None of what is no polynomial of that degree is looked for."""
    count, table = len(places), list(values)
    for step in range(1, count):
        for place in range(count - 1, step - 1, -1):
            table[place] = (table[place] - table[place - 1]) / (places[place] - places[place - step])
    size = max(map(abs, table))
    if not size or abs(table[-1]) > size * mp.mpf(10) ** -90:
        return []
    polynomial = [mp.mpc(0)]
    for place in range(count - 1, -1, -1):
        shifted = [mp.mpc(0), *polynomial]
        polynomial = [one - places[place] * other for one, other in zip(shifted, [*polynomial, mp.mpc(0)])]
        polynomial[0] += table[place]
    while polynomial and abs(polynomial[-1]) <= size * mp.mpf(10) ** -90:
        polynomial.pop()
    if len(polynomial) < 2:
        return []
    try:
        found = mp.polyroots(polynomial[::-1], maxsteps=300, extraprec=600)
    except mp.libmp.libhyper.NoConvergence:
        return []
    return [_snapped(root.real) for root in _together(found) if abs(root.imag) < mp.mpf(10) ** -35 and abs(root) < LARGEST]


def _together(roots):
    """Roots, those that are together as one: a root that is one five times over is found as five about it, each with a
    fifth of the digits, and their mean has them all."""
    groups = []
    for root in map(mp.mpc, roots):
        near = next((group for group in groups if abs(group[0] - root) < TOGETHER * max(1, abs(root))), None)
        if near is None:
            groups.append([root])
        else:
            near.append(root)
    return [mp.fsum(group) / len(group) for group in groups]


def _snapped(number):
    """A number that is a fraction of a small denominator to 30 digits, as that."""
    for under in range(1, 61):
        near = mp.nint(number * under)
        if abs(number * under - near) < mp.mpf(10) ** -30:
            return near / under
    return number
