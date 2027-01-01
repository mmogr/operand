"""What an integral of a line from one number to another, or a sum to ∞, asks of the letters in it to come to anything:
that the line has no pole between the ends, and does not go on too large where an end is ∞.

SymPy takes an antiderivative at the two ends, whatever is between them: ∫₀¹⁰ 1/(x − a)² dx is then 10/(a(a − 10)) for an
a of 5 too, where there is an infinite area, and one that is as far below 0 on one side of a pole as it is above on the
other is 0. To an end at ∞ it can leave ∞ as a term of what it gives, beside others. So where the line has a pole is read
off the line (`asks`). It is divided by factors, each to a power, and what each is 0 at is looked for:

- one of the first degree in the variable, or any other that only rises or only falls, is 0 between the ends unless it is
  on one side of 0 at both: 1/(x − a) from 0 to 10 asks that a(a − 10) > 0;
- one of the second degree, or any other that turns once, is that as well where it turns outside the ends, and is to be on
  that side where it turns too if that is between them, and where the letters say which it is the two are asked in one;
- one of a higher degree, with numbers alone in it, is 0 at its real roots, and one in the waves of one thing where
  waves.py has it.

A power below the first is no harm where the factor is 0 but once: the area under 1/√x from 0 is not infinite. Nor is a
place where what is over the factor is 0 as often as that is, as in sin x/x at 0 (`_Factor.is_a_pole`), and in
(x − a²)/(√x − a) at a² for an a above 0. That the one is no factor of the other as they are written shows nothing: what
is over the factor is to be shown not to be 0 where the factor is, for each letter on each side of 0 (`_is_apart`,
`_Factor.is_one_where_0`). Where that is not shown, or a factor is of none of those kinds and is not shown to be 0
nowhere, nothing is told, and what is found is held in numbers at every point tried or not given (templates.py).

Far off a line is c·xᵖ·(ln x)^q but for what is small beside it, as x²/(x² + b²) is 1 (`leading`): the area under it, and
the sum of its terms, is infinite where p > −1, and where p = −1 and q ≥ −1."""

import sympy

from . import build, check, decide, rows, waves
from .waves import Diverges

INFINITIES = (sympy.oo, -sympy.oo)
NOT_FINITE = (*decide.NO_VALUE, sympy.AccumBounds)
# How often what is over a factor is looked at for a 0, and how many parts the ends are apart in to look for a change of
# side of a factor with numbers alone in it.
MOST_TIMES, PARTS = 4, 64
# How far from 0, and how near it, one that only rises is looked at for its 0, as powers of 2.
MOST_DOUBLED = 10
DIGITS = 30
# What rises with what it is of, and what has the sign of that; and which way one goes that is a letter times one of them.
RISING = (sympy.exp, sympy.log, sympy.sinh, sympy.tanh, sympy.atan, sympy.asinh, rows.OddRoot)
AS_IT_IS_ALONE = (sympy.sinh, sympy.tanh, sympy.atan, sympy.asinh)
EITHER = "either"
# What undoes each of those that rises.
UNDONE = {sympy.exp: sympy.log, sympy.log: sympy.exp, sympy.sinh: sympy.asinh, sympy.tanh: sympy.atanh,
          sympy.atan: sympy.tan, sympy.asinh: sympy.sinh}
# What is as what it is of near 0.
AS_IT_IS = (sympy.sin, sympy.tan, sympy.atan, sympy.asin, sympy.sinh, sympy.tanh, sympy.asinh)
# What is larger than any power, and smaller than any.
PAST, UNDER = (sympy.oo, 0), (-sympy.oo, 0)


def asks(line, variable, low, high):
    """What is asked of the letters for the line to have no pole from `low` to `high`, as statements (decide.Asked), or
    None where that is not told; and Diverges where it has one, or is too large far off, whatever they are."""
    if any(part.has(sympy.I) for part in (line, low, high)):
        # Where one that is not real has a pole is not asked.
        return []
    # An odd root as the app reads it: of what is below 0 it is below 0, and SymPy's own is not real.
    line, low, high = (build.as_read(part) for part in (line, low, high))
    try:
        found = _asks(line, variable, low, high)
    except rows.Declined:
        # A sign that is not told.
        found = None
    return [] if found is None and _is_real_nowhere(line, variable, low, high) else found


def asks_not_0(value, variable, low, high):
    """What is asked of the letters for `value` not to be 0 between `low` and `high`, as where 1 over it has no pole; or
    None where that is not told, or it is 0 there whatever they are."""
    try:
        return asks(1 / value, variable, low, high)
    except Diverges:
        return None


