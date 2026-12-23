"""Works out a limit from one side and holds it to the values its body has
on that side, so that it is not given on SymPy's word alone. SymPy gives ln x
the limit −∞ at 0 from the left, where ln x is not real, gives ln √(x²) the
limit −2 at −1 from the left, where it is 0, and would give a limit worked
out from the other side as readily.

SymPy takes an odd root of a negative number as its principal root, which
is not real, where the app takes the real one, as build.py does of a
number. So the limit is worked out of the body with each power to a
rational exponent whose denominator is odd made the real power on that side
(`_real_rooted`): where its base is below 0 at each point there, x^(p/q) is
(−1)^p·(−x)^(p/q). The limit of 1/∛x at 0 from the left is then −∞, and
that of ∛x at −8 is −2.

The body is worked out in decimals at three points on the side asked for,
the target less or plus each of STEPS, each the square of the one before,
nearest last. Each value is worked out part by part, as samples.py works a
side of an equation out, to more digits until two workings agree, so that a
part lost to rounding so near the target, as the x² of 1 + x² is, does not
pass for the value (`samples.settled`). Then:

- a limit that is a number is given only when the body is within CLOSE of
  it at the nearest point and within ROUGH, the square root of CLOSE, at the
  one before, as a body that nears its limit like any power of the distance
  is: that the body moves towards a number, as ln √(x²) moves towards −2 by
  a hundredth of what is left each time, does not make the number its limit;
- a limit of ∞ or −∞ is given only when the body is real at all three
  points, has the limit's sign, is larger at each nearer point, and grows by
  no less from the second to the third than from the first to the second,
  as a body that rises to a number does not;
- an infinity of any kind, ∞, −∞, SymPy's −∞·i for 1/√x at 0 from the left
  or a complex infinity, says limit-does-not-exist where the body is not
  real at any of the points, and so does a limit SymPy gives only bounds
  for, as that of sin(1/x) at 0. No infinity is given, and none is said not
  to exist, on decimals alone.

Anything else, and a body with no value at a point, says could-not-do-this.
That refuses some limits that are right: one the body nears more slowly
than the sixth root of the distance, as 1/ln x at 0 from the right, which
no number of points tells from a body that stops short; an infinity that
grows more slowly than ln ln(1/x); and one whose body cannot be worked out
so near, as a power to an exponent past MOST.

With any other name in the limit, the names are given the numbers of VALUES
in turn, of both signs and of sizes below and above 1, each name out of
step with the last, and the limit must be borne out at every one; where it
is not, at any, the request says could-not-do-this, never that the limit
does not exist, as that would be said of one value of the name. So the limit
of ln(a·x) at 0 from the right, which is −∞ only for a above 0, is refused.
An answer that rests on a name's being a whole number or 0, on its size
against a number that is not between two of VALUES, or on how two names
compare, is not refused by this.
"""

import sympy

from . import samples
from .sentences import Failed

STEPS = (sympy.Rational(1, 10**8), sympy.Rational(1, 10**16), sympy.Rational(1, 10**32))
CLOSE = sympy.Rational(1, 10**6)
ROUGH = sympy.Rational(1, 10**3)
# How large a number a function or an exponent is worked out at.
MOST = 10**100
# How small the imaginary part of a value is, against its size, for the
# value to be real: far below what the imaginary part of a body that is not
# real comes to so near its target, and far above what rounding leaves at
# the digits a value is settled to.
REAL = sympy.Rational(1, 10**150)
# The numbers any other name is given.
VALUES = tuple(sympy.Rational(top, bottom) for top, bottom in ((-37, 5), (-5, 7), (-2, 19), (1, 23), (13, 6), (29, 4)))


# What a side is shown to do: its limit is borne out; SymPy gives it only
# bounds; SymPy gives it an infinity where the body is not real; or none of
# these is shown.
HAS, BOUNDED, UNREAL, UNKNOWN = "has", "bounded", "unreal", "unknown"
# How SymPy says it has no way to work a limit out.
NO_WAY = (ValueError, NotImplementedError, TypeError, sympy.PoleError)


