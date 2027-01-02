"""Holds what an integral from one number to another comes to to the integral
worked out in numbers. SymPy takes another name in it for a number above 0: for
√(x² + a²) from 0 to 1 it gives what is minus the integral where a is below 0.
And with no other name in it it can take a logarithm past its cut as it puts
the ends in: for ln x/(x + 5) from 0 to 5 it gives a number with an imaginary
part, which the integral of a line that is real has not. One with no name is
held to the one integral it is of.

The names are given numbers on both sides of 0, for each choice of sides
(check.sides). Each name is on each of four scales, from a hundredth of the
size of the ends to sixteen times it (SCALES), and is then given one that puts
between the ends a place that can be read off the line (`_places`): where
something of the first or the second degree in the variable is 0, as what is
divided by at a pole, or turns, as at the middle of a normal curve. At each
the line is worked out in doubles as the app reads it, as a curve's heights are
(sample.py), and integrated by Gauss's rule of five points (`area`): of each
part and of its two halves, and of the halves' halves, until the two agree. So
a kink, and a root of 0 at an end, is halved down to. A pole, and a line that
swings for ever, does not come to agree, and there nothing is told.

A line that is not real all the way, as √(6 − 5x) from 1 to 2, is integrated by the same rule in complex numbers
along the same real numbers, cut where it may break. That has no antiderivative in it, so an answer is right where it
is the same whatever the antiderivative it is made of does on the way. One that is far smaller than the line's size is
asked for closer (`_closer`).

With letters an answer may be right for some and not for others, as one with ln(p − x) in it is where p is not between
the ends. What parts its values is where a break of the line or of an antiderivative comes to an end, or two of them
come together, and where the answer has a break itself (jumps.edges). Each letter is given a number near each end of
every stretch between two of those that are next to one another, and near the outermost and far past it, with
each other letter in the middle of every stretch of its own (`_in_each_stretch`).

An answer is said not to be the integral only where both numbers are known well
enough to say so (`_differs`): the integral of finer parts, of a line whose
doubles are its values, and the answer worked out with more digits until it
settles. Two values of erf near 1 can be 10⁻¹⁶⁷ apart, which no 50 digits show.

It is a check at points, and no proof: an answer that is wrong only in a
stretch of a name's values that no number tried is in is not seen to be, nor is
a pole at a place that is not read off the line.
"""

import sympy

from . import build, check, decide, jumps, pieces, rows, sample, searches, write
from .sentences import Failed

# What an answer is found to be: the integral at each point; not it at one; the integral at each point where the
# numbers settled, with one where they did not; and nothing told.
HELD, WRONG, PARTLY, UNTOLD = "held", "wrong", "partly", "untold"
# Gauss's rule of five points for an integral from −1 to 1: where each is, and its weight.
_NEAR, _FAR = ((5 + side * 2 * (10 / 7) ** 0.5) ** 0.5 / 3 for side in (-1, 1))
_HEAVY, _LIGHT = ((322 + side * 13 * 70 ** 0.5) / 900 for side in (1, -1))
RULE = ((0.0, 128 / 225), (_NEAR, _HEAVY), (-_NEAR, _HEAVY), (_FAR, _LIGHT), (-_FAR, _LIGHT))
# How many parts a stretch is begun from, how often one is halved, and how many are worked out at most; and the
# first and the last of these where a difference is to be made sure of, with parts that narrow to each end.
FIRST, DEEPEST, MOST_PARTS = 8, 60, 600
FINE, MOST_FINE, NARROWEST = 64, 3000, 20
# How near a part and its two halves are to be, and the answer and the integral, against the integral of the
# line's size; and what is too small for doubles to say anything of.
SETTLED, CLOSE, LEAST = 1e-8, 1e-5, 1e-280
# Once a part has been halved DEEP times it is so narrow that x may round to a pole or a root: it is halved no
# more where the line's size there is no more than SLIGHT of the whole, or ten times that where x does. One
# narrower than NARROW of x is as good as one double, over which a pole is as flat as any line.
DEEP, SLIGHT, NARROW = 20, 1e-5, 1e-14
# The digits an answer that differs is worked out with, at most, until two of them agree.
MORE_DIGITS = (500, 2000)
# What the size of the ends is multiplied by for a name's scale, and a half to twice that is what it is given.
SCALES = (1, 1 / 8, 8, 1 / 64)
# How many points are tried at most for each choice of sides, how often a scale at which the line is too large or
# too small, or nothing is told, is tried, and at how many the line is to be real for each choice.
TRIES, MOST_PASSED, ON_EACH = 32, 2, 2
# Of how many places of the line a name is given a number for, and how far along from one end to the other the
# place is put: between them, and outside where the line is real nowhere else.
MOST_PLACES, INSIDE, OUTSIDE = 3, (0.35,), (-0.15, 1.15)
# How many parts an answer may have to be worked out at points: one of 10,649 took 2.6 s at each, and of 2,124 0.06.
LONGEST = 4000
INFINITE, INFINITIES = float("inf"), (sympy.oo, -sympy.oo)
# Where an integral is no more than SMALL of the size of its line, how near its halves and an answer are to be to it.
SMALL, CLOSER = 1e-3, (1e-11, 1e-9)
# How many places of what may break a row of a letter's values is looked at for, how many values are in it, and how far
# into a stretch it is given a number from each end, against the stretch.
MOST_EDGES, ROW, NEAR_AN_END = 24, 19, 0.06
# How many points at which the line is not real are tried on each side, beside those in each stretch.
MOST_NOT_REAL = 6
SIDES = {1: (0.0, INFINITE), -1: (-INFINITE, 0.0)}


