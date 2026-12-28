"""The solutions of an equation with numbers for its other names, by mpmath
alone, held to the equation as it is typed.

They come from the structure (`pieces.py`) and from a search that knows none:
where the sides cross on the real line from −REACH to REACH, and where Newton's
method settles from starts drawn at random. A number the structure gives that
is no solution costs nothing, as each is put in the equation. A solution no
source gives is what would make the judge blind, and the search is the guard
on that: what it alone finds is told apart.
"""

import itertools
from collections import namedtuple

import mpmath as mp

from . import pieces
from .values import LONGEST, MINUS, ON_AN_EDGE, Divided, NoValue, TooLong, Unread, even_roots, folded, has, tidy, value

REACH = 60
# How near the sides are to be, beside their size, and how near two numbers
# are to be one solution.
EQUAL = mp.mpf(10) ** -24
# And how near they are beside a solution, for it to be one of a stretch.
LEVEL = mp.mpf(10) ** -45
SAME = mp.mpf(10) ** -12
# The digits what is near is held to, and by how much of itself a number is
# moved to see how fast the sides part; and those that two sides equal to as
# many are held to again.
FINE = 400
FAR = 4000
SPARE = 30
MOST_ROOTS = 4
BESIDE = mp.mpf(10) ** -20
# The solutions found; those of them the structure does not give; whether it
# was read; whether some are of a row that has no end; and whether one is too
# large to be held.
Truth = namedtuple("Truth", "solutions searched read endless large", defaults=(False,))
ERRORS = (NoValue, ZeroDivisionError, ValueError, OverflowError)


def snapped(z):
    """A number with a part that is nothing beside the other made exactly real
    or imaginary: a root on a cut is judged on it, not a hair to one side."""
    return tidy(z, mp.mpf(10) ** 8 * abs(z))


def is_real(z):
    return abs(z.imag) <= mp.mpf(10) ** -20 * (1 + abs(z))


def near(one, other):
    return abs(one - other) <= SAME * (1 + abs(one))


def _sides(equation, name, z, at):
    held = {**at, name: z}
    return value(equation[1], held), value(equation[2], held)


def _equal(equation, name, z, at, least=EQUAL):
    left, right = _sides(equation, name, z, at)
    return bool(abs(left - right) <= least * (1 + abs(left) + abs(right)))


def _is_beside(equation, name, z, at):
    """Whether a number at which the sides are near 0 apart is beside one at
    which they are 0 apart, by one step of Newton's method to FINE digits. The
    sides of ½·3ˣ = 5·10^(x/2) are 10⁻²⁴ apart at −50, as both are near 0, and
    those of tan x = i at 60i, as the one tends to the other: the step is long."""
    with mp.workdps(FINE):
        def difference(y):
            left, right = _sides(equation, name, y, at)
            return left - right
        here, size = difference(z), max(map(abs, _sides(equation, name, z, at)))
        # Equal but for the last digits, as the sides of an identity are, and as those of
        # e^(−e⁷) + 1 = 1 are to as few digits as these.
        if abs(here) <= mp.mpf(10) ** (SPARE - FINE) * size:
            with mp.workdps(FAR):
                return bool(abs(difference(z)) <= mp.mpf(10) ** (SPARE - FAR) * size)
        for by in (BESIDE, -BESIDE):
            by *= z if z else 1
            try:
                slope = (difference(z + by) - here) / by
            except ERRORS:
                continue
            return slope != 0 and near(z, z - here / slope)
        return False


def solves(equation, name, z, at):
    """Whether the sides are equal at `z`, and have a value at `z` written to
    20 digits. Where the equation has no value at a number and tends to equality
    beside it, as (√x − 2)/(x − 4) = 1/4 does at 4, the number is no solution,
    and Newton's method still comes to it."""
    z = snapped(z)
    short = mp.mpc(mp.mpf(mp.nstr(z.real, 20)), mp.mpf(mp.nstr(z.imag, 20)))
    try:
        if not _equal(equation, name, z, at):
            return False
        _sides(equation, name, short, at)
        return _is_beside(equation, name, z, at)
    except ERRORS:
        return False


