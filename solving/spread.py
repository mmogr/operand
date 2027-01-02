"""Judges the families that polynomial equations with no end of solutions are answered with: some unknowns any number, and
each other given by those. It shares no code with bridge/, puts no equations together and takes no factors: it goes by
numbers.

- Each family is put into the equations as typed (values.py), to 60 digits, at numbers drawn for what is free, real ones
  and others. A polynomial that is 0 at such numbers and is not 0 throughout would be a chance of one in very many.
- Solutions are looked for in two ways, and each is to lie in a family that is given. On lines (`_on_lines`): all unknowns
  but one are given small numbers, or numbers at which a family says that something is 0, and the last is a root of what
  the equations are then. So those at special places are met, as [1, t; 0, −1] is of X² = I, which no numbers drawn would
  meet. And by Newton's steps from numbers drawn (`_by_steps`).
- What is typed to be divided by, what a family divides by and what it says is not 0 are each looked for at 0 along each
  free number (`_at_nothing`). A member at which something divides by 0 is to be left out by what the family says, and
  nothing is to be left out that solves.
- A real solution that is found is to lie in a family that is real where its free numbers are.
- No family is to lie in another, but a real one in one that is not.
"""

import itertools

import mpmath as mp

from .values import NoValue, names, value

DIGITS, NEAR, FREE = 60, mp.mpf(10) ** -30, "free"
# How near two numbers are that are taken to be one, as those of a family may be decimals of 30 digits.
NEAR_ONE = mp.mpf(10) ** -25
# What the unknowns are given on lines, by how many there are, and the most lines.
SMALL = {1: (0,), 2: (0, 1, -1, 2, -2, 3, -3, .5, -.5, 5, 1j, -1j, 1 + 1j), 3: (0, 1, -1, 2, -2, .5, 1j), 4: (0, 1, -1, 2)}
MOST_LINES, STARTS, STEPS, MOST_DEGREE = 700, 12, 20, 40


def wrong(rows, unknowns, solutions, draws):
    """What is wrong with some solutions of equations, of which one has a number left free in it at least; or None. Raises
    NotTold where that is not told of one."""
    with mp.workdps(DIGITS):
        return _Judge(rows, unknowns, solutions, draws).wrong()


class NotTold(Exception):
    """A free number that no unknown is, so what it is at a solution is not told."""


def _named(part):
    """A structure with a name for each number left free."""
    if not isinstance(part, list) or part[0] in ("constant", "decimal"):
        return part
    return _name(part[1]) if part[0] == FREE else [part[0], *map(_named, part[1:])]


def _name(number):
    return "%s %d" % (FREE, number)


class _Family:
    def __init__(self, form):
        form = _named(form)
        held = form[0] == "where"
        self.asked = [(one[1], one[2]) for one in form[2:]] if held else []
        solved = form[1] if held else form
        self.values = {line[1]: line[2] for line in (solved[1:] if solved[0] == "system" else [solved])}
        self.free = sorted({name for one in self.values.values() for name in names(one)})
        # An unknown that a free number is, by which it is told what that is at a solution.
        self.by = {one: name for name, one in reversed(self.values.items()) if one in self.free}

    def at(self, at):
        return {name: value(one, at) for name, one in self.values.items()}

    def leaves_out(self, at, near=NEAR_ONE):
        return any(_is_one(value(left, at), value(right, at), near) for left, right in self.asked)

    def drawn(self, draws, is_real):
        """A member, at numbers drawn that nothing asks not to be."""
        for _ in range(20):
            at = {one: mp.mpc(draws.uniform(-3, 3), 0 if is_real else draws.uniform(-3, 3)) for one in self.free}
            try:
                if all(abs(value(left, at) - value(right, at)) > .001 for left, right in self.asked):
                    return self.at(at)
            except NoValue:
                pass
        raise ArithmeticError("no member")

    def has(self, point):
        """Whether a solution is in the family."""
        at = {one: point[self.by[one]] for one in self.free}
        try:
            return all(_is_one(value(one, at), point[name]) for name, one in self.values.items()) \
                and not self.leaves_out(at)
        except NoValue:
            return False