class Untold(Exception):
    """The halves did not come to agree: the line has a pole, or swings."""


class _Rounded(Untold):
    """x, or what is worked out at it, rounds to a pole or a root."""


class Beyond(Exception):
    """The line, or its integral, is too large or too small for doubles."""


def area(line, low, high, cuts=(), fine=False, settled=SETTLED, deepest=DEEPEST):
    """The integral of `line`, a function of a double, from `low` to `high`, either of which may be infinite,
    and that of its size. `cuts` are where it may have a kink, a pole or a peak. One of sample.NO_VALUE where the
    line has no real value at a point it is worked out at, Beyond where it has one too large, and Untold where the
    halves do not come to agree. Where `fine`, it is begun from many more parts, narrower towards each cut and end:
    a peak that is narrow beside the ends is otherwise passed by. `settled` is how near a part and its two halves are
    to be, and `deepest` how often one is halved."""
    if low > high:
        value, size = area(line, high, low, cuts, fine, settled, deepest)
        return -value, size
    if low == -INFINITE and high == INFINITE:
        return tuple(map(sum, zip(area(line, low, 0.0, cuts, fine, settled, deepest),
                                  area(line, 0.0, high, cuts, fine, settled, deepest))))
    if low == -INFINITE or high == INFINITE:
        # With 1/t − 1 for how far x is past the end that is a number, for t from 0 to 1.
        end, way = (low, 1) if high == INFINITE else (high, -1)
        try:
            return area(lambda t: line(end + way * (1 / t - 1)) / t ** 2, 0.0, 1.0,
                        [1 / (1 + way * (cut - end)) for cut in cuts if low < cut < high], fine, settled, deepest)
        except Beyond:
            # It grows for ever.
            raise Untold from None

    def height(x, half, deep):
        try:
            return line(x)
        except (ValueError, ZeroDivisionError):
            if deep < DEEP:
                # Raised again where the line is not real beside it either, and so not at this point alone.
                line(x - half / 1000)
                line(x + half / 1000)
            raise _Rounded from None

    def part(start, end, deep=0):
        middle, half = (start + end) / 2, (end - start) / 2
        values = [weight * height(middle + half * place, half, deep) for place, weight in RULE]
        size = half * sum(map(abs, values))
        if not size < INFINITE:
            raise Beyond
        return start, end, half * sum(values), size

    edges = sorted({low, high, *(cut for cut in cuts if low < cut < high)})
    pending = [(part(*ends), 0) for start, end in zip(edges, edges[1:]) for ends in _parts(start, end, fine)]
    whole, total, size, count = sum(first[3] for first, _ in pending), 0.0, 0.0, 0
    while pending:
        (start, end, value, own), deep = pending.pop()
        count += 1
        if deep >= DEEP and own <= SLIGHT * whole:
            total, size = total + value, size + own
            continue
        if count > (MOST_FINE if fine else MOST_PARTS) or deep > deepest:
            raise Untold
        try:
            if end - start <= NARROW * max(abs(start), abs(end)):
                raise _Rounded
            halves = part(start, (start + end) / 2, deep + 1), part((start + end) / 2, end, deep + 1)
        except _Rounded:
            if own > 10 * SLIGHT * whole:
                raise
            total, size = total + value, size + own
            continue
        whole = max(whole, size + halves[0][3] + halves[1][3])
        if abs(halves[0][2] + halves[1][2] - value) <= settled * whole:
            total, size = total + halves[0][2] + halves[1][2], size + halves[0][3] + halves[1][3]
        else:
            pending += [(half, deep + 1) for half in halves]
    return total, size


