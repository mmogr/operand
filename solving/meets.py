"""Whether an answer to polynomial equations in several unknowns is right, by none of the engine's code.

The equations are read as typed into polynomials with fractions for coefficients, and what is divided by beside them. How
many solutions there are is then told in two ways:

- by resultants (`_Counted`), with whole numbers modulo a prime of 61 binary digits. The unknowns are first put as sums of
  others, drawn. One other at a time is then left out: Sylvester's determinant is worked out at many numbers for the rest.
  What is left is a polynomial in one, whose roots are what that one is at the solutions, so how many different ones it has
  is how many solutions there are. Where it is 0 there is no end of them. Where that is more than is worked out, there is
  no end of them where there is one at a number drawn for a sum of the unknowns. A draw may be one at which two solutions have one
  root, or the prime divide what it should not, about once in 10¹⁵.
- by Newton's steps from many numbers drawn, to 70 digits: each solution they come to is to be in the answer.

Each solution that is given is put into the equations as typed (values.py). One given by decimals is to be, digit by digit,
what Newton's steps from it come to; where they do not settle, as at a solution that is one several times over, each of its
numbers is held to the roots of a polynomial that is worked out in whole numbers, where there are two unknowns.

Where there is no end of solutions, and families of them are given, spread.py judges those.
"""

import itertools
import random
from fractions import Fraction

import mpmath as mp

from . import ranks, spread
from .ranks import False_, Verdict
from .values import NoValue, Unread, names, value

PRIME = 2 ** 61 - 1
SEED = 604
# How near 0 what is beside 1 is to be to be it, the digits that is asked with, and the digits an answer's decimals have.
# With no more than 120 digits values.py takes what is 10⁻³⁸ of what it is made from for 0, and solutions may be as close.
NEAR, DIGITS, GIVEN = mp.mpf(10) ** -90, 140, 30
# Newton's steps: how many starts there are for each unknown, how many steps from one, and how small the last is.
STARTS, STEPS, SETTLED = 40, 60, mp.mpf(10) ** -70
# How far what they come to is let be from a number that is exact: solutions that are together take digits.
LOST = mp.mpf(10) ** -50
# The most that the numbers at which determinants are worked out come to, times the cube of their size.
MOST_WORK = 30_000_000
HIGHEST = 40
# What is said of the solutions where no list is given.
NO_END, NOT_DEFINED = "no-end-of-solutions", "not-defined"
SAID = (NO_END, NOT_DEFINED)


class NotRead(Exception):
    """The equations are no polynomials with fractions for coefficients."""


def judged(asked, unknowns, reply):
    """The verdict on a decoded reply to a structure asked of some unknowns. `sizes` is how many solutions there are."""
    with mp.workdps(DIGITS):
        is_for_ranks = _is_for_ranks(asked, unknowns)
    if is_for_ranks:
        return ranks.judged(asked, unknowns, reply)
    if reply.get("failed") in SAID:
        reply = {"cases": [{"failed": reply["failed"]}]}
    if "failed" in reply:
        return Verdict("refused", reply["failed"])
    try:
        with mp.workdps(DIGITS):
            return Verdict("right", "", 0, "others" in reply, (_Judge(asked, unknowns, reply).verdict(),))
    except False_ as wrong:
        return Verdict("false", str(wrong), others="others" in reply)
    except Unread as error:
        return Verdict("unjudged", "%s" % error)


def _is_for_ranks(asked, unknowns):
    """Whether a structure is linear, or is no polynomials with fractions for coefficients: linear ones are then answered."""
    try:
        read = _Read(asked[1:] if asked[0] == "system" else [asked], unknowns)
    except NotRead:
        return True
    except (NoValue, Unread):
        return False
    return not read.under and max(map(_degree, read.equations)) < 2


# A polynomial is a dictionary of how many times each product of the unknowns, by its powers, there is.

def _plus(one, other, by=1):
    found = dict(one)
    for powers, times in other.items():
        found[powers] = found.get(powers, 0) + by * times
        if not found[powers]:
            del found[powers]
    return found


