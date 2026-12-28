"""What a structure comes to at numbers, worked out with mpmath alone, to 50
digits. Every function has its principal value, but that an odd root of a
negative real number is the real one, as in the app.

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


def tidy(z, beside=0):
    """`z` with a part that is nothing beside it, or beside `beside`, made 0."""
    z = mp.mpc(z)
    real, imaginary = abs(z.real), abs(z.imag)
    if imaginary == 0 and not beside:
        return z
    least = (NOTHING if mp.mp.dps <= 120 else mp.mpf(10) ** (12 - mp.mp.dps)) * max(real, imaginary, beside)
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
    return (int(near), 1) if abs(z - near) <= NOTHING and abs(near) < 1000 else None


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
        z, least = held[0], NOTHING if mp.mp.dps <= 120 else mp.mpf(10) ** (12 - mp.mp.dps)
        z = mp.mpc(mp.nint(z.real)) if abs(z - mp.nint(z.real)) <= least else z
        if head in ("atanh", "atan") and abs(z * z - (1 if head == "atanh" else -1)) <= least:
            raise NoValue
        found = tidy(_applied(head, z), 1)
        if (head, abs(found)) in (("tanh", 1), ("exp", 0)):
            # It is never that, and is to all the digits there are.
            raise TooLong
        return found
    return tidy(_applied(head, held[0]))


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
    """The names in a structure."""
    if isinstance(part, str):
        return {part}
    if not isinstance(part, list) or part[0] in ("constant", "decimal"):
        return set()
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