def _parts(start, end, fine):
    """The parts from `start` to `end` that are worked out first."""
    along = {place / (FINE if fine else FIRST) for place in range((FINE if fine else FIRST) + 1)}
    if fine:
        along |= {each for power in range(1, NARROWEST) for each in (0.5 ** power, 1 - 0.5 ** power)}
    places = sorted({start + (end - start) * each for each in along})
    return zip(places, places[1:])


def bears_out(found, template, ranges, asked=(), whole=None):
    """Whether `found` is what `template`, an integral from one number to another, comes to: WRONG where it is not at a
    point, HELD where it is on each scale of each name, for each choice of sides, but for where the line is too large
    or too small, at each point tried; PARTLY where it is at each that is told and the numbers did not settle at one;
    and UNTOLD where none is told, or it is of what has no writing or no decimals, or has letters and is too long
    (LONGEST). One whose line is not real, of which nothing is told, is WRONG, as poles.py looks for no pole in it.
    `ranges` is as `ranges_in` gives it. `whole` (templates._Whole) has the antiderivatives, and is told where the line
    is never real. Nothing is told at a point where one of `asked` (decide.Asked) does not hold. Where that is None, as
    it is not told where the line has a pole, it is tried where what it is divided by is 0 between the ends too."""
    names = template.free_symbols
    if names and any(count > LONGEST for count, _ in enumerate(sympy.preorder_traversal(found))):
        return UNTOLD
    has_a_writing = is_written(found, True)
    if names and not has_a_writing:
        return UNTOLD
    try:
        integral = _Asked(found, template, ranges, asked, whole.found() if whole and names else ())
    except (Failed, sample.Unsampled):
        return UNTOLD
    integral.has_a_writing = has_a_writing
    searches.refuse()
    try:
        told, untold = False, False
        for sides in check.sides(len(integral.loose)):
            for said in integral.on_a_side(sides):
                if said == WRONG:
                    return WRONG
                told, untold = told or said == HELD, untold or said == UNTOLD
        if whole and told and not integral.is_real:
            whole.is_never_real = True
        if integral.not_real and not told:
            return WRONG
        return (PARTLY if untold else HELD) if told else UNTOLD
    except sample.Unsampled:
        return UNTOLD
    finally:
        searches.allow()


def is_without_poles(template):
    """Whether what each power with a name in its exponent is of is shown not to be 0 from one end to the other,
    whatever real numbers the names are: at some exponents the line has a pole where it is 0, and the integral no
    value. No numbers tried would show it, as those of xⁿ⁻ᵐ from 1 to t."""
    (variable, low, high), = template.limits
    return all(_is_never_0(power.base, variable, low, high) for power in template.function.atoms(sympy.Pow)
               if power.base.has(variable) and power.exp.free_symbols - {variable})