def _by(one, other):
    found = {}
    for first, times in one.items():
        for second, more in other.items():
            powers = tuple(map(sum, zip(first, second)))
            found[powers] = found.get(powers, 0) + times * more
    if len(found) > 5000:
        raise Unread("a product of too many terms")
    return {powers: times for powers, times in found.items() if times}


def _degree(one):
    return max(map(sum, one), default=0)


def _over(one, other):
    """A polynomial over another where that divides it, or None."""
    found, last = {}, max(other)
    while one:
        first = max(one)
        powers = tuple(high - low for high, low in zip(first, last))
        if min(powers) < 0:
            return None
        found[powers] = one[first] / other[last]
        one = _plus(one, _by({powers: found[powers]}, other), -1)
    return found


class _Read:
    """The equations as polynomials that are each to be 0, and those that are not to be."""

    def __init__(self, rows, unknowns):
        self.unknowns, self.under = unknowns, []
        self.none = (0,) * len(unknowns)
        self.equations = []
        for _, left, right in rows:
            (one, below), (other, beside) = self.of(left), self.of(right)
            self.equations.append(_plus(_by(one, beside), _by(other, below), -1))
        # What is divided by may be left out of what is to be 0.
        for under in self.under:
            for place, one in enumerate(self.equations):
                while one and (less := _over(one, under)) is not None:
                    self.equations[place] = one = less

    def of(self, part):
        """A part as a polynomial over another."""
        one = {self.none: Fraction(1)}
        if part in self.unknowns:
            return {tuple(int(name == part) for name in self.unknowns): Fraction(1)}, one
        if not names(part) & set(self.unknowns):
            number = self.number(part)
            return {self.none: number} if number else {}, one
        head, *parts = part
        if head == "add":
            over, under = {}, one
            for top, bottom in map(self.of, parts):
                over, under = (_plus(over, top), under) if bottom == under else (
                    _plus(_by(over, bottom), _by(top, under)), _by(under, bottom))
            return over, under
        if head == "mul":
            over, under = one, one
            for top, bottom in map(self.of, parts):
                over, under = _by(over, top), _by(under, bottom)
            return over, under
        if head == "div":
            (over, under), (top, bottom) = map(self.of, parts)
            self.not_nothing(top)
            return _by(over, bottom), _by(under, top)
        if head == "pow":
            power = self.number(parts[1]) if not names(parts[1]) else None
            if power is not None and power.denominator == 1 and abs(power) <= HIGHEST:
                over, under = self.of(parts[0])
                if power < 0:
                    self.not_nothing(over)
                    over, under = under, over
                found = one, one
                for _ in range(abs(int(power))):
                    found = _by(found[0], over), _by(found[1], under)
                return found
        raise NotRead

    def not_nothing(self, one):
        if not one:
            raise NoValue
        if set(one) != {self.none} and one not in self.under:
            self.under.append(one)

    def number(self, part):
        if isinstance(part, int):
            return Fraction(part)
        if isinstance(part, list) and part[0] == "decimal":
            return Fraction(part[1], 10 ** part[2])
        if names(part):
            raise NotRead
        if isinstance(part, list) and part[0] == "div":
            over, under = map(self.number, part[1:])
            if not under:
                raise NoValue
            return over / under
        found = value(part, {})
        # A number that looks like no fraction and is one to some 100 digits.
        near = Fraction(int(mp.nint(found.real * mp.mpf(10) ** 100)), 10 ** 100).limit_denominator(10 ** 30)
        if abs(found - mp.mpf(near.numerator) / near.denominator) > NEAR * max(1, abs(found)):
            raise NotRead
        return near


