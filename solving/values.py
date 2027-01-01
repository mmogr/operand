"""What a structure comes to at numbers, worked out with mpmath alone, to 50
digits. Every function has its principal value, but that an odd root of a
negative real number is the real one, as in the app.

An integral from one number to another, a sum, a product, a limit and a
derivative are worked out by their definitions (`_of_a_name`): an integral by
quadrature, and a limit and a derivative at places so near that what is left
is past the digits. What an integral divides by is looked at for a 0 on the way.

A part of a value that is nothing beside the rest is made exactly 0, as (1 +
i√3)³ is −8 and not −8 with 10⁻⁵⁰·i: which side of a cut a value is on, and
which cube root it has, turn on that part.
"""

import math

import mpmath as mp

mp.mp.dps = 50
I = mp.mpc(0, 1)
CONSTANTS = {"pi": mp.pi, "e": mp.e, "i": I}
# The key of the whole number of a family among the names.
WHOLE = "whole-number"
# The key among the names of the roots, each as its structure's text, that are
# taken as minus their value.
MINUS = "minus"
# The key among the names that has what a function gives be 0 where it is nothing beside 1, and so what
# is divided by 0 at numbers that are on an edge to 50 digits have no value there.
ON_AN_EDGE = "on an edge"
# What is nothing beside a value, or beside what it was made from, with 50
# digits; with more, all but the last 12 of them count.
NOTHING = mp.mpf(10) ** -38
# The largest natural logarithm of a value that is held: 50 digits of the
# logarithm of a larger one give too few of the value.
LONGEST = mp.mpf(10) ** 28
# The digits from which a value is held to be told from another it is nothing
# beside, as e^(−e⁷) is beside 1, and so the largest logarithm is theirs.
TELLING = 1000
# How large a value of tan, sec, csc or cot is one worked out beside a number
# at which it has none.
POLE = mp.mpf(10) ** 40


class NoValue(Exception):
    """The structure has no value at the numbers."""


class Divided(NoValue):
    """It would divide by 0."""


class TooLong(NoValue):
    """It may have one, of too many digits to be held here."""


class Unread(Exception):
    """The structure holds what is not worked out here."""


class Untold(Unread):
    """What it comes to is not told to the digits that are wanted."""


def _secant(of):
    return lambda z: 1 / of(z)


FUNCTIONS = {
    "sin": mp.sin, "cos": mp.cos, "tan": mp.tan, "sec": _secant(mp.cos), "csc": _secant(mp.sin), "cot": mp.cot,
    "asin": mp.asin, "acos": mp.acos, "atan": mp.atan,
    "sinh": mp.sinh, "cosh": mp.cosh, "tanh": mp.tanh, "coth": mp.coth,
    "asinh": mp.asinh, "acosh": mp.acosh, "atanh": mp.atanh, "exp": mp.exp,
    "abs": lambda z: abs(z), "degrees": lambda z: z * mp.pi / 180,
}
# Those that are too long to be held where the real part is large.
STEEP = ("exp", "sinh", "cosh", "tanh", "coth")
# And those that are where the imaginary part is.
TURNED = ("sin", "cos", "tan", "sec", "csc", "cot")


def fraction(part):
    """A whole number or a quotient of two, as (p, q) in lowest terms with q
    above 0; or None."""
    if isinstance(part, int):
        return part, 1
    if not isinstance(part, list):
        return None
    if part[0] == "div" and all(isinstance(item, int) for item in part[1:]) and part[2]:
        shared = math.gcd(part[1], part[2]) * (1 if part[2] > 0 else -1)
        return part[1] // shared, part[2] // shared
    if part[0] == "mul" and len(part) == 3 and part[1] == -1 and fraction(part[2]):
        p, q = fraction(part[2])
        return -p, q
    return None


def _nothing():
    return NOTHING if mp.mp.dps <= 120 else mp.mpf(10) ** (12 - mp.mp.dps)


def tidy(z, beside=0):
    """`z` with a part that is nothing beside it, or beside `beside`, made 0."""
    z = mp.mpc(z)
    real, imaginary = abs(z.real), abs(z.imag)
    if imaginary == 0 and not beside:
        return z
    least = _nothing() * max(real, imaginary, beside)
    if real > least and imaginary > least:
        return z
    return mp.mpc(0 if real <= least else z.real, 0 if imaginary <= least else z.imag)


def root(z, index):
    """The root of `z` the app gives: the real one of a real number where
    there is one, else the principal one."""
    if z == 0:
        return mp.mpc(0)
    if index % 2 and z.imag == 0 and z.real < 0:
        return mp.mpc(-mp.root(-z.real, index))
    return mp.exp(mp.log(z) / index)