def _is_equal_to_the_last(equation, name, one, at):
    """Whether the sides are equal at what the structure `one` is, worked out again to more digits, but for the last
    of either: as those of ∛(x³) = −2 are at 2·e^(πi/3), whose cube is −8, and are at no number beside it."""
    for digits in (FINE, FAR):
        with mp.workdps(digits):
            left, right = _sides(equation, name, value(one, at), at)
            if abs(left - right) > mp.mpf(10) ** (SPARE - digits) * max(abs(left), abs(right)):
                return False
    return True


def solves_exactly(equation, name, one, at):
    """Whether what the structure `one` is solves the equation, worked out to
    FINE digits, as a number that is 10⁻⁵⁰ from one with no value has to be; or
    None where the equation still has no value at it, or those digits are too
    few to tell, as the sides move by more than they are apart with the last."""
    with mp.workdps(FINE):
        try:
            z = value(one, at)
            if _equal(equation, name, z, at) and (
                    _is_beside(equation, name, z, at) or _is_equal_to_the_last(equation, name, one, at)):
                return True
            (left, right), (moved, other) = (
                _sides(equation, name, y, at) for y in (z, z * (1 + mp.mpf(10) ** (20 - FINE))))
            return False if abs(moved - other - left + right) <= abs(left - right) else None
        except ERRORS:
            return None


def divides(equation, name, one, at):
    """Whether the equation divides by 0 at what the structure `one` is, or
    `one` does itself."""
    with mp.workdps(FINE):
        try:
            _sides(equation, name, value(one, at), at)
        except Divided:
            return True
        except ERRORS:
            pass
        return False


def is_blank(equation, name, one, at):
    """Whether the equation has no value at what the structure `one` is, or `one` has none itself: to the digits
    the numbers have where they are on an edge of what one has a value at, and else to FINE, as tanh 119 is 10⁻¹⁰³
    from 1, where tanh⁻¹ has no value, or to FAR. None where those are too few to tell."""
    for digits in (mp.mp.dps,) if at.get(ON_AN_EDGE) else (FINE, FAR):
        with mp.workdps(digits):
            try:
                _sides(equation, name, value(one, {**at, ON_AN_EDGE: True}), {**at, ON_AN_EDGE: True})
            except TooLong:
                return None
            except ERRORS:
                continue
            return False
    return True


def solves_with_minus(equation, name, z, at):
    """Whether a number solves the equation with some of its roots of an even
    index taken as minus what they are."""
    found = even_roots(equation, name)[:MOST_ROOTS]
    return any(solves(equation, name, z, {**at, MINUS: signs})
               for count in range(1, len(found) + 1) for signs in itertools.combinations(found, count))


def holds(equation, name, z, at):
    """Whether the sides are equal at `z`."""
    try:
        return _equal(equation, name, z, at)
    except ERRORS:
        return False


def is_level(equation, name, z, at):
    """Whether the sides are equal at `z`, a number beside a solution, as along a stretch of them. To more digits
    than a solution is held to, as tanh x is 1 less 10⁻²⁶ at 30 and beside it; and beside the sides alone, as
    what is divided by e¹⁴⁴ is near 0 and is not 0, but on an edge, where 0 is one to the digits there are."""
    try:
        left, right = _sides(equation, name, z, at)
    except ERRORS:
        return False
    return bool(abs(left - right) <= LEVEL * (bool(at.get(ON_AN_EDGE)) + abs(left) + abs(right)))


def is_nearly(equation, name, z, at):
    """Whether `z` may be a solution with fewer digits than it is held to, as
    a root of a long polynomial is."""
    try:
        return _equal(equation, name, z, at, mp.mpf(10) ** -8)
    except ERRORS:
        return False