class _Counted:
    """How many solutions some polynomials have, or None where there is no end of them."""

    def __init__(self, draws):
        self.draws = draws

    def of(self, equations, count, is_cut=False):
        """How many. Where `is_cut`, of those alone at which one sum of the unknowns, drawn, is a number, drawn: there is
        one or more of those where there is no end of solutions, and there is none where there is."""
        those = [self._turned(one, count) for one in equations if one]
        if is_cut:
            number, count = self.draws.randrange(PRIME), count - 1
            cut = []
            for one in those:
                found = {}
                for (*powers, last), times in one.items():
                    found[tuple(powers)] = (found.get(tuple(powers), 0) + times * pow(number, last, PRIME)) % PRIME
                cut.append(_modulo(found))
            those = [one for one in cut if one]
        while True:
            if any(_degree(one) == 0 for one in those):
                return 0
            if count == 1:
                break
            if len(those) < 2:
                return None
            those = [one for one in self._less(those, count) if one]
            count -= 1
        if not those:
            return None
        found = []
        for one in those:
            row = [one.get((power,), 0) for power in range(_degree(one), -1, -1)]
            found = _shared(found, row) if found else row
        slope = [times * power % PRIME for times, power in zip(found, range(len(found) - 1, 0, -1))]
        return len(found) - len(_shared(found, slope)) if len(found) > 1 else 0

    def _turned(self, one, count):
        """A polynomial with a sum of others, drawn, in place of each unknown."""
        if not hasattr(self, "table") or len(self.table) != count:
            self.table = [[self.draws.randrange(1, PRIME) for _ in range(count)] + [self.draws.randrange(1, PRIME)]
                          for _ in range(count)]
        sums = [{tuple(int(at == place) for at in range(count)): times for place, times in enumerate(row[:-1])}
                | {(0,) * count: row[-1]} for row in self.table]
        powers = [[{(0,) * count: 1}] for _ in sums]
        found = {}
        for product, times in one.items():
            made = {(0,) * count: times.numerator * pow(times.denominator, -1, PRIME) % PRIME}
            for place, power in enumerate(product):
                while len(powers[place]) <= power:
                    powers[place].append(_modulo(_by(powers[place][-1], sums[place])))
                made = _modulo(_by(made, powers[place][power]))
            found = _modulo(_plus(found, made))
        return found

    def _less(self, those, count):
        """Polynomials without the last letter that are all 0 where, for some number for it, those are."""
        first, *others = sorted(those, key=_degree)
        for step in range(1 if count == 2 and len(others) == 1 else count):
            times = [self.draws.randrange(1, PRIME) for _ in others]
            other = {}
            for one, by in zip(others, times):
                other = _modulo(_plus(other, one, by))
            yield self._resultant(first, other, count - 1)

    def _resultant(self, one, other, left):
        """Sylvester's determinant of two in their last letter, as a polynomial in the others."""
        if not other:
            return {}
        size = _degree(one) + _degree(other)
        most = _degree(one) * _degree(other)
        if (most + 1) ** left * size ** 3 > MOST_WORK:
            raise Unread("more than is counted")
        found = {at: _determinant(_sylvester(_at(one, at), _at(other, at)))
                 for at in itertools.product(range(most + 1), repeat=left)}
        for place in range(left):
            made = {}
            for at in {at[:place] + at[place + 1:] for at in found}:
                line = _through([found[at[:place] + (number,) + at[place:]] for number in range(most + 1)])
                made.update({at[:place] + (power,) + at[place:]: times for power, times in enumerate(line)})
            found = made
        return {powers: times for powers, times in found.items() if times}


def _modulo(one):
    return {powers: times % PRIME for powers, times in one.items() if times % PRIME}


def _at(one, numbers):
    """What the powers of the last letter are times, at numbers for the others, the highest first."""
    found = [0] * (_degree(one) + 1)
    for (*powers, last), times in one.items():
        for number, power in zip(numbers, powers):
            times = times * pow(number, power, PRIME) % PRIME
        found[last] += times
    return [times % PRIME for times in reversed(found)]


def _sylvester(one, other):
    size = len(one) + len(other) - 2
    return [[0] * place + row + [0] * (size - place - len(row))
            for row, count in ((one, len(other) - 1), (other, len(one) - 1)) for place in range(count)]