def _parts(part):
    if isinstance(part, list):
        yield part
        if part[0] not in ("constant", "decimal"):
            for one in part[1:]:
                yield from _parts(one)


def _nothings(what, draws):
    """Numbers at which something is 0, that secants come to from numbers drawn."""
    found = []
    for _ in range(4):
        one, other = (mp.mpc(draws.uniform(-3, 3), draws.uniform(-1, 1)) for _ in range(2))
        try:
            first, second = what(one), what(other)
            for _ in range(40):
                if abs(second) < mp.mpf(10) ** -50 or first == second:
                    break
                one, other, first = other, other - second * (other - one) / (second - first), second
                second = what(other)
        except NoValue:
            continue
        # One that is not a root several times over is come to closely.
        if abs(second) < mp.mpf(10) ** -50 and abs(other) < 100 and not any(abs(other - known) < NEAR for known in found) \
                and abs(second) < abs(other - one) ** 2 + mp.mpf(10) ** -55:
            found.append(other)
    return found


def _is_one(one, other, near=NEAR_ONE):
    return abs(one - other) <= near * (1 + abs(one) + abs(other))


def _is_real(point):
    return all(abs(one.imag) <= NEAR_ONE * (1 + abs(one)) for one in point.values())


class _Judge:
    def __init__(self, rows, unknowns, solutions, draws):
        self.rows, self.unknowns, self.draws = rows, unknowns, draws
        self.families = [_Family(one) for one in solutions]
        # What is typed to be divided by, and what is to the power 0.
        self.typed = [part[2] for row in rows for part in _parts(row) if part[0] == "div" and names(part[2])]
        self.typed += [part[1] for row in rows for part in _parts(row) if part[0] == "pow" and names(part[1])
                       and value(part[2], {}).real < NEAR]

    def wrong(self):
        for own in self.families:
            if list(own.values) != self.unknowns:
                return "not what was asked for"
            if set(own.by) != set(own.free):
                raise NotTold
            for is_real in (True, False, False):
                if not self._solves(own.drawn(self.draws, is_real)):
                    return "a family does not solve"
            why = self._at_nothing(own)
            if why:
                return why
        own_real = [all(_is_real(own.drawn(self.draws, True)) for _ in range(3)) for own in self.families]
        for point in itertools.chain(self._on_lines(), self._by_steps()):
            those = [is_real for own, is_real in zip(self.families, own_real) if own.has(point)]
            if not those:
                return "a solution is left out: " + _said(point)
            if _is_real(point) and not any(those):
                return "a real solution is not shown to be: " + _said(point)
        for (one, first), (other, second) in itertools.permutations(zip(self.families, own_real), 2):
            if (second or not first) and all(other.has(one.drawn(self.draws, is_real)) for is_real in (True, False, False)):
                return "a family is in another: " + _said(one.drawn(self.draws, True))
        if own_real != sorted(own_real, reverse=True):
            return "one that is not real is before one that is"
        return None

    def _at_nothing(self, own):
        """What is wrong with a family where something typed is divided by 0, or something in it, or where what it says is not
        to be 0 is."""
        def of_typed(part):
            return lambda at: value(part, own.at(at))

        def of_asked(sides):
            return lambda at: value(sides[0], at) - value(sides[1], at)
        def of_own(part):
            return lambda at: value(part, at)
        divides = [part[2] for one in own.values.values() for part in _parts(one) if part[0] == "div"]
        for name in own.free:
            others = {one: mp.mpc(self.draws.randint(-9, 9), 1) / 7 for one in own.free}
            for what in [*map(of_typed, self.typed), *map(of_asked, own.asked), *map(of_own, divides)]:
                for number in _nothings(lambda one: what({**others, name: one}), self.draws):
                    at = {**others, name: number}
                    try:
                        member = own.at(at)
                    except NoValue:
                        member = None
                    # A value past any size is of a family that divides by 0 there, or beside there.
                    if member is None or max(map(abs, member.values())) > mp.mpf(10) ** 15:
                        solves, is_left_out = False, own.leaves_out(at, mp.mpf(10) ** -10)
                    else:
                        solves, is_left_out = self._solves(member), own.leaves_out(at)
                    if is_left_out == solves:
                        return "what is not to be 0: free numbers at " + ", ".join(mp.nstr(one, 8) for one in at.values())
        return None

    def _solves(self, point):
        try:
            return all(abs(value(part, point)) > NEAR_ONE for part in self.typed) \
                and all(self._off(row, point) <= mp.mpf(10) ** -24 for row in self.rows)
        except NoValue:
            return False

    def _off(self, row, point):
        """How far the sides are apart, beside how large what is in them is."""
        left, right = value(row[1], point), value(row[2], point)
        return abs(left - right) / (1 + abs(left) + abs(right))

    def _on_lines(self):
        """Solutions on lines along each unknown."""
        special = {name: set() for name in self.unknowns}
        for own in self.families:
            for left, right in own.asked:
                if left in own.free and not names(right):
                    special[own.by[left]].add(value(right, {}))
        numbers = {name: [*SMALL[len(self.unknowns)], *sorted(special[name] - set(SMALL[len(self.unknowns)]), key=str)[:3]]
                   for name in self.unknowns}
        lines = [(name, dict(zip(others, at)))
                 for name in self.unknowns for others in [[one for one in self.unknowns if one != name]]
                 for at in itertools.product(*(numbers[one] for one in others))]
        for name, at in self.draws.sample(lines, min(len(lines), MOST_LINES)):
            yield from self._on_line(name, {one: mp.mpc(number) for one, number in at.items()})

    def _on_line(self, name, at):
        polynomials = []
        for row in self.rows:
            try:
                over, _ = _Line(name, at).difference(row)
            except NoValue:
                return
            if over:
                polynomials.append(over)
        if not polynomials:
            candidates = [mp.mpc(self.draws.uniform(-3, 3)), mp.mpc(self.draws.uniform(-3, 3), 1)]
        else:
            first = min(polynomials, key=len)
            if len(first) == 1 or len(first) > MOST_DEGREE:
                return
            candidates = _roots(first)
        for one in candidates:
            point = {**at, name: one}
            point = {own: point[own] for own in self.unknowns}
            if self._solves(point) and all(abs(_at(line, one)) <= mp.mpf(10) ** -24 * _size(line, one)
                                           for line in polynomials):
                yield point

    def _by_steps(self):
        """Solutions that Newton's steps come to from numbers drawn, the shortest step each time. One come to slowly is where
        the equations are 0 several times over, and is not told well: those are left to the lines."""
        for start in range(STARTS):
            is_real = start % 2
            at = mp.matrix([mp.mpc(self.draws.uniform(-3, 3), 0 if is_real else self.draws.uniform(-3, 3)) for _ in self.unknowns])
            try:
                for _ in range(STEPS):
                    here = self._sides(at)
                    small = mp.mpf(10) ** -20
                    slopes = mp.matrix(len(self.rows), len(self.unknowns))
                    for column in range(len(self.unknowns)):
                        beside = at.copy()
                        beside[column] += small
                        there = self._sides(beside)
                        for row in range(len(self.rows)):
                            slopes[row, column] = (there[row] - here[row]) / small
                    step = _least(slopes, here)
                    at -= step
                    if mp.norm(step) < mp.mpf(10) ** -40:
                        break
                else:
                    continue
            except (NoValue, ZeroDivisionError, ValueError):
                continue
            point = dict(zip(self.unknowns, at))
            # What comes to a place where something typed divides by 0 does not come to a solution.
            if self._solves(point) and max(map(abs, point.values())) < 30 \
                    and all(abs(value(part, point)) > mp.mpf(10) ** -10 for part in self.typed):
                yield point

    def _sides(self, at):
        point = dict(zip(self.unknowns, at))
        return mp.matrix([value(left, point) - value(right, point) for _, left, right in self.rows])