def settled(equation, name, z, at):
    """The solution Newton's method comes to from `z`, or None."""
    def difference(y):
        left, right = _sides(equation, name, y, at)
        return left - right
    z = mp.mpc(z)
    try:
        for _ in range(60):
            here = difference(z)
            if here == 0:
                break
            by = mp.mpf(10) ** -20 * (1 + abs(z))
            slope = (difference(z + by) - here) / by
            if slope == 0:
                return None
            z -= here / slope
            if abs(z) < mp.mpf(10) ** -30:
                z = mp.mpc(0)
                break
            if abs(here / slope) < mp.mpf(10) ** -42 * abs(z):
                break
            if not mp.isfinite(z) or abs(z) > 1e6:
                return None
        else:
            return None
    except ERRORS:
        return None
    return snapped(z) if solves(equation, name, z, at) else None


def once(numbers):
    found = []
    for z in numbers:
        if not any(near(z, other) for other in found):
            found.append(z)
    return found


def _crossings(equation, name, at, steps):
    """Where the difference of the sides changes sign on the real line."""
    found, before = [], None
    with mp.workdps(18):
        for step in range(steps + 1):
            # Off the whole numbers, where many an equation has no value.
            x = mp.mpf(-REACH) + mp.mpf(2 * REACH) * step / steps + mp.mpf("0.0137")
            try:
                left, right = _sides(equation, name, mp.mpc(x), at)
            except ERRORS:
                before = None
                continue
            here = left - right
            if abs(here.imag) > 1e-12 * (1 + abs(here)):
                before = None
                continue
            if before is not None and (before[1] > 0) != (here.real > 0):
                found.append((before[0] + x) / 2)
            before = (x, here.real)
    return found


def _searched(equation, name, at, draws):
    """Solutions found with no knowledge of the structure: fewer steps and
    starts for an equation with other names, which is asked at many of them."""
    steps, starts = (300, 10) if at else (800, 24)
    tried = [mp.mpc(draws.uniform(-8, 8), draws.uniform(-8, 8)) for _ in range(starts)]
    tried += [mp.mpc(x) for x in _crossings(equation, name, at, steps)]
    found = [settled(equation, name, z, at) for z in tried]
    return once([z for z in found if z is not None and abs(z) <= 4 * REACH])


def structural(equation, name, at):
    """The solutions the structure gives, whether any is far, and whether one
    is too large to be held; or Unread."""
    found, distant, large = [], [], False
    try:
        tried = pieces.candidates(equation, name, at)
    except ERRORS as error:
        raise Unread(repr(error)) from None
    for z, far in tried:
        if not mp.isfinite(z):
            continue
        if z and abs(mp.log(abs(z))) > LONGEST:
            large = large or solves_exactly(equation, name, z, at) is not False
            continue
        z = snapped(z)
        if not solves(equation, name, z, at):
            better = settled(equation, name, z, at) if is_nearly(equation, name, z, at) else None
            if better is None or not near(better, z):
                continue
            z = better
        (distant if far else found).append(z)
    # A far one is among the others where the function round it brings it back.
    endless = any(not is_real(z) and not any(near(z, other) for other in found) for z in distant)
    return once(found + distant), endless, large


def truth(equation, name, at, draws):
    """The solutions of the equation with the numbers `at` for its other
    names; `draws` is the random.Random the search starts from."""
    if not has(equation, name):
        if abs(value(equation[1], at) - value(equation[2], at)) <= EQUAL:
            raise Unread("every number")
        return Truth([], [], True, False)
    try:
        equation = folded(equation, name, at)
    except NoValue:
        return Truth([], [], True, False)
    try:
        found, endless, large, read = *structural(equation, name, at), True
    except Unread:
        found, endless, large, read = [], False, False, False
    searched = [z for z in _searched(equation, name, at, draws) if not any(near(z, other) for other in found)]
    return Truth(once(found + searched), searched, read, endless, large)