def _whole(z):
    """The whole number a value is, as (it, 1), where it is one; or None."""
    near = mp.nint(z.real)
    return (int(near), 1) if abs(z - near) <= _nothing() and abs(near) < 1000 else None


def _root_taken(part, z, index, at):
    """The root of `z` that `part` is, or minus it where `at` says so."""
    return -root(z, index) if str(part) in at.get(MINUS, ()) else root(z, index)


def _power(part, base, at):
    exponent = part[2]
    whole = fraction(exponent)
    if not whole:
        exponent = value(exponent, at)
        whole = _whole(exponent)
    if whole:
        p, q = whole
        if base == 0:
            if p < 0:
                raise Divided
            return mp.mpc(0 if p else 1)
        if abs(p) * abs(mp.log(abs(base))) > LONGEST:
            raise TooLong
        return (_root_taken(part, base, q, at) if q > 1 else base) ** p
    if base == 0:
        if exponent.real > 0:
            return mp.mpc(0)
        raise NoValue
    if _is_too_long(mp.log(base) * exponent):
        raise TooLong
    return mp.exp(mp.log(base) * exponent)


def _is_too_long(logarithm):
    return abs(logarithm) > (LONGEST if mp.mp.dps < TELLING else mp.mp.dps)


def _applied(head, z):
    if head in ("ln", "log"):
        if z == 0:
            raise NoValue
        return mp.log(z) / (mp.log(10) if head == "log" else 1)
    if head in STEEP and _is_too_long(z.real) or head in TURNED and abs(z.imag) > LONGEST:
        raise TooLong
    if head not in FUNCTIONS:
        raise Unread(head)
    try:
        found = FUNCTIONS[head](z)
    except ZeroDivisionError:
        raise (Divided if head in TURNED else NoValue) from None
    except ValueError:
        raise NoValue from None
    if head in TURNED[2:] and abs(found) > POLE:
        raise Divided
    return found


def value(part, at):
    """The number `part` is with the numbers `at` gives its names; or NoValue.
    A decimal of mpmath's may stand in a structure as a number."""
    if isinstance(part, (int, mp.mpf, mp.mpc)):
        return mp.mpc(part)
    if isinstance(part, str):
        return mp.mpc(at[part])
    head, parts = part[0], part[1:]
    if head == "constant":
        if parts[0] == WHOLE:
            return mp.mpc(at[WHOLE])
        if parts[0] not in CONSTANTS:
            raise Unread(parts[0])
        return mp.mpc(CONSTANTS[parts[0]])
    if head == "decimal":
        return mp.mpc(parts[0]) / mp.mpf(10) ** parts[1]
    if head == "pow":
        return tidy(_power(part, value(parts[0], at), at))
    if head in RUNS or head == "derivative":
        return tidy(_of_a_name(part, at))
    if head in ("sqrt", "root"):
        index = (2, 1) if head == "sqrt" else fraction(parts[1])
        if not index or index[1] != 1 or index[0] < 1:
            raise Unread("a root of no whole index")
        return tidy(_root_taken(part, value(parts[0], at), index[0], at))
    held = [value(item, at) for item in parts]
    if head == "add":
        return tidy(mp.fsum(held), max(map(abs, held)))
    if head == "mul":
        return tidy(mp.fprod(held))
    if head == "div":
        if held[1] == 0:
            raise Divided
        return tidy(held[0] / held[1])
    if len(held) != 1:
        raise Unread(head)
    if at.get(ON_AN_EDGE):
        # What is a whole number to the digits it has is that one: cos⁻¹ of 1 and 10⁻⁵⁰ more is 10⁻²⁵, and of 1 is 0.
        z, least = held[0], _nothing()
        z = mp.mpc(mp.nint(z.real)) if abs(z - mp.nint(z.real)) <= least else z
        if head in ("atanh", "atan") and abs(z * z - (1 if head == "atanh" else -1)) <= least:
            raise NoValue
        found = tidy(_applied(head, z), 1)
        if (head, abs(found)) in (("tanh", 1), ("exp", 0)):
            # It is never that, and is to all the digits there are.
            raise TooLong
        return found
    return tidy(_applied(head, held[0]))


# What runs over a name, which is then no name of the whole.
RUNS = ("integral", "sum", "product", "limit", "limit-left", "limit-right")
# How many places between its ends what an integral divides by is looked at, and how many parts it is worked out in.
LOOKED_AT, PARTS, MOST_KEPT = 48, 4, 20_000
_KEPT = {}