def _determinant(rows):
    found = 1
    for column in range(len(rows)):
        place = next((place for place in range(column, len(rows)) if rows[place][column]), None)
        if place is None:
            return 0
        if place != column:
            rows[place], rows[column], found = rows[column], rows[place], -found
        found = found * rows[column][column] % PRIME
        under = pow(rows[column][column], -1, PRIME)
        for row in range(column + 1, len(rows)):
            if rows[row][column]:
                times = rows[row][column] * under % PRIME
                rows[row] = [(entry - times * beside) % PRIME for entry, beside in zip(rows[row], rows[column])]
    return found % PRIME


def _through(values):
    """What the powers are times in the polynomial that has some values at 0, 1, 2 and on."""
    table = list(values)
    for step in range(1, len(table)):
        under = pow(step, -1, PRIME)
        for place in range(len(table) - 1, step - 1, -1):
            table[place] = (table[place] - table[place - 1]) * under % PRIME
    found = [0] * len(table)
    for place in range(len(table) - 1, -1, -1):
        found = [((found[power - 1] if power else 0) - place * found[power]) % PRIME for power in range(len(found))]
        found[0] = (found[0] + table[place]) % PRIME
    return found


def _shared(one, other):
    """The highest polynomial that divides two of one letter."""
    while other and any(other):
        while not other[0]:
            other = other[1:]
        one = list(one)
        under = pow(other[0], -1, PRIME)
        for place in range(len(one) - len(other) + 1):
            times = one[place] * under % PRIME
            for at, beside in enumerate(other):
                one[place + at] = (one[place + at] - times * beside) % PRIME
        rest = one[max(0, len(one) - len(other) + 1):]
        while rest and not rest[0]:
            rest = rest[1:]
        one, other = other, rest
    return one


def counted(read, draws, is_cut=False):
    """How many solutions the equations read have, or None where there is no end of them; or as many as _Counted.of says."""
    count, counting = len(read.unknowns), _Counted(draws)
    if not read.under:
        return counting.of(read.equations, count, is_cut)
    under = {read.none: Fraction(1)}
    for one in read.under:
        under = _by(under, one)
    whole = counting.of(read.equations, count, is_cut)
    if whole is not None:
        return whole - counting.of([*read.equations, under], count, is_cut)
    # With one more unknown, 1 over what is divided by.
    more = [{(*powers, 0): times for powers, times in one.items()} for one in read.equations]
    last = _plus({(*powers, 1): times for powers, times in under.items()}, {(0,) * (count + 1): Fraction(1)}, -1)
    return counting.of([*more, last], count + 1, is_cut)