def _is_real_nowhere(line, variable, low, high):
    """Whether a line with numbers alone in it, as 1/(x·(ln x)²) from −2 to −1, is real at none of some places between two
    ends: no numbers it is held to would say anything of it."""
    if line.free_symbols - {variable} or not (low.is_number and high.is_number and low.is_finite and high.is_finite):
        return False
    values = [sympy.N(line.subs(variable, low + (high - low) * sympy.Rational(2 * place + 1, 9)), DIGITS) for place in range(4)]
    return all(value.is_finite and value.is_real is False for value in values)


def _asks(line, variable, low, high):
    is_from_0 = _is_from_0(line, variable, low, high)
    if is_from_0 and any(end.is_negative for end in (low, high)):
        # The line is not real there.
        return None
    name = sympy.Dummy(nonnegative=True) if is_from_0 else sympy.Dummy(real=True)
    line = waves.in_two_waves(line.xreplace({variable: name}), name)
    # The one wave of a letter is written with the other, as x² − 1 + cos²a is x² − sin²a.
    line = line.xreplace({wave ** 2: 1 - sympy.sin(*wave.args) ** 2 for wave in line.atoms(sympy.cos)
                          if not wave.has(name) and line.has(sympy.sin(*wave.args))})
    for end in (low, high):
        if end in INFINITIES and is_too_large(line if end is sympy.oo else line.subs(name, -name), name):
            raise Diverges
    powers = _powers(line, name)
    over = sympy.Mul(*(base ** power for base, power in powers.items() if power > 0))
    found, roots = [], []
    for base, power in powers.items():
        if power < 0 and base.has(name):
            beside = sympy.Mul(*(other ** count for other, count in powers.items() if other != base))
            factor = _Factor(base, -power, over, beside, name, (low, high))
            if power > -1:
                roots.append(factor)
            if power <= -1 or 2 * power <= -1 and not factor.is_0_but_once():
                found.append(_of_a_factor(factor, low, high))
    if sum(root.power for root in roots) >= 1:
        # Each is no harm alone, and two may be where both are 0.
        found += [_of_a_factor(root, low, high) for root in roots
                  if not all(other is root or _have_no_root_in_common(root, root.base, other.base) for other in roots)]
    # What is divided by within one of them, as by x in (2x − 1)·e^(1/x), may be as large as a pole beside where it is 0.
    whole = sympy.Mul(*(base ** power for base, power in powers.items()))
    for base in dict.fromkeys(part.base for each in powers for part in each.atoms(sympy.Pow)
                              if part.base.has(name) and part.exp.is_negative):
        found.append(_of_a_factor(_Factor(base, 1, over, whole * base, name, (low, high), True), low, high))
    return None if None in found else decide.both(*found)


def _is_from_0(line, variable, low, high):
    """Whether the line is one of what is not below 0: as its ends are not, or as it has a logarithm or a square root of
    the variable, and is not real below 0."""
    return -sympy.oo not in (low, high) and (
        all(end is sympy.oo or decide.asks(end, decide.GE) == [] for end in (low, high))
        or line.has(sympy.log(variable))
        or any(part.base == variable and part.exp.is_Rational and part.exp.q % 2 == 0 for part in line.atoms(sympy.Pow)))


def _powers(line, name):
    """The factors of a line as one quotient, each with its power: a polynomial in `name` as its own factors, or in what is
    a function of that, as e²ˣ − b² is (eˣ − b)·(eˣ + b), and in a root of it that the line has, as x − b² beside √x is
    (√x − b)·(√x + b); and what is in an absolute value or an odd root as itself, which is 0 where that is."""
    found = {}
    index = sympy.ilcm(1, 1, *(part.exp.q for part in line.atoms(sympy.Pow) if part.base == name and part.exp.is_Rational)) \
        if name.is_nonnegative else 1
    root = sympy.Dummy(nonnegative=True) if index > 1 else name
    # 4ˣ as the square of 2ˣ.
    raised, letters = {}, {}
    for power in line.atoms(sympy.Pow):
        if power.base.is_Integer and power.base > 1 and power.exp.has(name):
            of, times = sympy.perfect_power(power.base) or (power.base, 1)
            power = power.subs(name, root ** index)
            raised[power] = sympy.exp(times * power.exp * letters.setdefault(of, sympy.Dummy(positive=True)))

    def add(base, power):
        if base.is_Add and base.has(name) and (index > 1 or not base.is_polynomial(name)):
            factors = sympy.factor(base.subs(name, root ** index).xreplace(raised)).subs(root, name ** sympy.Rational(1, index)) \
                .subs({letter: sympy.log(of) for of, letter in letters.items()})
            if factors.is_Mul or factors.is_Pow:
                for each in sympy.Mul.make_args(factors):
                    is_whole = each.is_Pow and each.exp.is_Integer
                    add_one(each.base if is_whole else each, power * (each.exp if is_whole else 1))
                return
        add_one(base, power)

    def add_one(base, power):
        if isinstance(base, sympy.Abs):
            add(base.args[0], power)
        elif isinstance(base, rows.OddRoot):
            add(base.args[0], power / base.args[1])
        elif base.is_Pow and base.exp.is_Rational:
            add(base.base, power * base.exp)
        elif base.is_Mul:
            for each in base.args:
                add(each, power)
        elif base.has(name) and base.is_polynomial(name) and not base.is_Symbol:
            for each, count in sympy.factor_list(base, name)[1]:
                found[each] = found.get(each, 0) + count * power
        else:
            found[base] = found.get(base, 0) + power

    above, under = sympy.fraction(sympy.together(line))
    add(sympy.factor_terms(above), 1)
    add(sympy.factor_terms(under), -1)
    return found


