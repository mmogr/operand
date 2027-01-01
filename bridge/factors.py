"""Whole numbers by which others are written, with none taken apart into its primes."""

import sympy


def with_none_in_common(numbers):
    """Whole numbers above 1, no two of which have a factor in common and none of which is a power, by whose whole powers
    each of `numbers` is a product."""
    found, pending = [], sorted({number for number in numbers if number > 1})
    while pending:
        number = pending.pop()
        power = sympy.perfect_power(number, factor=False)
        number = int(power[0]) if power else number
        for place, other in enumerate(found):
            shared = sympy.igcd(number, other)
            if shared > 1:
                del found[place]
                pending += [part for part in (shared, number // shared, other // shared) if part > 1]
                break
        else:
            found.append(number)
    return sorted(found)


def parts(fraction):
    return int(fraction.p), int(fraction.q)


def counts(fraction, those):
    """How many times each of `those` is a factor of a fraction above 0, below 0 for one of its denominator."""
    (over, under), found = parts(fraction), {}
    for one in those:
        count = 0
        while over % one == 0:
            over, count = over // one, count + 1
        while under % one == 0:
            under, count = under // one, count - 1
        if count:
            found[one] = count
    return found
