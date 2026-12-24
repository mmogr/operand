"""SymPy's search for the polynomial a number is a root of, refused to a
request that is to end soon.

SymPy asks for that polynomial wherever it asks for the sign of a number that
rounding cannot tell from 0 (`Expr._eval_is_extended_positive_negative`), and
finding it can take minutes. It asks for a sign in many places, as when it asks
whether 1 + √2 − √2 written another way is odd, and which of them it comes to
turns on an order it shuffles in each process. So the search itself is refused,
as SymPy refuses one it has no way to do, and SymPy then takes the sign for one
that is not known.

SymPy keeps what it finds of a number with the number, and numbers in its
caches. A sign that was not known for this alone is forgotten with them, so no
later request that may search is given it.
"""

import sympy

SYMPYS = sympy.polys.numberfields.minimal_polynomial
# Whether the search is refused now, and whether one was since the caches were
# last emptied.
REFUSED = MISSED = False
# What else is told that a request starts, each with whether a search was
# refused since the caches were last emptied (signs.py).
FORGETS = []


def minimal_polynomial(*arguments, **options):
    """SymPy's, which its own code calls by this name."""
    global MISSED
    if REFUSED:
        MISSED = True
        raise NotImplementedError
    return SYMPYS(*arguments, **options)


def refuse():
    """Refuses each search from here on."""
    global REFUSED
    REFUSED = True


def allow():
    """Lets each search run from here on. It is called as every request starts
    and not only as one that refused them ends, as that may be stopped before
    it does."""
    global REFUSED, MISSED
    REFUSED = False
    for forget in FORGETS:
        forget(MISSED)
    if MISSED:
        sympy.core.cache.clear_cache()
        MISSED = False


sympy.polys.numberfields.minimal_polynomial = minimal_polynomial