class _Judge:
    def __init__(self, asked, unknowns, reply):
        self.rows = asked[1:] if asked[0] == "system" else [asked]
        self.unknowns, self.reply, self.draws = unknowns, reply, random.Random(SEED)

    def verdict(self):
        """How many solutions there are, where the answer has them all."""
        cases = self.reply["cases"]
        if len(cases) != 1 or "where" in cases[0] or "others" in self.reply:
            raise False_("not one case that is all of the answer")
        said, = cases
        try:
            self.read = _Read(self.rows, self.unknowns)
        except NoValue:
            if said.get("failed") == NOT_DEFINED:
                return "no value"
            raise False_("the equations have no value, and it is not said") from None
        try:
            self.count = counted(self.read, self.draws)
        except Unread:
            self.count = "not told"
        if "failed" in said:
            wanted = {"no-solution": 0, NO_END: None}
            if said["failed"] == "no-solution" and self.count == "not told" and not self._come_to():
                raise Unread("whether there is no solution")
            if said["failed"] == NO_END and self.count == "not told" and counted(self.read, self.draws, True) != 0:
                return "no end"
            if said["failed"] not in wanted or wanted[said["failed"]] != self.count:
                raise False_("%s is said, and there are %s" % (said["failed"], self.count))
            return "no end" if self.count is None else self.count
        if len(said["forms"]) != 1:
            raise False_("more than one form")
        form = said["forms"][0]
        lines = form["expression"][1:] if form["expression"][0] == "list" else [form["expression"]]
        if any("['free', " in str(line) for line in lines):
            if self.count not in (None, "not told"):
                raise False_("a number is left free, and there are %s" % self.count)
            if form["approximate"] != ("'decimal'" in str(form)):
                raise False_("whether it is rounded is not as is said")
            try:
                why = spread.wrong(self.rows, self.unknowns, lines, self.draws)
            except spread.NotTold:
                raise Unread("a free number that no unknown is") from None
            if why:
                raise False_(why)
            return "families"
        self._holds(form["expression"], form["approximate"])
        return len(self.given)

    def _holds(self, form, is_rounded):
        lines = form[1:] if form[0] == "list" else [form]
        if self.count != "not told" and len(lines) != self.count:
            raise False_("%d solutions are given, and there are %s" % (len(lines), "no end of them" if self.count is None else self.count))
        if is_rounded != ("'decimal'" in str(form)):
            raise False_("whether it is rounded is not as is said")
        self.given = [self._numbers(line) for line in lines]
        for place, one in enumerate(self.given):
            if any(_is_one(one, other) for other in self.given[:place]):
                raise False_("a solution is given twice")
        for line, at in zip(lines, self.given):
            self._solves(line, at)
        order = [(any(one.imag for one in at), [(one.real, one.imag) for one in at]) for at in self.given]
        for one, other in zip(order, order[1:]):
            if one[0] > other[0]:
                raise False_("one that is not real is before one that is")
            first = next((pair for pair in zip(one[1], other[1]) if not _is_one([mp.mpc(*pair[0])], [mp.mpc(*pair[1])])), None)
            if one[0] == other[0] and first and (
                    first[0][1] > first[1][1] if _is_one([mp.mpc(first[0][0])], [mp.mpc(first[1][0])]) else first[0][0] > first[1][0]):
                raise False_("the solutions are not in order")
        for at in self._come_to():
            if not any(_is_one(at, other, GIVEN - 5) for other in self.given):
                raise False_("there is one more, at %s" % [mp.nstr(one, 12) for one in at])

    def _numbers(self, line):
        solved = line[1:] if line[0] == "system" else [line]
        if [one[:2] for one in solved] != [["eq", name] for name in self.unknowns]:
            raise False_("not a value for each unknown in order")
        try:
            return [value(one[2], {}) for one in solved]
        except NoValue:
            raise False_("a solution has no value") from None

    def _solves(self, line, at):
        """Holds a solution to the equations as typed."""
        there = dict(zip(self.unknowns, at))
        solved = line[1:] if line[0] == "system" else [line]
        is_rounded = any("'decimal'" in str(one) for one in solved)
        if is_rounded:
            fine = self._settled(at)
            if fine is None:
                self._by_one_unknown(at)
                return
            for one, other, part in zip(at, fine, solved):
                exact = "'decimal'" not in str(part)
                for own, wanted in ((one.real, other.real), (one.imag, other.imag)):
                    # Half of one in the last digit that is given, and nothing of what is exact.
                    last = 0 if exact or not wanted else mp.mpf(10) ** (mp.floor(mp.log10(abs(wanted))) + 1 - GIVEN)
                    if abs(own - wanted) > LOST + last / 2:
                        raise False_("%s is given for what is %s" % (mp.nstr(own, 35), mp.nstr(wanted, 35)))
            there = dict(zip(self.unknowns, fine))
        for _, one, other in self.rows:
            try:
                left, right = value(one, there), value(other, there)
            except NoValue:
                raise False_("an equation has no value at a solution") from None
            size = max([1, abs(left), abs(right), *map(abs, at)])
            if abs(left - right) > (LOST if is_rounded else mp.mpf(10) ** -75) * size:
                raise False_("a solution does not solve %s" % [one, other])

    def _by_one_unknown(self, at):
        """Holds each number of a solution to the roots of what the equations come to without the other unknown, and all of it
        to the equations by as many digits as it has."""
        those = [one for one in self.read.equations if one]
        if any(abs(_value(one, at)) > mp.mpf(10) ** (8 - GIVEN) * _size(one, at) for one in those):
            raise False_("a solution does not solve the equations")
        if len(self.unknowns) != 2 or len(those) != 2 or any(_degree(one) > 8 for one in those):
            raise Unread("a solution several times over in decimals")
        for place, number in enumerate(at):
            roots = _roots_alone(those, place)
            if not any(abs(number - root) <= mp.mpf(10) ** (1 - GIVEN) * abs(root) for root in roots):
                raise False_("%s is no root of what is without the other unknown" % mp.nstr(number, 35))

    def _settled(self, at):
        """What Newton's steps come to from a solution, or None where they do not settle quickly."""
        fine, those = list(at), self._square()
        for _ in range(8):
            step = _step(those, fine)
            if step is None:
                return None
            fine = [one - by for one, by in zip(fine, step)]
            size = max(map(abs, step)) / max(1, *map(abs, fine))
            if size < SETTLED:
                return [mp.mpc(one.real, 0 if abs(one.imag) < SETTLED * max(1, abs(one)) else one.imag) for one in fine]
            if size > mp.mpf(10) ** -10:
                return None
        return None

    def _square(self):
        """As many polynomials as unknowns, each a sum of all where there are more."""
        those, count = [one for one in self.read.equations if one], len(self.unknowns)
        if len(those) == count:
            return those
        made = []
        for _ in range(count):
            found = {}
            for one in those:
                found = _plus(found, one, self.draws.randint(1, 30))
            made.append(found)
        return made

    def _come_to(self):
        """The solutions that Newton's steps come to from numbers drawn."""
        those, found = self._square(), []
        if len(those) < len(self.unknowns):
            return []
        with mp.workdps(20):
            starts = [[mp.mpc(self.draws.gauss(0, 1), self.draws.choice((0, 1)) * self.draws.gauss(0, 1))
                       * 10 ** self.draws.uniform(-1, 1.3) for _ in self.unknowns] for _ in range(STARTS * len(self.unknowns))]
        rough = [[(powers, complex(times)) for powers, times in one.items()] for one in those]
        for start in starts:
            at = _rough(rough, [complex(one) for one in start])
            if at is None or any(_is_one(at, other, 9) for other in found):
                continue
            fine = self._settled([mp.mpc(one) for one in at])
            if fine is None or any(abs(_value(one, fine)) > mp.mpf(10) ** -40 * _size(one, fine)
                                   for one in self.read.equations if one):
                continue
            if all(abs(_value(one, fine)) > mp.mpf(10) ** -35 * _size(one, fine) for one in self.read.under):
                found.append(fine)
        return found