def _is_never_0(base, variable, low, high):
    """Whether `base` is shown not to be 0 at any number from `low` to `high`: it is on one side of 0 everywhere; or it
    is of the first degree in the variable, and on one side at both ends; or it is a polynomial of numbers with no
    root between two ends that are fractions."""
    if not (low.is_finite is not False and high.is_finite is not False):
        return False
    if pieces.sign(base) is not None:
        return True
    if not base.is_polynomial(variable):
        return False
    polynomial = sympy.Poly(base, variable)
    if polynomial.degree() == 1:
        sides = {pieces.sign(sympy.expand(base.subs(variable, end))) for end in (low, high)}
        return len(sides) == 1 and None not in sides
    return all(number.is_Rational for number in (low, high, *polynomial.coeffs())) \
        and polynomial.count_roots(*sorted((low, high))) == 0


def is_so_for_all(found, template):
    """Whether what `found` is for names above 0 it is for all: nothing in it has an edge (check.is_one_valued),
    and the integral has neither an edge nor a pole in any name, its ends being no infinity and nothing in it or
    them being divided by. With an infinite end it can: 1/(x² + a²) from 0 to ∞ is π/(2a) for a above 0 alone."""
    (_, low, high), = template.limits
    whole = template.function, low, high
    return all(map(check.is_one_valued, (found, *whole))) and not any(
        part in INFINITIES or part.is_Pow and not part.exp.is_nonnegative
        or part.is_Function and (rows.record_of(part) is None or rows.record_of(part).divides)
        for each in whole for part in sympy.preorder_traversal(each))