class _Factor:
    """What a line is divided by, `base`, to a power, with what is `over` the line, and all that is `beside` the factor.
    One that `is_within` another is divided by there, and not as a factor of the line."""

    def __init__(self, base, power, over, beside, name, ends, is_within=False):
        self.base, self.power, self.over, self.beside, self.name, self.ends = base, power, over, beside, name, ends
        self.is_within = is_within

    def at(self, end):
        """What it is at an end (`value_at`)."""
        return self.value_at(self.base, end)

    def value_at(self, value, end):
        """What a value is at an end, or what is on the side of 0 that it is far off, or beside the end for a logarithm; or
        None."""
        found = value.subs(self.name, end) if end not in INFINITIES else end
        if not found.has(*decide.NO_VALUE):
            return found
        line, far = (value.subs(self.name, -self.name) if end is -sympy.oo else value), self.name
        if end not in INFINITIES:
            # On the side that the other end is on.
            sides = [side for side in (1, -1) if end in self.ends and all(
                other == end or decide.asks(side * _less(other, end), decide.GT) == [] for other in self.ends)]
            if len(sides) != 1 and not (end == 0 and self.name.is_nonnegative):
                return None
            far, line = self.beside_a_place(line, end, 1 if end == 0 and self.name.is_nonnegative else sides[0])
        comes_to = leading(line, far)
        return None if comes_to is None or comes_to[1] == UNDER else comes_to[0]

    def beside_a_place(self, line, place, side):
        """A name for how far off u is, and a line at 1/u from a place on one side of it."""
        far = sympy.Dummy(positive=True)
        return far, line.subs(self.name, place + side / far)

    def is_never_0(self):
        """Whether it is shown to be on one side of 0 at every place, the first one too."""
        if not _is_on_one_side(self.base, self.name):
            return False
        first = self.at(sympy.S.Zero) if self.name.is_nonnegative else sympy.S.One
        return first is not None and _is_zero(first) is False

    def is_0_but_once(self):
        """Whether it is shown not to be 0 twice at one place, as (eˣ − a)² is written out: it has no slope there."""
        return self.base.is_polynomial(self.name) or self.is_never_0() or _way(self.base, self.name) is not None \
            or _have_no_root_in_common(self, self.base, sympy.diff(self.base, self.name))

    def is_one_where_0(self):
        """Whether the line has a pole wherever this is 0, False where it has none at any such place, and None where neither
        is shown: that is asked on each side of 0 of each letter, as (√x − a)/(x − a²) has none for an a above 0."""
        if _is_apart(self):
            return True
        parts = (self.base, self.over, self.beside, *self.ends)
        letters = sorted(set().union(*(part.free_symbols for part in parts)) - {self.name}, key=lambda letter: letter.name)
        told = set()
        for chosen in check.sides(len(letters)):
            there = {letter: side * sympy.Dummy(positive=True) for letter, side in zip(letters, chosen)}
            base, over, beside, *ends = (part.subs(there) for part in parts)
            factor = _Factor(base, self.power, over, beside, self.name, ends, self.is_within)
            if base.has(sympy.I) or factor.is_never_0():
                continue
            place = _where_0(base, self.name)
            is_one = None if place is None or place.has(sympy.I, *NOT_FINITE) else factor.is_a_pole(place)
            if is_one is None or told and is_one not in told:
                return None
            told.add(is_one)
        return told.pop() if told else None

    def is_a_pole(self, place):
        """Whether the area under the line beside a place where this is 0 is infinite, or None where that is not told."""
        told = self._by_its_zeros(place)
        return self._by_its_sides(place) if told is None else told

    def _by_its_zeros(self, place):
        """The same, where all of the line is smooth there: it is not where what is over this is 0 there as often as this
        is, as often as its power says."""
        over = self.over
        if any(_is_zero(part.subs(self.name, place)) is not False for part in self.edges()) \
                or (self.over / self.beside).subs(self.name, place).has(*NOT_FINITE):
            return None
        for times in range(MOST_TIMES):
            value = over.subs(self.name, place)
            is_zero = None if value.has(*NOT_FINITE) else _is_zero(value)
            if is_zero is None:
                return None
            if not is_zero:
                # Once as often as its power, less that, is what is left to divide by, if it is 0 there but once.
                slope = sympy.diff(self.base, self.name).subs(self.name, place)
                if _is_zero(slope) is False:
                    return bool(self.power - times >= 1)
                return True if times == 0 and self.power >= 1 else None
            over = sympy.diff(over, self.name)
        return None

    def edges(self):
        """What the line is not smooth where it is 0, by the record of each part of it (rows.needed): how far what a part is
        of is off each end of where that is real, as 1 − x in cos⁻¹x, which is as √(2(1 − x)) beside 1, or off a corner of
        it, and what is divided by but as this factor."""
        found = {}
        for whole in (self.beside, self.base):
            for part in whole.atoms(sympy.Function, sympy.Pow):
                needed = rows.needed(part) if part.args[0].has(self.name) else None
                if needed is not None:
                    found.update(dict.fromkeys((*(one.value - one.bound for one in needed.bounds), *needed.corners, *needed.apart)))
        return list(found)

    def _by_its_sides(self, place):
        """The same, from what the line comes to on each side that is between the ends, as 1/(x·(ln x)²) has a finite area
        from 0 (`leading`): at 1/u from the place its area is that of a line in u to ∞."""
        line, told = self.beside / self.base ** self.power, set()
        for side in (1, -1):
            if any(decide.asks(side * _less(end, place), decide.GT) is not None for end in self.ends) \
                    and not (side == -1 and place == 0 and self.name.is_nonnegative):
                far, near = self.beside_a_place(line, place, side)
                if any(part.args[0].is_negative and (not part.is_Pow or part.exp.is_Rational and part.exp.q % 2 == 0)
                       for part in near.atoms(sympy.Pow, sympy.log)):
                    # The line is not real on that side.
                    continue
                comes_to = leading(near / far ** 2, far)
                told.add(None if comes_to is None else bool(comes_to[1] >= (-1, -1)))
        if None in told or len(told) < 2:
            return None if None in told or not told else told.pop()
        # One side alone is enough, where the place is an end for single values of the letters alone.
        return True if _is_zero(sympy.Mul(*(_less(end, place) for end in self.ends))) is False else None

    def asked_at(self, places, low, high):
        """What is asked for none of some places to be a pole between the ends."""
        found = []
        for place in places:
            side = -1 if place.free_symbols else 1
            asked = _above_0([side * _less(end, place) for end in (low, high)])
            if asked != []:
                found.append(self.unless_a_pole(asked, self.is_a_pole(place)))
        return decide.both(*found)

    @staticmethod
    def unless_a_pole(asked, is_a_pole):
        """What is asked for a place not to be between the ends, None where it is whatever the letters are, as what is asked
        of the line: nothing where the place is never between them or is no pole, and None where that is not told."""
        if is_a_pole and asked is None:
            raise Diverges
        return [] if asked == [] or is_a_pole is False else asked if is_a_pole else None