def _least(slopes, here):
    """The shortest step that takes away what is there, as far as steps do."""
    left, sizes, right = mp.svd_c(slopes, full_matrices=False)
    most = max(sizes)
    parts = left.H * here
    for place, size in enumerate(sizes):
        parts[place] = parts[place] / size if size > most * mp.mpf(10) ** -12 else mp.mpc(0)
    return right.H * parts


class _Line:
    """Reads an equation where all unknowns but one are numbers: polynomials in that one, the last number first."""

    def __init__(self, name, at):
        self.name, self.at = name, at

    def difference(self, row):
        (one, under), (other, below) = self.of(row[1]), self.of(row[2])
        return _trimmed(_plus(_by(one, below), [-times for times in _by(other, under)])), _by(under, below)

    def of(self, part):
        if part == self.name:
            return [mp.mpc(0), mp.mpc(1)], [mp.mpc(1)]
        if self.name not in names(part):
            return _trimmed([value(part, self.at)]), [mp.mpc(1)]
        head, *parts = part
        if head == "pow":
            over, under = self.of(parts[0])
            count = int(mp.nint(value(parts[1], self.at).real))
            if count < 0:
                over, under = self._turned(over, under)
            if not over and count == 0:
                raise NoValue
            found = [mp.mpc(1)], [mp.mpc(1)]
            for _ in range(abs(count)):
                found = _by(found[0], over), _by(found[1], under)
            return found
        found = [self.of(one) for one in parts]
        if head == "div":
            return _by(found[0][0], self._turned(*found[1])[0]), _by(found[0][1], self._turned(*found[1])[1])
        over, under = found[0]
        for other, below in found[1:]:
            over = _by(over, other) if head == "mul" else _trimmed(_plus(_by(over, below), _by(other, under)))
            under = _by(under, below)
        return over, under

    @staticmethod
    def _turned(over, under):
        if not over:
            raise NoValue
        return under, over