class _Asked:
    """An integral and what it may come to, to be asked of at points."""

    def __init__(self, found, template, ranges, asked=(), whole=()):
        (variable, low, high), = template.limits
        self.symbol, self.not_real, self._cuts, self.has_a_writing, self.is_real = variable, 0, None, True, False
        self.asked = asked or ()
        self.found, self.variable = build.as_read(found), variable.name
        self.line = build.as_read(template.function)
        self.ends = [INFINITE if end is sympy.oo else -INFINITE if end is -sympy.oo else write.write(build.as_read(end))
                     for end in (low, high)]
        self.written = write.write(self.line)
        self.names = sorted(template.free_symbols, key=lambda name: name.name)
        self.between = {name: tuple(map(float, ranges[name])) for name in self.names if ranges.get(name)}
        self.loose = [name for name in self.names if name not in self.between]
        # Where a pole is not told of, a name is given numbers that put one between the ends, if any do.
        poles = _Divided.each_in(self.line, variable) if asked is None else []
        self.places, self.may_have_a_pole = poles + _places(self.line, variable), bool(poles)
        self.edges = [write.write(edge) for edge in jumps.edges([self.line, *whole], self.found, variable, (low, high))
                      if is_written(edge)][:MOST_EDGES] if self.names else []
        sizes = [abs(float(end)) for end in (low, high) if end.is_number and end.is_finite]
        self.reach = max(sizes, default=0.0) or 1.0
        if low.free_symbols | high.free_symbols:
            # An end is tried more than one turn away: what an antiderivative has a jump in may be right as far as that.
            self.reach = max([self.reach, *_turns(self.line, variable)])
        self.points = check.Points(check.SEED)
        # What is yet to be tried: each name on each scale, and each place between the ends, on each side of 0.
        self.left, self.put = {}, set()

    def on_a_side(self, sides):
        """What is told at each point tried with each loose name on its side of 0, one of `sides` for each: at ON_EACH
        or more, until each name has been on each scale on that side of 0, here or with another name on its other;
        then with each place of the line between the ends; and, where the line was real at none, outside them."""
        sides = dict(zip(self.loose, sides))
        between = self.between | {name: SIDES[side] for name, side in sides.items()}
        real, self.not_real = 0, 0
        for number in range(TRIES if self.names else 1):
            scales = [(name, sides.get(name), (number + place * (1 + number // len(SCALES))) % len(SCALES))
                      for place, name in enumerate(self.names)]
            if real >= ON_EACH and not any(self.left.get(each, 1) for each in scales):
                continue
            before = self.not_real
            said = self.at({name: self._drawn(SCALES[scale], *between[name]) for name, _, scale in scales},
                           self.not_real < MOST_NOT_REAL)
            if said is not None and self.not_real > before:
                yield said
            elif said is not None:
                real += 1
                yield said
                for each in scales:
                    self.left[each] = 0 if said == HELD else max(0, self.left.get(each, MOST_PASSED) - 1)
        for along in INSIDE if real else INSIDE + OUTSIDE:
            for index, place in enumerate(self.places[:MOST_PLACES]):
                for name in self.names:
                    tried = index, along, name, sides.get(name)
                    if tried in self.put:
                        break
                    near = {each: self._drawn(1, *between[each]) for each in self.names}
                    put = self._put(place, along, name, near, *between[name])
                    said = (self._at_a_place(put) if isinstance(place, _Divided) else self.at(put)) if put else None
                    if said is not None:
                        self.put.add(tried)
                        yield said
                        break
        # By numbers of their own, so that those above are the same whatever edges there are.
        self.points, points = check.Points(check.SEED), self.points
        for name in self.names if self.edges else ():
            near = {each: self._drawn(1, *between[each]) for each in self.names}
            for number in self._in_each_stretch(name, near, *between[name]):
                for put in self._with_each_other({**near, name: number}, name, between):
                    said = self._at_a_place(put)
                    if said is not None:
                        yield said
        self.points = points

    def _at_a_place(self, values):
        """What `at` tells, but None where the numbers did not settle, unless the line may have a pole there and the answer is
        a real number all the same."""
        said = self.at(values)
        return None if said == UNTOLD and not (self.may_have_a_pole and self._is_real(values)) else said

    def _with_each_other(self, values, name, between):
        """`values`, where `name` is the only letter; or those with each other letter in the middle of every stretch of its
        own, as an answer can be wrong where two are in one stretch each and nowhere else."""
        if len(self.names) == 1:
            yield values
        for other in self.names:
            if other != name:
                for number in self._in_each_stretch(other, values, *between[other], along=(0.5,)):
                    yield {**values, other: number}

    def _in_each_stretch(self, name, values, low, high, along=(NEAR_AN_END, 1 - NEAR_AN_END)):
        """Numbers for `name` from `low` to `high`, `along` every stretch that those at which an edge is 0 part it into, and
        as far past the outermost."""
        ends = sorted({end for end in (low, high) if abs(end) < INFINITE} | self._where_0(name, values, low, high))
        if not ends:
            return []
        apart = [one for one, other in zip(ends, ends[1:]) if other - one > 1e-9 * self.reach] + ends[-1:]
        found = []
        for one, other in zip(apart, apart[1:]):
            found += [one + (other - one) * part for part in along]
        for end, way, is_open in ((apart[-1], 1, high == INFINITE), (apart[0], -1, low == -INFINITE)):
            if is_open:
                found += [end + way * out * max(self.reach, abs(end)) for out in along]
        return found

    def _where_0(self, name, values, low, high):
        """Where between `low` and `high` one of the edges goes past 0 as `name` does, with the other `values`."""
        row = [low + (high - low) * step / (4 * ROW) for step in range(4 * ROW + 1)] if low > -INFINITE and high < INFINITE else \
            [(1 if high == INFINITE else -1) * self.reach * 2.0 ** (step / 4) + (low if high == INFINITE else high)
             for step in range(-2 * ROW, 2 * ROW)]
        others, found = {each.name: value for each, value in values.items() if each != name}, set()
        for edge in self.edges:
            height = _or_none(sample.function(edge, name.name, others))
            heights = [height(number) for number in row]
            for first, second, one, other in zip(row, row[1:], heights, heights[1:]):
                if one is None or other is None or one * other > 0 or one == other:
                    continue
                for _ in range(50):
                    middle = (first + second) / 2
                    value = height(middle)
                    if value is None:
                        break
                    first, second = (middle, second) if value * one > 0 else (first, middle)
                found.add(second)
        return found

    def _drawn(self, scale, low, high):
        """A number between `low` and `high`, one of them finite at least: a half to twice `scale` times the size
        of the ends from the finite one, and anywhere between two."""
        point = float(abs(self.points.draw())) / 2
        if low > -INFINITE and high < INFINITE:
            return low + (high - low) * point
        return low + self.reach * scale * 4 ** (point - 0.5) if low > -INFINITE \
            else high - self.reach * scale * 4 ** (point - 0.5)

    def _put(self, place, along, name, values, low, high):
        """`values` with the number for `name`, from `low` to `high`, that puts a place of the line `along` of the
        way from one end to the other, or None: where that is passed between two of a row of numbers, by halving."""
        def past(which, number):
            at = {**values, name: number}
            try:
                start, end = self._ends(at)
                where = None if isinstance(place, _Divided) else _at_place(place, self._doubles(at))[which]
            except (*sample.NO_VALUE, IndexError):
                return None
            if start in (INFINITE, -INFINITE) or end in (INFINITE, -INFINITE):
                start, end = (-self.reach, self.reach) if start == -end else \
                    (start, start + self.reach) if end == INFINITE else (end - self.reach, end)
            if where is None:
                return place.at(start + along * (end - start), self.variable, self._doubles(at)) if which == 0 else None
            return where - start - along * (end - start)

        row = [low + (high - low) * step / 16 for step in range(1, 16)] if low > -INFINITE and high < INFINITE else \
            [(1 if high == INFINITE else -1) * self.reach * 2.0 ** step + (low if high == INFINITE else high)
             for step in range(-9, 10)]
        for which in range(3):
            heights = [past(which, number) for number in row]
            for first, second, one, other in zip(row, row[1:], heights, heights[1:]):
                if one is None or other is None or one * other > 0:
                    continue
                for _ in range(40):
                    middle = (first + second) / 2
                    height = past(which, middle)
                    if height is None:
                        break
                    first, second = (middle, second) if height * one > 0 else (first, middle)
                else:
                    # An end that is the place itself is no more than met by the other.
                    start, end = self._ends({**values, name: first})
                    if abs(end - start) > 1e-6 * self.reach:
                        return {**values, name: first}
        return None

    def _is_real(self, values):
        """Whether the answer has a real value there, as one that has none over a pole says nothing of it."""
        given = sympy.N(self.found, check.DIGITS, subs={name: sympy.Rational(value) for name, value in values.items()})
        return given.is_finite is not False and abs(sympy.im(given)) <= CLOSE * abs(given)

    @staticmethod
    def _doubles(values):
        return {name.name: value for name, value in values.items()}

    def _ends(self, values):
        numbers = self._doubles(values)
        return [end if isinstance(end, float) else sample.function(end, "", numbers)(0.0) for end in self.ends]

    def at(self, values, is_any=True):
        """What is told with a number for each name: HELD, WRONG or UNTOLD; "" where the line is too large or too
        small to tell of; and None where what is asked does not hold, or, but for where `is_any`, the line is not real all
        the way."""
        if not all(is_met(one, values) for one in self.asked):
            return None
        numbers = self._doubles(values)
        cuts = [0.0, *(way * value for value in numbers.values() for way in (1, -1)), *_all_at(self.places, numbers)]
        exactly = {name: sympy.Rational(value) for name, value in values.items()}
        try:
            start, end = self._ends(values)
            line = sample.function(self.written, self.variable, numbers)
            wanted, size = area(line, start, end, cuts)
            self.is_real = True
        except ValueError:
            return self._where_not_real(values, exactly, cuts) if is_any else None
        except Untold:
            return UNTOLD
        except (Beyond, ArithmeticError):
            return ""
        return self._against(wanted, size, exactly, line, (start, end, cuts))

    def _against(self, wanted, size, exactly, line, stretch):
        """What is told of the answer against an integral of a line and its size, worked out over a `stretch`."""
        if not self.has_a_writing:
            # Decimals of what has no writing can take SymPy long.
            return UNTOLD
        given = sympy.N(self.found, check.DIGITS, subs=exactly)
        if not given.is_number:
            raise sample.Unsampled("an answer with no decimals")
        if size > LEAST:
            if abs(given - wanted) <= CLOSE * size:
                return HELD
            again = sympy.N(self.found, check.DIGITS, subs=exactly, maxn=MORE_DIGITS[0])
            if abs(again - wanted) <= CLOSE * size:
                return HELD
        return self._differs(given, exactly, line, stretch)

    def _where_not_real(self, values, exactly, cuts):
        """What is told where the line is not real all the way."""
        self.not_real += 1
        if self._cuts is None:
            self._cuts = _coefficients(jumps.breaks(self.line, self.symbol), self.symbol)
        numbers = self._doubles(values)
        cuts = [*cuts, *_all_at(self._cuts, numbers)]
        try:
            start, end = self._ends(values)
            line = sample.function(self.written, self.variable, numbers, tables=sample.COMPLEX)
            wanted, size = area(line, start, end, cuts)
            said = self._against(wanted, size, exactly, line, (start, end, cuts))
            return self._closer(wanted, size, exactly, line, (start, end, cuts)) if said == HELD else said
        except (Untold, sample.Unsampled):
            return UNTOLD
        except ValueError:
            # An end that is not real.
            return None
        except (Beyond, ArithmeticError):
            return ""

    def _closer(self, wanted, size, exactly, line, stretch):
        """HELD, but for an integral that is small beside its line's size: WRONG where that is not the answer closer to, and
        UNTOLD where it does not settle closer."""
        if abs(wanted) > SMALL * size:
            return HELD
        settled, close = CLOSER
        try:
            wanted, size = area(line, *stretch, settled=settled)
        except (Untold, Beyond, *sample.NO_VALUE):
            return UNTOLD
        given = sympy.N(self.found, check.DIGITS, subs=exactly, maxn=MORE_DIGITS[0])
        return HELD if abs(given - wanted) <= close * size else WRONG

    def _differs(self, given, exactly, line, stretch):
        """What is told where `given`, the answer's decimals, is not the integral in numbers: WRONG where that is
        so of finer parts, the line in doubles is what it is at three of the points, from the middle of them by size
        to near the largest, and the answer with more digits has settled on what is not the integral."""
        seen = []

        def noted(x):
            value = line(x)
            seen.append((abs(value), x))
            return value

        try:
            wanted, size = area(noted, *stretch, True)
        except Untold:
            return UNTOLD
        except (Beyond, *sample.NO_VALUE):
            return ""
        if size <= LEAST:
            return ""
        slack = CLOSE * size
        for digits in (*MORE_DIGITS, None):
            if given.is_finite and abs(given - wanted) <= slack:
                return HELD
            if digits is None:
                return ""
            before, given = given, sympy.N(self.found, check.DIGITS, subs=exactly, maxn=digits)
            if not given.is_finite and not before.is_finite \
                    or given.is_finite and before.is_finite and abs(given - before) <= slack / 10 < abs(given - wanted) / 10:
                break
        seen.sort()
        for part in (0.5, 0.75, 0.9):
            value, x = seen[int(len(seen) * part)]
            exact = sympy.N(self.line, 15, subs={**exactly, sympy.Symbol(self.variable): sympy.Rational(x)})
            if not exact.is_finite or abs(abs(exact) - value) > CLOSE * seen[int(len(seen) * 0.9)][0]:
                return ""
        return WRONG


class _Divided:
    """What a line is divided by, written: there is a pole where it is 0."""

    def __init__(self, written):
        self.written = written

    @classmethod
    def each_in(cls, line, variable):
        """Each factor of what a line is divided by that has the variable and another name in it."""
        found = dict.fromkeys(factor for power in line.atoms(sympy.Pow) if power.exp.is_negative
                              for factor in sympy.Mul.make_args(power.base)
                              if factor.has(variable) and factor.free_symbols - {variable})
        return [cls(write.write(factor)) for factor in found]

    def at(self, x, variable, numbers):
        """What it is at `x`, with a number for each other name; or None."""
        try:
            return sample.function(self.written, variable, numbers)(x)
        except sample.NO_VALUE:
            return None


def is_written(value, *how):
    """Whether a value has a writing."""
    try:
        write.write(value, *how)
    except Failed:
        return False
    return True


def _or_none(function):
    """A function of a number that is None where it has no value."""
    def value(number):
        try:
            return function(number)
        except sample.NO_VALUE:
            return None
    return value


def is_met(asked, values):
    """Whether a statement (decide.Asked) holds with a number for each name."""
    try:
        value, bound = (sympy.N(each, 15, subs=values) for each in (asked.value, asked.bound))
    except ValueError:
        # SymPy's way of saying that a part of it has no value.
        return False
    return bool(value.is_real and bound.is_real) and decide.RELATIONS[asked.relation](value, bound) is sympy.S.true


def _turns(line, variable):
    """How far the variable goes in one turn of each wave in a line of it."""
    paces = {sympy.diff(wave.args[0], variable) for wave in line.atoms(sympy.sin, sympy.cos, sympy.tan) if wave.has(variable)}
    return [2 * float(sympy.pi) / abs(float(pace)) for pace in paces if pace.is_number and pace != 0]


def _places(line, variable):
    """What of `line` is of the first or the second degree in the variable, and is under a power or in a function:
    the coefficients of each, written, from the variable's own power down."""
    inside = {}
    for part in sympy.preorder_traversal(line):
        for each in () if not part.has(variable) else (part.base, part.exp) if part.is_Pow else \
                part.args if isinstance(part, sympy.Function) else ():
            inside |= dict.fromkeys(factor for factor in sympy.Mul.make_args(each)
                                    if factor != variable and factor.free_symbols - {variable})
    return _coefficients(inside, variable)


def _coefficients(values, variable):
    """The coefficients, written, of each of some values that is of the first or the second degree in the variable."""
    found = []
    for each in values:
        if each.has(variable) and each.is_polynomial(variable):
            coefficients = sympy.Poly(each, variable).all_coeffs()
            if len(coefficients) <= 3 and all(map(is_written, coefficients)):
                found.append([write.write(coefficient) for coefficient in coefficients])
    return found


def _all_at(places, numbers):
    """Where each of some places of a line is, and turns, but for those that are not told."""
    found = []
    for place in places:
        try:
            found += () if isinstance(place, _Divided) else _at_place(place, numbers)
        except sample.NO_VALUE:
            continue
    return found


def _at_place(coefficients, numbers):
    """Where what has the `coefficients` is 0, and where it turns."""
    *square, slope, rest = [sample.function(each, "", numbers)(0.0) for each in coefficients]
    if not square:
        return [-rest / slope]
    turn, under = -slope / (2 * square[0]), slope ** 2 - 4 * square[0] * rest
    # One that is a square has none under the root, but for rounding.
    if abs(under) <= 1e-12 * slope ** 2 or under < 0:
        return [turn]
    root = under ** 0.5 / (2 * abs(square[0]))
    return [turn - root, turn + root, turn]


def ranges_in(value):
    """What each name that an integral, a sum, a product or a limit in `value` runs over is between, by name: its
    ends where they are numbers and not both infinite, and 0 and the infinity a limit takes it towards. An integral
    inside is of no other values of it. None where that is not told, as where two run over it. A name that is
    anything else in `value` as well is left out."""
    found = {}
    for template in value.atoms(sympy.Integral, sympy.Sum, sympy.Product, sympy.Limit):
        is_limit = isinstance(template, sympy.Limit)
        for name, *ends in [(template.args[1], sympy.S.Zero, template.args[2])] if is_limit else template.limits:
            known = len(ends) == 2 and set(ends) != set(INFINITIES) and (ends[1] in INFINITIES or not is_limit) \
                and all(end.is_number and end.is_extended_real for end in ends)
            found.setdefault(name, set()).add((sympy.Min(*ends), sympy.Max(*ends)) if known else None)
    return {name: ends if not others else None for name, (ends, *others) in found.items() if name not in value.free_symbols}


def runs_in(value):
    """What each name that one integral, sum, product or limit in `value` runs over goes between, or towards and from
    which side, as it stands: the template's own kind first. None for one that two run over, or that stands free too. An
    antiderivative leaves its name free."""
    found = {}
    for template in value.atoms(sympy.Integral, sympy.Sum, sympy.Product, sympy.Limit):
        is_limit = isinstance(template, sympy.Limit)
        for name, *ends in [template.args[1:]] if is_limit else template.limits:
            if ends:
                found.setdefault(name, []).append((type(template), *ends))
    return {name: None if others or name in value.free_symbols else each for name, (each, *others) in found.items()}
