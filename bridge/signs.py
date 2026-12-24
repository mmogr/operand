"""Whether a number is above 0 or below it, as SymPy is to take it.

SymPy decides it of a number that no rule of its own settles by working the
number out to 2 digits (`Expr._eval_is_extended_positive_negative`, kept
here as SYMPYS). To 2 digits 0.9999999999 is 1, so acosh(1.0000000001),
which is about 0.000014, comes to 0, and atanh(0.9999999999), which is about
11.86, to an infinity: SymPy takes each to be neither above 0 nor below it,
and as each is real, to be 0. Everything that asks whether a number is 0
then follows: `simplify` gives 0, an integral of it is 0, and an equation
with it for a coefficient has no solution. And Bessel's function a little
past its first zero, where it is below 0, comes to 0.0000012 and is taken
not to be below 0. Which of two numbers is the larger it decides the same
way, from 2 digits of their difference (`relational._n2`, kept as N2).

So `held` and `compared` stand in SymPy's place for those two, put there
once when the bridge is loaded, before SymPy's state is recorded
(state.py). The rule is one: SymPy's own answer stands unless the decimals
of the number show another (`decimals.sign`). What two workings of it show
15 digits of, with every node of it held to the rule of decimals.py, is
above 0, below it or not real, or is shown to be exactly 0; and where that
is not what SymPy said, it is what is said. Where the decimals show
nothing, as of a number that is not told from 0 and not shown to be 0,
nothing is changed: SymPy's 2 digits may be wrong there as they were, and
they are right of a number whose real part is exactly 0, as that of
acosh(3/10) is. Where SymPy's 2 digits say nothing, nothing is said. What
is not a number is left to SymPy, and so is a number that holds an
integral, a sum or a product left undone, which is slow to work out, and
one written with i, or with the real or the imaginary part of another:
SymPy works the parts of such a number out by rewriting it, and the sign
of the angle of asin(1.0000000001) took 17 s; and told that the
imaginary part of acos(1 + 10⁻⁴⁰) is above 0, which it is, its root of a
square went on to the logarithm of a number it then worked out as 0.

The decimals of a number are worked out by SymPy, which asks signs as it
works. So a number whose sign is being worked out, asked of again from
inside that working, has SymPy's own answer, and so has any number asked
of more than DEEPEST deep. A sign asked while SymPy is told not to work
anything out as it is built (build.as_typed) has SymPy's own too: the
decimals of a number are not the same there. Each of these comes before
what is kept is looked at, so a sign an earlier request kept is not given
where one asked afresh would not be, and no reply turns on it.

What the decimals show of a number is kept (SHOWN), as SymPy asks of the
same number many times, and only what they show: a number of which they
showed nothing is kept for the length of one request (UNSHOWN), and is
asked afresh by the next. One of which they showed nothing from inside
another's working, or at which SymPy failed, is not kept at all, and is
worked out each time it is asked.
"""

import sympy

from . import decimals, searches

# SymPy's own ways, which `held` and `compared` stand in place of.
SYMPYS = sympy.Expr._eval_is_extended_positive_negative
N2 = sympy.core.relational._n2
# What the decimals of each number asked of have shown, 1, −1 or 0, so that
# a number is worked out once however often SymPy asks, and how many are kept.
SHOWN = {}
KEPT = 4096
# The numbers of which they showed nothing in this request.
UNSHOWN = set()
# The numbers whose signs are being worked out now, the outermost first, and
# how many may be at once.
ASKED = []
DEEPEST = 4
# What a number is written with where SymPy is reasoning about one that is
# not real: such a number is left to SymPy.
OF_PARTS = (sympy.I, sympy.re, sympy.im)


def held(self, positive):
    """Whether the expression is above 0, for `positive`, or below it: True
    or False, or None where SymPy says nothing."""
    said = SYMPYS(self, positive)
    if said is None or self.is_Rational:
        # Nothing said; or a fraction, of which SymPy is right.
        return said
    shown = sign(self)
    if shown is None or said is (shown == (1 if positive else -1)) or self.evalf(2).has(sympy.I):
        # Nothing shown, or the same; or 2 digits with an imaginary part,
        # by which SymPy says the number is not real, and goes on by that.
        return said
    return not said


def compared(one, other):
    """SymPy's 2 digits of `one` less `other`, where the two can be
    compared, or 1 or −1 where the decimals of the difference show it to
    be above 0 or below it and SymPy's 2 digits are not."""
    said = N2(one, other)
    if said is None or one.is_Rational and other.is_Rational:
        return said
    shown = sign(one - other)
    if shown in (1, -1) and (said == 0 or bool(said > 0) != (shown > 0)):
        return sympy.Integer(shown)
    return said


def sign(number):
    """What the decimals of `number` show of its sign: 1, −1, or 0 where
    it is shown to be 0 or not to be real, and None where they show
    nothing or are not asked."""
    if not isinstance(number, sympy.Expr) or not number.is_number or number.has(*OF_PARTS, *decimals.UNDONE):
        return None
    if number in UNSHOWN or number in ASKED or len(ASKED) >= DEEPEST \
            or not sympy.core.parameters.global_parameters.evaluate:
        # Before what is kept is looked at, so that no reply turns on
        # what an earlier request kept.
        return None
    if number in SHOWN:
        return SHOWN[number]
    ASKED.append(number)
    try:
        shown, clean = decimals.sign(number)
    finally:
        ASKED.pop()
    if shown is not None:
        if len(SHOWN) >= KEPT:
            SHOWN.clear()
        SHOWN[number] = shown
    elif clean and not ASKED:
        UNSHOWN.add(number)
    return shown


def forget(missed):
    """As a request starts: what the decimals showed nothing of is asked
    afresh, and what they showed is too where a search was refused since
    SymPy's caches were last emptied (searches.py)."""
    UNSHOWN.clear()
    if missed:
        SHOWN.clear()


sympy.Expr._eval_is_extended_positive_negative = held
sympy.core.relational._n2 = compared
searches.FORGETS.append(forget)