def _of_a_name(part, at):
    """What runs over a name comes to, which is kept, as one is asked for at the same numbers many times."""
    key = str(part), mp.mp.dps, *((name, at[name]) for name in sorted(names(part)) if name in at)
    if len(_KEPT) > MOST_KEPT:
        _KEPT.clear()
    if key not in _KEPT:
        try:
            _KEPT[key] = _worked_out(part, at)
        except (NoValue, Untold) as none:
            _KEPT[key] = none
    if isinstance(_KEPT[key], Exception):
        raise _KEPT[key]
    return _KEPT[key]


def _worked_out(part, at):
    head, body, name, *ends = part

    def of(number):
        return value(body, {**at, name: number})
    if head == "derivative":
        return _slope(of, mp.mpf(value(name, at).real))
    ends = [_end(end, at) for end in ends]
    if head == "integral":
        return _area(of, body, name, at, *ends)
    if head in ("sum", "product"):
        low, high = ends
        if any(not mp.isinf(end) and _whole(mp.mpc(end)) is None for end in ends) or high < low:
            raise NoValue
        if mp.isinf(high):
            return _without_end(body, name, at, low) if head == "sum" else mp.nprod(lambda number: of(mp.mpf(number)), [low, high])
        terms = [of(mp.mpf(number)) for number in range(int(mp.nint(low)), int(mp.nint(high)) + 1)]
        return mp.fsum(terms) if head == "sum" else mp.fprod(terms)
    return _near(of, ends[0], {"limit-left": (-1,), "limit-right": (1,)}.get(head, (1, -1)))


def _without_end(body, name, at, low):
    """A sum to ∞, each of the terms of its line by itself: of a/k² + 1/2ᵏ together the sum is found to three digits."""
    found = mp.mpf(0)
    for part in body[1:] if isinstance(body, list) and body[0] == "add" else [body]:
        def of(number, part=part):
            return value(part, {**at, name: mp.mpf(number)})
        one = mp.nsum(of, [low, mp.inf])
        if abs(of(low) + mp.nsum(of, [low + 1, mp.inf]) - one) > mp.mpf(10) ** (8 - mp.mp.dps) * max(1, abs(one)):
            raise Untold("a sum that is not told")
        found += one
    return found


def _end(end, at):
    if end == ["constant", "infinity"]:
        return mp.inf
    found = value(end, at)
    if found.imag:
        raise Untold("an end that is not real")
    return found.real


