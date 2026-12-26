"""The solutions of an equation with numbers for its other names, by mpmath
alone, held to the equation as it is typed.

They come from the structure (`pieces.py`) and from a search that knows none:
where the sides cross on the real line from −REACH to REACH, and where Newton's
method settles from starts drawn at random. A number the structure gives that
is no solution costs nothing, as each is put in the equation. A solution no
source gives is what would make the judge blind, and the search is the guard
on that: what it alone finds is told apart.
"""

from collections import namedtuple

import mpmath as mp

from . import pieces
from .values import NoValue, Unread, folded, has, tidy, value

REACH = 60
# How near the sides are to be, beside their size, and how near two numbers
# are to be one solution.
EQUAL = mp.mpf(10) ** -24
SAME = mp.mpf(10) ** -12
FINE = 400
LARGE = 8
# By no whole number of any function's periods.
FURTHER = mp.mpf("1.1234567"), mp.mpf("3.1234567")
# The solutions found; those of them the structure does not give; whether it
# was read; and whether some are of a row that has no end.
Truth = namedtuple("Truth", "solutions searched read endless")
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


def solves(equation, name, z, at):
    """Whether the sides are equal at `z`, and have a value at `z` written to
    20 digits. Where the equation has no value at a number and tends to equality
    beside it, as (√x − 2)/(x − 4) = 1/4 does at 4, the number is no solution,
    and Newton's method still comes to it. Nor is a number past LARGE where the
    sides are as equal further out, as those of tan⁻¹ x = π/2 and tan x = i are."""
    z = snapped(z)
    short = mp.mpc(mp.mpf(mp.nstr(z.real, 20)), mp.mpf(mp.nstr(z.imag, 20)))
    try:
        if not _equal(equation, name, z, at):
            return False
        _sides(equation, name, short, at)
        return abs(z) < LARGE or not all(_equal(equation, name, by * z, at) for by in FURTHER)
    except ERRORS:
        return False


def solves_exactly(equation, name, one, at):
    """Whether what the structure `one` is solves the equation, worked out to
    FINE digits, as a number that is 10⁻⁵⁰ from one with no value has to be; or
    None where the equation still has no value at it."""
    with mp.workdps(FINE):
        try:
            return _equal(equation, name, value(one, at), at)
        except ERRORS:
            return None


def holds(equation, name, z, at):
    """Whether the sides are equal at `z`, a solution or one of a stretch."""
    try:
        return _equal(equation, name, z, at)
    except ERRORS:
        return False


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
    """The solutions the structure gives, and whether any is far; or Unread."""
    found, distant = [], []
    try:
        tried = pieces.candidates(equation, name, at)
    except ERRORS as error:
        raise Unread(repr(error)) from None
    for z, far in tried:
        if not mp.isfinite(z):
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
    return once(found + distant), endless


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
        found, endless, read = *structural(equation, name, at), True
    except Unread:
        found, endless, read = [], False, False
    searched = [z for z in _searched(equation, name, at, draws) if not any(near(z, other) for other in found)]
    return Truth(once(found + searched), searched, read, endless)