def _is_zero(value):
    """Whether a value is 0, for all but single values of its letters; or None where that is not told."""
    if value.has(*NOT_FINITE):
        return None
    if value.is_number:
        near = sympy.N(value, DIGITS)
        return False if near.is_number and abs(near) > sympy.Float(10) ** (-DIGITS // 2) else decide.is_zero(value) or None
    return check.is_zero_throughout(value)


def _less(end, place):
    return sympy.sign(end) if end in INFINITIES else end - place


def _above_0(values):
    """What is asked for the product of some values to be above 0, or None where it never is. They are to be real as well,
    which is not asked of a root or a logarithm that the product has not: −√a·√a is above 0 for each a below 0."""
    asked = decide.asks(sympy.Mul(*values), decide.GT)
    if not asked:
        return asked
    parts = sorted(set().union(*(value.atoms(sympy.Pow, sympy.log) for value in values)), key=sympy.default_sort_key)
    gone = [part for part in parts if part.free_symbols and not any(one.value.has(part) for one in asked)
            and (not part.is_Pow or part.exp.is_Rational and part.exp.q % 2 == 0)]
    asked = decide.both(asked, *(where for where in map(decide.real_where, gone)
                                 if where is not None and all(one.relation != decide.UNSAID for one in where)))
    return None if decide.is_never(asked) else asked


def _on_one_side(values):
    """What is asked of two values for both to be on one side of 0; and Diverges where they never are."""
    asked = _above_0(values)
    if asked is None:
        raise Diverges
    return asked


def _of_a_factor(factor, low, high):
    """What is asked for a factor to be 0 at no pole from `low` to `high`, or None where that is not told."""
    base, name = factor.base, factor.name
    if factor.is_never_0():
        return []
    is_of_numbers = not base.free_symbols - {name}
    if base.is_polynomial(name):
        coefficients = sympy.Poly(base, name).all_coeffs()
        if len(coefficients) == 2:
            return factor.asked_at([-coefficients[1] / coefficients[0]], low, high) if is_of_numbers \
                or not coefficients[0].free_symbols else _of_one_way(factor, low, high)
        if is_of_numbers and (len(coefficients) == 3 or all(number.is_Rational for number in coefficients)):
            return factor.asked_at(sorted(set(sympy.real_roots(base) if len(coefficients) > 3 else
                                              [root for root in sympy.roots(base, name) if root.is_real])), low, high)
        if len(coefficients) == 3:
            return _of_the_second(factor, coefficients, low, high)
    waved = waves.read(1 / base, name) if base.has(sympy.sin, sympy.cos) else None
    if waved is not None:
        return _of_waves(factor, waved, low, high)
    if not _is_unbroken(base, name):
        return None
    turns = _turns_at(base, name)
    if turns == ():
        return _of_one_way(factor, low, high)
    if turns and not (is_of_numbers and low.is_number and high.is_number):
        turn, = turns
        at_turn = base.subs(name, turn)
        if not _is_apart(factor) or _is_zero(at_turn) is not False:
            return None
        # One that is least where it turns, and above 0 there, is so everywhere.
        under = decide.asks(at_turn * sympy.diff(base, name, 2).subs(name, turn), decide.GT)
        return under if _is_but_at_numbers(under) else _of_one_turn(factor, turn, at_turn, low, high)
    return _by_a_change_of_side(factor, low, high) if is_of_numbers and low.is_number and high.is_number else None


def _is_on_one_side(value, name):
    """Whether a value is shown to be on one side of 0, wherever the name is but at 0 where it is not to be below that."""
    value = value.subs(name, sympy.Dummy(positive=True)) if name.is_nonnegative else value
    return any(decide.asks(value, relation) == [] for relation in (decide.GT, decide.LT))


def _is_unbroken(base, name):
    """Whether one has a value next to its value everywhere that it has one, as e^(1/x) has not at 0: it goes from one side
    of 0 to the other by way of 0."""
    def is_unbroken(part):
        if part.is_Pow:
            return part.exp.has(name) and not part.base.has(name) or part.exp.is_Rational and part.exp > 0
        needed = rows.needed(part)
        return part.is_Symbol or part.is_Add or part.is_Mul or needed is not None and (not needed.apart or bool(needed.bounds))
    return all(not part.has(name) or is_unbroken(part) for part in sympy.preorder_traversal(base))


def _way(value, name):
    """Which way a value goes as the name rises, where it is real: 1 or −1, or 0 where it has no name in it; EITHER where it
    is one of the two as a letter is; and None where that is not shown. What only rises of what only rises does too."""
    if not value.has(name):
        return 0
    if value == name:
        return 1
    if value.is_Add:
        ways = [_way(part, name) for part in value.args if part.has(name)]
        return ways[0] if len(ways) == 1 or len(set(ways)) == 1 and EITHER not in ways else None
    if value.is_Mul:
        times, rest = value.as_independent(name, as_Add=False)
        way, side = None if rest.is_Mul else _way(rest, name), _side(times)
        return way if way in (None, EITHER) else EITHER if side is None else way * side
    if isinstance(value, RISING) or value.is_Pow and value.exp.is_Rational and value.exp > 0 \
            and (value.exp.p % 2 == 1 or value.exp.q % 2 == 0):
        return _way(value.args[0], name)
    if value.is_Pow and value.base.is_number and value.base > 1:
        return _way(value.exp, name)
    return None


def _turns_at(base, name):
    """Where a value turns, as one place or none: () where it is shown to go one way alone, (place,) where its slope is on
    one side of 0 before a place and on the other past it, and None where neither is shown. A letter that its slope is a
    multiple of says only which way that is, and one that is raised to a power with the name in it is above 0 where the
    line is real."""
    if _way(base, name) is not None:
        return ()
    slope = sympy.diff(base, name)
    if slope.has(sympy.tanh):
        slope = sympy.expand(slope).subs({wave ** 2: 1 - sympy.cosh(wave.args[0]) ** -2 for wave in slope.atoms(sympy.tanh)})
    raised = {power.base: sympy.Dummy(positive=True) for power in slope.atoms(sympy.Pow)
              if power.base.is_Symbol and power.exp.has(name)}
    above = {name: sympy.Dummy(positive=True)} if name.is_nonnegative else {}
    places = set()
    for part in sympy.Mul.make_args(sympy.factor(slope).as_independent(name, as_Add=False)[1]):
        if any(decide.asks(part.xreplace(raised | above), relation) == [] for relation in (decide.GE, decide.LE)):
            continue
        of, times = part.as_base_exp()
        of = of.args[0] if isinstance(of, AS_IT_IS_ALONE) else of
        if not (times.is_Integer and times % 2 and of.is_polynomial(name) and sympy.degree(of, name) == 1):
            return None
        rise, rest = sympy.Poly(of, name).all_coeffs()
        places.add(sympy.cancel(-rest / rise))
    return tuple(places) if len(places) <= 1 else None


def _of_one_way(factor, low, high):
    """The same of one that only rises or only falls."""
    ends = [factor.at(end) for end in (low, high)]
    if None in ends or any(end.is_real is False for end in ends):
        return None
    asked = _above_0(ends)
    if asked == []:
        return []
    if factor.base.free_symbols - {factor.name}:
        is_a_pole = factor.is_one_where_0()
    else:
        place = _only_zero(factor)
        is_a_pole = None if place is None else factor.is_a_pole(place)
    return factor.unless_a_pole(asked, is_a_pole)


def _only_zero(factor):
    """Where one with numbers alone in it that only rises or only falls is 0; or None where none is found."""
    before = None
    beside = (side * sympy.Rational(2) ** power for power in range(-MOST_DOUBLED, MOST_DOUBLED) for side in (1, -1))
    for place in (sympy.S.Zero, *beside):
        value = factor.at(place)
        if value is None or value.is_real is not True:
            continue
        if _is_zero(value):
            return place
        side = sympy.sign(value)
        if before is not None and before[1] == -side:
            return _zero(factor, *sorted([before[0], place]))
        before = place, side
    return None


def _where_0(value, name):
    """Where one that only rises or only falls is 0, with each thing done to the name undone in turn, as √x − a is at a²; or
    None where the name is in it more than once. A root of an even index is not below 0, which is not asked."""
    level = sympy.S.Zero
    while value != name:
        if value.is_Add or value.is_Mul:
            rest, inner = value.as_independent(name, as_Add=value.is_Add)
            if inner.func == value.func:
                return None
            level, value = level - rest if value.is_Add else level / rest, inner
        elif value.is_Pow and value.exp.is_Rational and value.exp > 0 and (value.exp.p % 2 == 1 or value.exp.q % 2 == 0):
            level, count = level ** value.exp.q, value.exp.p
            level, value = level if count == 1 else rows.OddRoot(level, sympy.Integer(count)), value.base
        elif value.is_Pow and not value.base.has(name):
            level, value = sympy.log(level) / sympy.log(value.base), value.exp
        elif isinstance(value, rows.OddRoot):
            level, value = level ** value.args[1], value.args[0]
        elif type(value) in UNDONE:
            level, value = UNDONE[type(value)](level), value.args[0]
        else:
            return None
    return level


def _is_apart(factor):
    """Whether the line is shown to have a pole wherever a factor of it is 0, but at single values of the letters: what is
    over the factor is not 0 there, and the line has no edge there (`_Factor.edges`), beside which it might be smaller
    than over it. Two that have no factor in common can have a root in common, as x − a and √x − √a, so each is
    to be on one side of 0 throughout, or not to be 0 where the other is (`_have_no_root_in_common`)."""
    parts = [part.base if part.is_Pow and part.exp.is_Rational else part for part in sympy.Mul.make_args(factor.over)]
    return not factor.is_within and factor.power >= 1 and all(
        part.has(factor.name) and (_is_on_one_side(part, factor.name) or _have_no_root_in_common(factor, part, factor.base))
        or not part.has(factor.name) and _is_zero(part) is False for part in (*parts, *factor.edges()))


def _have_no_root_in_common(factor, *both):
    """Whether two parts of a line are shown to be 0 nowhere together, but at single values of the letters: as polynomials
    in the name, or in one function of it as eˣ, by their resultant, and otherwise by what the one is where the other is 0,
    if that is written."""
    name = factor.name
    one, other = (part.args[0] if isinstance(part, AS_IT_IS_ALONE) else part for part in both)
    try:
        _, options = sympy.parallel_poly_from_expr((one, other))
        of = [each for each in options.gens if each.has(name)]
    except sympy.PolynomialError:
        of = []
    if len(of) == 1 and _is_zero(sympy.resultant(one, other, *of)) is False:
        return True
    for root_of, value in ((one, other), (other, one)):
        place = _where_0(root_of, name) if _way(root_of, name) is not None else None
        at = None if place is None or place.has(*NOT_FINITE) else factor.value_at(value, place)
        if at is not None and _is_zero(at) is False:
            return True
    return False


def _of_the_second(factor, coefficients, low, high):
    """The same of one of the second degree with a letter in it that has no factors."""
    square, slope, rest = coefficients
    if not _is_apart(factor):
        return None
    under = decide.asks(sympy.factor(4 * square * rest - slope ** 2), decide.GT)
    if under == [] or {low, high} == set(INFINITIES):
        if under is None:
            raise Diverges
        return under
    if _is_but_at_numbers(under):
        return under
    return _of_one_turn(factor, -slope / (2 * square), sympy.expand(4 * square * rest - slope ** 2) * square, low, high)


def _is_but_at_numbers(asked):
    """Whether what is asked holds but at single values of the letters."""
    return asked is not None and all(one.relation == decide.NE for one in asked)


def _of_one_turn(factor, turn, at_turn, low, high):
    """The same of one that goes one way to `turn` and the other past it, where it has the sign of `at_turn`."""
    ends = [factor.at(end) for end in (low, high)]
    beside = sympy.Mul(*(_less(end, turn) for end in (low, high)))
    if None in ends:
        return None
    if decide.asks(beside, decide.GE) == []:
        return _on_one_side(ends)
    if decide.asks(beside, decide.LT) == []:
        return decide.both(_on_one_side(ends), _on_one_side([ends[0], at_turn]))
    # Where it turns is on one side of the ends or between them as the letters are. What is above 0 in the one case or in
    # the other is written in no statement, and the letters are said in its place (pieces.said).
    return [decide.Asked(sympy.Min(sympy.Mul(*ends), sympy.Max(ends[0] * at_turn, beside)), decide.GT)]


def _of_waves(factor, waved, low, high):
    """The same of one in the waves of one thing."""
    if low in INFINITIES or high in INFINITIES:
        return None
    if not factor.over.free_symbols - {factor.name} and low.is_number and high.is_number:
        places = waved.poles(low, high)
        return None if places is None else factor.asked_at(places, low, high)
    return waved.asks(low, high) if _is_apart(factor) else None


def _by_a_change_of_side(factor, low, high):
    """The same of one with numbers alone in it between two numbers: a pole where it goes from one side of 0 to the other,
    and otherwise nothing told."""
    if factor.at(low) is None or factor.at(high) is None or low in INFINITIES or high in INFINITIES:
        return None
    for end in (low, high):
        if _is_zero(factor.at(end)) and factor.is_a_pole(end):
            raise Diverges
    step = (high - low) / PARTS
    before, side = low, None
    for index in range(PARTS + 1):
        place = low + step * index
        value = factor.at(place)
        now = None if value is None or not value.is_real else sympy.sign(sympy.N(value, DIGITS))
        if now is None:
            return None
        if side is not None and now * side == -1:
            if factor.is_a_pole(_zero(factor, before, place)):
                raise Diverges
            return None
        if now != 0:
            before, side = place, now
    return None


def _zero(factor, low, high):
    """Where a factor that is on either side of 0 at two numbers is 0 between them, as a decimal."""
    low, high = sympy.N(low, DIGITS), sympy.N(high, DIGITS)
    side = sympy.sign(factor.at(low))
    for _ in range(3 * DIGITS):
        middle = (low + high) / 2
        if factor.at(sympy.nsimplify(middle, rational=True, tolerance=1e-6)) == 0:
            return sympy.nsimplify(middle, rational=True, tolerance=1e-6)
        low, high = (middle, high) if sympy.sign(factor.at(middle)) == side else (low, middle)
    return low


def is_too_large(line, name):
    """Whether the area under a line far off, or the sum of its terms, is shown to be infinite, for all but single values
    of its letters."""
    far = leading(line, name)
    return far is not None and bool(far[1] >= (-1, -1))


def leading(line, name):
    """What a line comes to far off but for what is small beside it: c and (p, q) for c·xᵖ·(ln x)^q, with PAST for p where it
    grows past any power, and UNDER where it is under any; for all but single values of its letters. None where it is not
    told, as of one that swings."""
    if not line.has(name):
        return (line, (0, 0)) if _is_zero(line) is False else None
    if line == name:
        return sympy.S.One, (1, 0)
    if line.is_rational_function(name):
        above, under = (sympy.Poly(part, name) for part in sympy.fraction(sympy.cancel(sympy.together(line))))
        times = above.LC() / under.LC()
        return (times, (above.degree() - under.degree(), 0)) if _is_zero(times) is False else None
    parts = [leading(part, name) for part in line.args] if not line.is_Pow else [leading(line.base, name)]
    if None in parts:
        return None
    if line.is_Add:
        most = max(order for _, order in parts)
        whole = sympy.Add(*(times for times, order in parts if order == most))
        return None if _is_zero(whole) is not False or most == PAST and len(parts) > 1 and \
            sum(order == PAST for _, order in parts) > 1 else (whole, most)
    if line.is_Mul:
        orders = [order for _, order in parts]
        if PAST in orders and UNDER in orders:
            return None
        return sympy.Mul(*(times for times, _ in parts)), PAST if PAST in orders else UNDER if UNDER in orders \
            else tuple(map(sum, zip(*orders)))
    (times, order), *others = parts
    if line.is_Pow and line.exp.has(name):
        return leading(sympy.exp(line.exp * sympy.log(line.base)), name) if not line.base.has(name) and line.base.is_positive \
            else None
    if line.is_Pow:
        if not line.exp.is_Rational or not line.exp.is_Integer and _side(times) != 1:
            return None
        return times ** line.exp, (UNDER if line.exp < 0 else PAST) if order == PAST else \
            (PAST if line.exp < 0 else UNDER) if order == UNDER else tuple(each * line.exp for each in order)
    return None if others else _of_a_function(line, name, times, order)


def _of_a_function(line, name, times, order):
    """The same of a function of one thing, which comes to `times` with `order` itself."""
    side = _side(times)
    if isinstance(line, sympy.exp):
        if order > (0, 0):
            return None if side is None or order[0] == 0 else (sympy.S.One, PAST if side > 0 else UNDER)
        return (sympy.exp(times) if order == (0, 0) else sympy.S.One), (0, 0)
    if isinstance(line, sympy.log):
        # Of what may be above 0 or below it, as a·x is, it is real where that is above.
        return (order[0] * sympy.S.One, (0, 1)) if side != -1 and order[0] not in (0, *INFINITIES) else None
    if isinstance(line, sympy.Abs):
        return None if side is None else (side * times, order)
    if isinstance(line, (sympy.atan, sympy.tanh, sympy.erf)) and side is not None and order != UNDER:
        if order > (0, 0):
            return side * (sympy.pi / 2 if isinstance(line, sympy.atan) else 1), (0, 0)
    needed = rows.needed(line)
    if order == (0, 0) and needed is not None and rows.record_of(line).ends:
        return _at_its_end(line, name, times, needed)
    if order < (0, 0) and order != UNDER:
        # What goes to 0: the function is what it is at 0, or where that is 0 as what it is of.
        at = line.func(0)
        return (at, (0, 0)) if at.is_finite and at != 0 else (times, order) if isinstance(line, AS_IT_IS) else None
    return None


def _at_its_end(line, name, end, needed):
    """The same of a function of what comes to an end of where it is real, at which it has a value: that, or where it is 0
    how it goes to it. sin, cos and cosh, which undo those that have one, turn there as u²/2, so it goes as √(2u) for a
    u from the end, which is half as often 0 as what it is of. None of what comes to no end, or from past it."""
    for one in needed.bounds:
        if _is_zero(end - one.bound):
            beside = leading(one.value - one.bound, name)
            if beside is None or _side(beside[0]) != (1 if one.relation == decide.GE else -1):
                return None
            at = line.func(one.bound)
            return (at, (0, 0)) if at != 0 else (sympy.sqrt(2 * abs(beside[0])), tuple(each / sympy.Integer(2) for each in beside[1]))
    return None


def _side(value):
    """Which side of 0 a value is on for all but single values of its letters, or None."""
    for relation, side in ((decide.GT, 1), (decide.LT, -1)):
        asked = decide.asks(value, relation)
        if asked is not None and all(one.relation == decide.NE for one in asked):
            return side
    return None