def _is_one(one, other, digits=GIVEN + 200):
    """Whether two solutions are one to some digits, or to all that they are worked out to."""
    least = max(mp.mpf(10) ** -digits, mp.mpf(10) ** (10 - DIGITS))
    return all(abs(first - second) <= least * max(1, abs(first)) for first, second in zip(one, other))


def _value(one, at):
    return mp.fsum(mp.fprod([mp.mpf(times.numerator) / times.denominator, *(number ** power for number, power in zip(at, powers))])
                   for powers, times in one.items())


def _size(one, at):
    return mp.fsum(abs(mp.fprod([mp.mpf(times.numerator) / times.denominator, *(number ** power for number, power in zip(at, powers))]))
                   for powers, times in one.items()) + 1


def _slopes(one, count):
    found = []
    for place in range(count):
        found.append({powers[:place] + (powers[place] - 1,) + powers[place + 1:]: times * powers[place]
                      for powers, times in one.items() if powers[place]})
    return found


def _step(those, at):
    """Newton's step, or None where the slopes are near to have no inverse."""
    rows = [[*(_value(one, at) for one in _slopes(own, len(at))), _value(own, at)] for own in those]
    for column in range(len(rows)):
        place = max(range(column, len(rows)), key=lambda row, column=column: abs(rows[row][column]))
        rows[place], rows[column] = rows[column], rows[place]
        if rows[column][column] == 0:
            return None
        rows[column] = [entry / rows[column][column] for entry in rows[column]]
        rows = [row if place == column else [entry - row[column] * beside for entry, beside in zip(row, rows[column])]
                for place, row in enumerate(rows)]
    return [row[-1] for row in rows]


