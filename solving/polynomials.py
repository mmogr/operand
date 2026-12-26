"""Polynomials in a few letters with complex decimals for coefficients: what
`pieces.py` reads an equation as once each piece of it is a letter. One is a
dict from the exponents of a term, a tuple with one for each letter, to its
coefficient."""

import mpmath as mp

from .values import Unread, fraction, value

# A coefficient that is nothing beside the largest is what is left of two that
# cancelled.
NOTHING = mp.mpf(10) ** -45
# The most a whole power multiplies out, and the most terms.
HIGHEST = 60
MOST = 4000


def constant(number, count):
    return {(0,) * count: mp.mpc(number)}


def clean(p):
    """`p` without the terms that are nothing beside its largest."""
    least = NOTHING * max(map(abs, p.values()), default=0)
    return {powers: number for powers, number in p.items() if abs(number) > least}


def plus(p, q, by=1):
    found = dict(p)
    for powers, number in q.items():
        found[powers] = found.get(powers, 0) + by * number
    # Beside what it was made from, so that x − x is nothing.
    least = NOTHING * max(map(abs, list(p.values()) + list(q.values())), default=0)
    return {powers: number for powers, number in found.items() if abs(number) > least}


def times(p, q):
    if len(p) * len(q) > MOST:
        raise Unread("a product of too many terms")
    found = {}
    for one, number in p.items():
        for other, by in q.items():
            powers = tuple(map(sum, zip(one, other)))
            found[powers] = found.get(powers, 0) + number * by
    return clean(found)


def letter(place, count, power=1, number=1):
    """A number times a power of one of `count` letters, as a quotient of two
    polynomials: the power may be below 0."""
    exponents = tuple(abs(power) if i == place else 0 for i in range(count))
    found = {exponents: mp.mpc(number)}, constant(1, count)
    return found if power >= 0 else (constant(number, count), {exponents: mp.mpc(1)})


def raised(p, power):
    found = constant(1, len(next(iter(p), (0,))))
    for _ in range(power):
        found = times(found, p)
    return found


def quotient(part, letters, count, at):
    """A structure as a quotient of two polynomials in `count` letters:
    `letters` gives each piece with the two polynomials it is the quotient of.
    Unread where it is no quotient of polynomials in them."""
    for piece, over, under in letters:
        if part == piece:
            return over, under
    if not isinstance(part, list) or part[0] in ("constant", "decimal") or not _any(part, letters):
        return constant(value(part, at), count), constant(1, count)
    head = part[0]
    if head == "pow":
        whole = fraction(part[2])
        if not whole or whole[1] != 1 or abs(whole[0]) > HIGHEST:
            raise Unread("a power that is not whole")
        over, under = quotient(part[1], letters, count, at)
        if whole[0] < 0:
            over, under = under, over
        return raised(over, abs(whole[0])), raised(under, abs(whole[0]))
    if head not in ("add", "mul", "div"):
        raise Unread(head)
    over, under = quotient(part[1], letters, count, at)
    for item in part[2:]:
        top, bottom = quotient(item, letters, count, at)
        if head == "add":
            # A denominator already there is not multiplied in again.
            if bottom == under:
                over = plus(over, top)
            else:
                over, under = plus(times(over, bottom), times(top, under)), times(under, bottom)
        elif head == "mul":
            over, under = times(over, top), times(under, bottom)
        else:
            over, under = times(over, bottom), times(under, top)
    return over, under


def _any(part, letters):
    if any(part == piece for piece, _, _ in letters):
        return True
    return isinstance(part, list) and part[0] not in ("constant", "decimal") \
        and any(_any(item, letters) for item in part[1:])


def roots(p):
    """The roots of a polynomial in its first letter, the others being in no
    term of it."""
    p = clean(p)
    if not p or any(any(powers[1:]) for powers in p):
        raise Unread("no polynomial in one letter")
    least, most = min(powers[0] for powers in p), max(powers[0] for powers in p)
    found = [mp.mpc(0)] if least else []
    if least == most:
        return found
    rest = (0,) * (len(next(iter(p))) - 1)
    numbers = [p.get((power,) + rest, mp.mpc(0)) for power in range(most, least - 1, -1)]
    for steps, extra in ((200, 200), (2000, 2000)):
        try:
            return found + list(mp.polyroots(numbers, maxsteps=steps, extraprec=extra, cleanup=False))
        except mp.mp.NoConvergence:
            continue
    raise Unread("a polynomial whose roots did not settle")


def factors(p):
    """A polynomial in two letters as the product of one in the first and one
    in the second, each with the letter it is in made the first; or None."""
    lead = max(p, key=lambda powers: abs(p[powers]))
    down = {powers[0]: number for powers, number in p.items() if powers[1] == lead[1]}
    across = {powers[1]: number for powers, number in p.items() if powers[0] == lead[0]}
    made = {(i, j): one * other / p[lead] for i, one in down.items() for j, other in across.items()}
    if plus(p, made, -1):
        return None
    return {(power,): number for power, number in down.items()}, {(power,): number for power, number in across.items()}


def norm(p, place, index, power):
    """The product of `p` over each of the `index` roots its letter at `place`
    may be, whose power `index` is the polynomial `power`: a polynomial without
    that letter which is 0 wherever `p` is."""
    turn = mp.expjpi(mp.mpf(2) / index)
    found = _reduced(p, place, index, power)
    for step in range(1, index):
        turned = {powers: number * turn ** (step * powers[place]) for powers, number in p.items()}
        found = _reduced(times(found, turned), place, index, power)
    return clean({powers: number for powers, number in found.items() if powers[place] == 0})


def _reduced(p, place, index, power):
    """`p` with each power `index` of the letter at `place` put as `power`."""
    while any(powers[place] >= index for powers in p):
        found = {}
        for powers, number in p.items():
            if powers[place] < index:
                found = plus(found, {powers: number})
                continue
            less = powers[:place] + (powers[place] - index,) + powers[place + 1:]
            found = plus(found, times({less: number}, power))
        p = found
    return p