def _near(of, target, sides):
    """What a function comes to as its number goes to a target, from each of some sides."""
    digits = mp.mp.dps
    with mp.workdps(6 * digits + 60):
        step = mp.mpf(10) ** (2 * digits)
        found = [of(step if mp.isinf(target) else target + side / step) for side in ((1,) if mp.isinf(target) else sides)]
        size = max(1, *map(abs, found))
        if any(abs(one - found[0]) > size * mp.mpf(10) ** (-digits // 2) for one in found):
            raise NoValue
        if size > mp.mpf(10) ** (digits // 2):
            # It goes on without end, or is as large as 37³⁷ is, and then it is as large nearer to the target.
            nearer = of(100 * step if mp.isinf(target) else target + sides[0] / (100 * step))
            if abs(nearer - found[0]) > size * mp.mpf(10) ** (-digits // 2):
                raise NoValue
        mean = mp.fsum(found) / len(found)
        # What is left of a step beside the target is no number: sin t/(t + 3) goes to 0.
        return mean if abs(mean) > mp.mpf(10) ** -digits else mp.mpf(0)


def _slope(of, number):
    # Both are worked out to the digits that _near asks for.
    return _near(lambda step: (of(number + step) - of(number)) / step, mp.mpf(0), (1, -1))


def _divided_by(part, name):
    """What a structure divides by, or has the logarithm of, with a name in it."""
    if not isinstance(part, list) or part[0] in ("constant", "decimal"):
        return []
    found = [one for item in part[1:] for one in _divided_by(item, name)]
    own = part[2] if part[0] == "div" else part[1] if part[0] in ("ln", "log") or part[0] == "pow" and (
        fraction(part[2]) or (0, 1))[0] < 0 else None
    return found + [own] if own is not None and has(own, name) else found


def _area(of, body, name, at, low, high):
    """An integral from one number to another, in parts that end where something it divides by, or has the logarithm of, is
    0. It has no value where the line grows there as 1/t does, or faster, and one where k/k or ln t only has a gap."""
    # Where the ends are one number the line is to have a value about it all the same: t/b has none where b is 0.
    of(low + mp.mpf(1) / 7919)
    reach = high if not mp.isinf(high) else low + 64
    places = [low + (reach - low) * mp.mpf(place) / LOOKED_AT for place in range(LOOKED_AT + 1)]
    apart = []
    for part in _divided_by(body, name):
        apart += _zeros(lambda number, part=part: value(part, {**at, name: number}), places)
    step = mp.mpf(10) ** (-mp.mp.dps // 2)
    for number in apart if low != high else ():
        for side in (-step, step):
            if min(low, high) < number + side < max(low, high) and abs(side * of(number + side)) > mp.mpf(10) ** -6:
                raise NoValue
    inside = [low, low + 1] if mp.isinf(high) else [low + (high - low) * mp.mpf(place) / PARTS for place in range(PARTS)]
    apart = [number for number in apart if min(low, high) + step < number < max(low, high) - step]
    # One found beside a place where a part ends is the end itself.
    inside = [place for place in inside if all(abs(place - number) > step for number in apart)]
    ends = sorted({*inside, *apart}, reverse=high < low)

    def beside(number):
        """The line, and nothing at a place so near to one where it has no value that it is not told from it."""
        try:
            return of(number)
        except NoValue:
            if any(abs(number - one) <= _nothing() for one in [*apart, low, high]):
                return mp.mpf(0)
            raise
    least = mp.mpf(10) ** (8 - mp.mp.dps)
    # A line that is smooth up to its ends is quickly told by the one rule, and any other by the other alone.
    found, error = (0, mp.inf) if apart or mp.isinf(high) else mp.quadgl(beside, [*ends, high], error=True, maxdegree=6)
    if error > least * max(1, abs(found)):
        with mp.workdps(2 * mp.mp.dps + 60 if apart else mp.mp.dps):
            found, error = mp.quad(beside, [*ends, high], error=True, maxdegree=9)
    if error > least * max(1, abs(found)):
        raise Untold("an integral that is not told")
    # What cancels from one end to the other leaves what rounding does, and is 0: ∫₁ᵃ (t² + a) dt at a = −2 − √3.
    between = [] if mp.isinf(high) or low == high else [abs(of((one + other) / 2)) for one, other in zip(ends, [*ends[1:], high])]
    return tidy(found, abs(high - low) * max(between)) if between else found


def _zeros(of, places):
    """The numbers at which a function is 0, of those between places at which it has two signs or is 0."""
    sides, found = [of(place) for place in places], []
    for low, high, one, other in zip(places, places[1:], sides, sides[1:]):
        found += [place for place, side in ((low, one), (high, other)) if abs(side) <= NOTHING]
        if one.imag == other.imag == 0 and one.real * other.real < 0 and min(abs(one), abs(other)) > NOTHING:
            for _ in range(4 * mp.mp.dps):
                middle = (low + high) / 2
                low, high = (middle, high) if of(middle).real * one.real > 0 else (low, middle)
            found.append((low + high) / 2)
    return sorted(set(found))


def folded(part, name, at):
    """`part` with what does not hold `name` worked out, but the whole numbers
    and the fractions, which an exponent or a root's index is read from."""
    if fraction(part) or part == name:
        return part
    if not has(part, name):
        return value(part, at)
    parts = [folded(item, name, at) for item in part[1:]]
    if part[0] == "pow" and isinstance(parts[1], mp.mpc) and _whole(parts[1]):
        parts[1] = _whole(parts[1])[0]
    return [part[0]] + parts


def names(part):
    """The names in a structure, but for what something in it runs over."""
    if isinstance(part, str):
        return {part}
    if not isinstance(part, list) or part[0] in ("constant", "decimal"):
        return set()
    if part[0] in RUNS:
        return (names(part[1]) - {part[2]}).union(*(names(item) for item in part[3:]))
    return set().union(*(names(item) for item in part[1:]))


def has(part, name):
    if not isinstance(part, list):
        return part == name
    return part[0] not in ("constant", "decimal") and any(has(item, name) for item in part[1:])


def even_roots(part, name):
    """The roots of an even index in a structure of what holds `name`, each as
    its text, once."""
    if not has(part, name):
        return []
    found = [one for item in part[1:] for one in even_roots(item, name)] if isinstance(part, list) else []
    index = 1
    if isinstance(part, list) and part[0] in ("sqrt", "root"):
        index = 2 if part[0] == "sqrt" else (fraction(part[2]) or (1, 1))[0]
    elif isinstance(part, list) and part[0] == "pow" and has(part[1], name):
        index = (fraction(part[2]) or (1, 1))[1]
    return list(dict.fromkeys(found + ([str(part)] if index % 2 == 0 else [])))


def nodes(part):
    """How many nodes a structure has."""
    if not isinstance(part, list) or part[0] in ("constant", "decimal"):
        return 1
    return 1 + sum(map(nodes, part[1:]))