def _turns(names):
    """The numbers the names are given, each time they are: once, with
    none, where there is no name."""
    if not names:
        return [{}]
    return [{name: VALUES[(turn + 2 * place) % len(VALUES)] for place, name in enumerate(names)}
            for turn in range(len(VALUES))]


def held(template):
    """The limit of `template`, a limit asked for from one side at a target
    that is not an infinity, once the body's values on that side bear it
    out; or Failed, as the docstring above says."""
    body, variable, target, side = template.args
    sign = -1 if str(side) == "-" else 1
    names = sorted(template.free_symbols - {variable}, key=lambda name: name.name)
    turns = _turns(names)
    limit = on_side(body, variable, target, sign, turns)
    if limit is None:
        raise Failed("could-not-do-this")
    for at in turns:
        kind = _side(body.subs(at), variable, target.subs(at), sign, limit.subs(at))[0]
        if kind != HAS:
            raise Failed("limit-does-not-exist" if kind in (BOUNDED, UNREAL) and not names else "could-not-do-this")
    return limit


def on_side(body, variable, target, sign, turns):
    """The limit SymPy gives `body` on a side of `target`, with its odd
    roots real there, or None where it gives none. `turns` are the numbers
    any other names are given, at each of which the roots must be the same
    way round."""
    rooted = {_real_rooted(body, variable, target, sign, at) for at in turns}
    if len(rooted) != 1:
        return None
    try:
        limit = sympy.Limit(rooted.pop(), variable, target, dir="-" if sign < 0 else "+").doit()
    except NO_WAY:
        return None
    return None if limit.has(sympy.Limit) else limit


def _real_rooted(body, variable, target, sign, at):
    """`body` with each power of what holds the variable to a rational
    exponent p/q whose denominator is odd made the real power on a side of
    the target: where its base is below 0 at each point there, with the
    names at the numbers `at`, it is (−1)^p times the base's negative to
    p/q, as build.py makes such a power of a negative number."""
    def odd(part):
        return isinstance(part, sympy.Pow) and part.base.has(variable) and part.exp.is_Rational \
            and part.exp.q > 1 and part.exp.q % 2 == 1

    def real(part):
        point = target.subs(at)
        if not point.is_real or not point.is_finite:
            return part
        values = [samples.settled(part.base.subs(at), {variable: point + sign * step}, MOST) for step in STEPS]
        if None in values or not all(_is_real(value) and sympy.re(value) < 0 for value in values):
            return part
        return sympy.Integer(-1) ** part.exp.p * sympy.Pow(-part.base, part.exp)
    return body.replace(odd, real)


def _side(body, variable, target, sign, limit):
    """What the body is shown to do on a side of `target`, with `limit`
    what SymPy gives from that side, and whether the body is real there:
    True, False, or None where it is real at some points and not at others
    or has no value at one."""
    if not target.is_real or not target.is_finite:
        return UNKNOWN, None
    values = [samples.settled(body, {variable: target + sign * step}, MOST) for step in STEPS]
    if None in values:
        return UNKNOWN, None
    reals = {_is_real(value) for value in values}
    real = reals.pop() if len(reals) == 1 else None
    if limit.has(sympy.AccumBounds):
        return BOUNDED, real
    if limit in (sympy.oo, -sympy.oo) and real:
        first, second, third = (sympy.re(value) * (1 if limit is sympy.oo else -1) for value in values)
        grows = 0 < first < second < third and third - second >= (second - first) * (1 - CLOSE)
        return (HAS if grows else UNKNOWN), real
    if limit.has(sympy.oo, -sympy.oo, sympy.zoo, sympy.nan):
        # An infinity is no limit where the body is not real; where it is
        # real, an infinity that is not ∞ or −∞ is not borne out.
        return (UNREAL if real is False else UNKNOWN), real
    size = sympy.N(limit, samples.DIGITS[0])
    if not size.is_number or not size.is_finite:
        return UNKNOWN, real
    before, last = (abs(value - size) for value in values[1:])
    near = last <= CLOSE * (1 + abs(size)) and before <= ROUGH * (1 + abs(size))
    return (HAS if near else UNKNOWN), real


def _is_real(value):
    return bool(abs(sympy.im(value)) <= REAL * abs(value))