def _rough(those, at):
    """Newton's steps in the machine's numbers, or None where they do not settle."""
    count = len(at)
    for _ in range(STEPS):
        rows = []
        try:
            for one in those:
                row = [0j] * (count + 1)
                for powers, times in one:
                    made = [number ** power for number, power in zip(at, powers)]
                    whole = times
                    for part in made:
                        whole *= part
                    row[count] += whole
                    for place, power in enumerate(powers):
                        if power:
                            part = times * power * at[place] ** (power - 1)
                            for other, beside in enumerate(made):
                                part *= beside if other != place else 1
                            row[place] += part
                rows.append(row)
            for column in range(count):
                place = max(range(column, count), key=lambda row, column=column: abs(rows[row][column]))
                rows[place], rows[column] = rows[column], rows[place]
                rows[column] = [entry / rows[column][column] for entry in rows[column]]
                for row in range(count):
                    if row != column:
                        rows[row] = [entry - rows[row][column] * beside for entry, beside in zip(rows[row], rows[column])]
        except (OverflowError, ZeroDivisionError):
            return None
        at = [one - row[count] for one, row in zip(at, rows)]
        if not all(abs(one) < 1e12 for one in at):
            return None
        if max(abs(row[count]) for row in rows) < 1e-12 * max(1, *map(abs, at)):
            return at
    return None


def _roots_alone(those, place):
    """The roots of the resultant of two polynomials in two unknowns, in the unknown at a place, without those that are
    one twice."""
    one, other = ([{powers[place]: times for powers, times in own.items() if powers[1 - place] == power}
                   for power in range(max(powers[1 - place] for powers in own), -1, -1)] for own in those)
    most = _degree(those[0]) * _degree(those[1])
    numbers = [Fraction(number) for number in range(-(most // 2), most // 2 + 2)]
    values = []
    for number in numbers:
        rows = _sylvester(*([sum((times * number ** power for power, times in part.items()), Fraction(0)) for part in own]
                            for own in (one, other)))
        found = Fraction(1)
        for column in range(len(rows)):
            row = next((row for row in range(column, len(rows)) if rows[row][column]), None)
            if row is None:
                found = Fraction(0)
                break
            if row != column:
                rows[row], rows[column], found = rows[column], rows[row], -found
            found *= rows[column][column]
            for row in range(column + 1, len(rows)):
                times = rows[row][column] / rows[column][column]
                if times:
                    rows[row] = [entry - times * beside for entry, beside in zip(rows[row], rows[column])]
        values.append(found)
    for step in range(1, len(values)):
        for at in range(len(values) - 1, step - 1, -1):
            values[at] = (values[at] - values[at - 1]) / (numbers[at] - numbers[at - step])
    found = [Fraction(0)] * len(values)
    for at in range(len(values) - 1, -1, -1):
        found = [(found[power - 1] if power else 0) - numbers[at] * found[power] for power in range(len(found))]
        found[0] += values[at]
    while found and not found[-1]:
        found.pop()
    if not found:
        raise Unread("no polynomial in one unknown alone")
    found = _without_twice(found[::-1])
    if len(found) == 1:
        return []
    return mp.polyroots([mp.mpf(one.numerator) / one.denominator for one in found], maxsteps=500, extraprec=2000)


def _without_twice(one):
    """A polynomial over what it shares with its slope, the highest power first."""
    slope = [times * power for times, power in zip(one, range(len(one) - 1, 0, -1))]
    shared, other = one, slope
    while any(other):
        shared, other = other, _divided(shared, other)[1]
        while other and not other[0]:
            other = other[1:]
        other = [times / other[0] for times in other]
    return _divided(one, shared)[0]


def _divided(one, other):
    one, found = list(one), []
    for place in range(len(one) - len(other) + 1):
        times = one[place] / other[0]
        found.append(times)
        for at, beside in enumerate(other):
            one[place + at] -= times * beside
    return found, one[len(found):]