def _plus(one, other):
    return [first + second for first, second in itertools.zip_longest(one, other, fillvalue=mp.mpc(0))]


def _by(one, other):
    found = [mp.mpc(0)] * max(len(one) + len(other) - 1, 0) if one and other else []
    for place, times in enumerate(one):
        for beside, more in enumerate(other):
            found[place + beside] += times * more
    return found


def _trimmed(one):
    size = max(map(abs, one), default=0)
    while one and abs(one[-1]) <= NEAR * (1 + size):
        one = one[:-1]
    return one


def _at(one, at):
    found = mp.mpc(0)
    for times in reversed(one):
        found = found * at + times
    return found


def _size(one, at):
    return 1 + mp.fsum(abs(times) * (1 + abs(at)) ** place for place, times in enumerate(one))


def _roots(one):
    """The roots of a polynomial, those that are one several times over once."""
    slopes = [place * times for place, times in enumerate(one)][1:]
    shared = _shared(one, slopes)
    one = _divided(one, shared)[0] if len(shared) > 1 else one
    if len(one) == 2:
        return [-one[0] / one[1]]
    try:
        return mp.polyroots(one[::-1], maxsteps=200, extraprec=200)
    except mp.NoConvergence:
        return []


def _shared(one, other):
    while other:
        one, other = other, _trimmed_beside(_divided(one, other)[1], one)
    return one


def _trimmed_beside(one, other):
    size = max(map(abs, other))
    while one and abs(one[-1]) <= NEAR * size:
        one = one[:-1]
    return one


def _divided(one, other):
    one, found = list(one), [mp.mpc(0)] * max(len(one) - len(other) + 1, 0)
    for place in reversed(range(len(found))):
        times = found[place] = one[place + len(other) - 1] / other[-1]
        for beside, more in enumerate(other):
            one[place + beside] -= times * more
    return found, one[:len(other) - 1]


def _said(point):
    return ", ".join("%s = %s" % (name, mp.nstr(one, 8)) for name, one in point.items())
