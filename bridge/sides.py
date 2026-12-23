"""Works out a limit side by side and holds it to the values its body has
on each, so that it is not given on SymPy's word alone. SymPy gives ln x the
limit −∞ at 0 from the left, where ln x is not real, gives ln √(x²) the
limit −2 at −1 from the left, where it is 0, gives 2ˣ the limit ∞ towards
−∞, where it goes to 0, and would give a limit worked out from the other
side as readily.

Before SymPy is asked, the body is rewritten two ways, each exact:

- SymPy takes an odd root of a negative number as its principal root, which
  is not real, where the app takes the real one, as build.py does of a
  number. So each power to a rational exponent whose denominator is odd is
  made the real power on that side (`_real_rooted`): where its base is below
  0 at each point there, x^(p/q) is (−1)^p·(−x)^(p/q). The limit of 1/∛x at
  0 from the left is then −∞, and that of ∛x at −8 is −2.
- SymPy mistakes which way a power of a number runs: it gives 2ˣ the limit ∞
  towards −∞. So each power of a positive number other than e, to an
  exponent that holds the variable, is written as a power of e (`_of_e`):
  bᵘ is e^(u·L·ln b/|ln c|), with c the first such base and L a positive
  symbol that stands for |ln c|, which is put back in the limit. A symbol
  and not the logarithm, as e^(x·ln 2) turns itself back into 2ˣ. A power
  of e beside them is written e^(u·L/|ln c|), and a product of such powers
  is made one, so that 3ˣ/2ˣ and eˣ/2ˣ each have one exponent whose sign
  SymPy can tell.

In what SymPy gives, the ∞·sign(bounds) of a body that outgrows every
number is made what it says (`_signed`): ∞ or −∞ where the bounds are all
on one side of 0, as for (2 + sin(1/x))/x² at 0, and bounds with no end
either way where 0 is inside them, as for sin(1/x)/x.

On a side, the body is worked out in decimals at three points, the target
less or plus each of STEPS, each the square of the one before, nearest last;
towards an infinity, at the points as far out; and where it cannot be
worked out at those, as e^(x⁴) cannot at 10³², at the points of SHORT. Each
value is worked out part by part, as samples.py works a side of an equation
out, to more digits until two workings agree, so that a part lost to
rounding so near the target, as the x² of 1 + x² is, does not pass for the
value (`samples.settled`). The limit SymPy gives from that side is then
borne out, or not (`_side`):

- a limit that is a number is borne out when the body is within CLOSE of
  it at the nearest point and within ROUGH, the square root of CLOSE, at the
  one before, as a body that nears its limit like a power of the distance
  is: that the body moves towards a number, as ln √(x²) moves towards −2 by
  a hundredth of what is left each time, does not make the number its
  limit;
- a limit of ∞ or −∞ is borne out when the body is real at all three
  points, has the limit's sign, is larger at each nearer point, and grows by
  no less from the second to the third than from the first to the second,
  as a body that rises to a number does not;
- a limit the body nears, or grows towards, too slowly for that, as 1/ln x
  and ⁷√x do 0, is borne out when the body is no more than nearer it, or
  larger, at each point than at the one before, and passes the test above
  at three points far nearer the target (`_nearer`): e^(−10⁸), e^(−10¹⁶) and
  e^(−10³²) from it, or their reciprocals towards an infinity. There the
  body is written by its distance from the target, so that the x − 2 of
  ∛(x − 2) is that distance, and a term too small to show in a sum is no
  value, as no number of digits would show what 1 + x comes to;
- an infinity of any kind, ∞, −∞, SymPy's −∞·i for 1/√x at 0 from the left
  or a complex infinity, is no limit where the body is not real at any of
  the points;
- bounds, as SymPy gives sin(1/x) at 0, or a number worked out from bounds,
  as it gives 2^sin(1/x), are no limit where the body swings (`_swings`):
  at each of STEPS in turn, at points that share no step with each other,
  that step times each of SWINGS, its values are spread over an eighth or
  more of the width from one end of the bounds to the other. One step at a
  time, as from one step to the next a body that settles slowly moves as
  far: SymPy gives sin²(1/x) + cos²(1/x) + |x|^(1/100) bounds too, and its
  limit is 1. Bounds with no end either way are no limit where, at each
  step, the body is real and has values of both signs, and at the nearest
  one that is 1 or more in size. Any other bounds, as those with one end,
  and ∞ times the sign of bounds that reach 0, show nothing.

No infinity is given, and none is said not to exist, on decimals alone.

A limit asked for from one side, or towards an infinity (`held`), is given
when it is borne out, and says limit-does-not-exist where it is shown to be
no limit. Anything else, and a body with no value at a point, says
could-not-do-this.

A limit asked for from both sides (`both`), at a target that is not an
infinity and is not known to be off the real line, is given only when both
sides have it:

- where the body is real on both sides, or on neither, each side's limit
  must be borne out and the two be the same, which they are only when
  SymPy simplifies their difference to 0. Two that are borne out and
  differ, as −∞ and ∞ for 1/x, say limit-does-not-exist, and so does a side
  on which the body is shown to swing;
- where the body is real on one side alone, as √x, ln x and 1/√x are at 0,
  the limit is the one from that side, once it is borne out there;
- anything else says could-not-do-this: a side's limit that is not borne
  out is not guessed at from the other, so ln √(x²) at −1, which is 0 and
  whose limit from the left SymPy gives as −2, says so.

A limit at a target off the real line is given as SymPy gives it.

That refuses some limits that are right: one the body nears more slowly
than the power 3/16 of the distance, or 3/8 at the points of SHORT, where
the body cannot be worked out far nearer the target, as 1 + ⁹√x and
sin(1/x)/ln x cannot; one whose body cannot be worked out at the points of
SHORT, as e^(e^x) cannot towards ∞; and one SymPy gives wrongly, or not at
all, on a side.

With any other name in the limit, the names are given the numbers of VALUES
in turn, of both signs and of sizes below and above 1, each name out of
step with the last, and the limit is worked out and held to the body's
values at every one. The answer must then be one form that is the answer at
each (`_one_form`): ∛x at a is ∛a, though below 0 SymPy gives it as −∛(−a),
since ∛a with the real root is that number. A form that holds an infinity
and is not ∞ or −∞, as the ∞ᵃ SymPy gives xᵃ towards ∞, is no answer. Where
there is no such form the request says could-not-do-this, and with a name
a limit from one side or towards an infinity never says that the limit
does not exist, as that would be said of one value of the name. From both
sides, the limit is that of the one side the body is real on only where
that is the same side at every number: where it is not, both sides must
have the limit, real or not. So the limit of ln(a·x) at 0, which is −∞
from the right only for a above 0 and from the left only for a below it,
is refused from a side and from both, and that of √(a·x) at 0, which both
sides near whatever a is, is 0. An answer that rests on a name's being a
whole number or 0, on its size against a number that is not between two of
VALUES, or on how two names compare, is not refused by this.
"""

import sympy

from . import samples
from .check import simplified_to_zero
from .sentences import Failed

STEPS = (sympy.Rational(1, 10**8), sympy.Rational(1, 10**16), sympy.Rational(1, 10**32))
# The steps for a body that cannot be worked out at those, as e^(x⁴) cannot
# at 10³²: the square root of each.
SHORT = (sympy.Rational(1, 10**4), sympy.Rational(1, 10**8), sympy.Rational(1, 10**16))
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
# What each of STEPS is multiplied by for the points a body is tried at for
# swinging: no two in a ratio of whole numbers, nor any with π. Each of
# 10⁻⁸, 10⁻¹⁶ and 10⁻³² is a whole number of half turns of sin(π/x).
SWINGS = (sympy.sqrt(2), sympy.sqrt(3) / 2, sympy.sqrt(5) / 3, sympy.sqrt(7) / 5,
          sympy.sqrt(11) / 3, sympy.sqrt(13) / 4, sympy.sqrt(17) / 5, sympy.sqrt(19) / 4)
# What a side is shown to do: its limit is borne out; the body swings within
# the bounds SymPy gives; SymPy gives it an infinity where the body is not
# real; or none of these is shown.
HAS, BOUNDED, UNREAL, UNKNOWN = "has", "bounded", "unreal", "unknown"
# What the two sides are shown to have no limit in common by.
APART = "apart"
# How SymPy says it has no way to work a limit out.
NO_WAY = (ValueError, NotImplementedError, TypeError, sympy.PoleError)


def _turns(names):
    """The numbers the names are given, each time they are: once, with
    none, where there is no name."""
    if not names:
        return [{}]
    return [{name: VALUES[(turn + 2 * place) % len(VALUES)] for place, name in enumerate(names)}
            for turn in range(len(VALUES))]


class _Worked:
    """The limits SymPy gives one body on each side of a target, with the
    names at each of the numbers they are given: worked out once for each
    way round the body's odd roots are."""

    def __init__(self, template):
        self.body, self.variable, self.target = template.args[:3]
        self.names = sorted(template.free_symbols - {self.variable}, key=lambda name: name.name)
        self.turns = _turns(self.names)
        self.found = {}

    def limit(self, sign, at):
        """The limit SymPy gives on a side with the names at `at`, the names
        still in it; None where it gives none."""
        rooted = _real_rooted(self.body, self.variable, self.target, sign, at)
        if (rooted, sign) not in self.found:
            self.found[rooted, sign] = _limit(rooted, self.variable, self.target, sign)
        return self.found[rooted, sign]

    def side(self, sign, at):
        """What the body is shown to do on a side with the names at `at`,
        whether it is real there, and the limit SymPy gives."""
        limit = self.limit(sign, at)
        return _side(self.body.subs(at), self.variable, self.target.subs(at), sign,
                     None if limit is None else limit.subs(at)) + (limit,)


def held(template):
    """The limit of `template`, a limit asked for from one side, or towards
    an infinity, once the body's values there bear it out; or Failed, as
    the docstring above says."""
    worked = _Worked(template)
    sign = -1 if str(template.args[3]) == "-" else 1
    answers = []
    for at in worked.turns:
        kind, _, limit = worked.side(sign, at)
        if kind != HAS:
            no_limit = kind in (BOUNDED, UNREAL) and not worked.names
            raise Failed("limit-does-not-exist" if no_limit else "could-not-do-this")
        answers.append((at, limit))
    return _one_form(answers)


def applies(target):
    """Whether a limit from both sides at `target` is held to its sides: at
    a target that is not an infinity and is not known to be off the real
    line."""
    return target.is_finite is not False and target.is_real is not False and not target.has(sympy.I)


def both(template):
    """The limit of `template`, a limit asked for from both sides at a
    target `applies` passes, once both sides bear it out; or Failed, as the
    docstring above says."""
    worked = _Worked(template)
    sides = [(at, worked.side(-1, at), worked.side(1, at)) for at in worked.turns]
    # Which sides the body is real on must not rest on a name.
    one_way = len({(left[1], right[1]) for _, left, right in sides}) == 1
    answers = [(at, _meet(left, right, at, one_way)) for at, left, right in sides]
    if any(limit is UNKNOWN for _, limit in answers):
        raise Failed("could-not-do-this")
    apart = [limit is APART for _, limit in answers]
    if all(apart):
        raise Failed("limit-does-not-exist")
    if any(apart):
        raise Failed("could-not-do-this")
    return _one_form(answers)


def _one_form(answers):
    """The one limit that is the answer at each of the numbers the names
    are given: `answers` are those numbers and the limit found at them. A
    limit found at some is the answer at the others too where, worked out
    there as the app works it out, it is the number found there."""
    forms = []
    for _, limit in answers:
        if not any(limit == form for form in forms):
            forms.append(limit)
    # The shortest first: ∛a rather than −∛(−a), which is the same number.
    for form in sorted(forms, key=lambda form: (sympy.count_ops(form), sympy.default_sort_key(form))):
        # ∞ to the power a, as SymPy gives xᵃ towards ∞, is no answer.
        whole = form in (sympy.oo, -sympy.oo) or not form.has(sympy.oo, -sympy.oo, sympy.zoo, sympy.nan)
        if whole and all(_is(form, limit, at) for at, limit in answers):
            return form
    raise Failed("could-not-do-this")


def _is(form, limit, at):
    """Whether `form` is, with the names at `at`, the number `limit` is."""
    if form == limit:
        return True
    value = limit.subs(at)
    if value in (sympy.oo, -sympy.oo) or form.subs(at) in (sympy.oo, -sympy.oo):
        return value == form.subs(at)
    one, other = samples.settled(form, at, MOST), sympy.N(value, samples.DIGITS[0])
    return one is not None and other.is_number and bool(abs(one - other) <= CLOSE * (1 + abs(other)))


def _meet(left, right, at, one_way):
    """The limit from both sides, as SymPy gives it from a side, with the
    names in it; APART where the sides are shown to have no limit in
    common; UNKNOWN where neither is shown. Each side is what it is shown
    to do, whether the body is real there, and the limit SymPy gives from
    it. `one_way` is whether the body is real on the same sides whatever
    number a name is given: where it is not, the limit is one both sides
    have, real or not, and nothing is said not to exist."""
    if left[1] is None or right[1] is None:
        return UNKNOWN
    if left[1] != right[1] and one_way:
        # Real on one side alone: the limit is that side's.
        kind, _, limit = left if left[1] else right
        return limit if kind == HAS else APART if kind == BOUNDED else UNKNOWN
    differ = APART if one_way else UNKNOWN
    if BOUNDED in (left[0], right[0]):
        return differ
    if left[0] != HAS or right[0] != HAS:
        return UNKNOWN
    one, other = left[2].subs(at), right[2].subs(at)
    if one in (sympy.oo, -sympy.oo) or other in (sympy.oo, -sympy.oo):
        return right[2] if one == other else differ
    if simplified_to_zero(one - other):
        return right[2]
    gap = abs(sympy.N(one - other, samples.DIGITS[0]))
    return differ if gap > 4 * CLOSE * (1 + abs(sympy.N(one, samples.DIGITS[0]))) else UNKNOWN


def _limit(body, variable, target, sign):
    """The limit SymPy gives `body`, its odd roots real already, on a side
    of `target`, with its powers of numbers written as powers of e; None
    where it gives none."""
    written, back = _of_e(body, variable)
    try:
        limit = sympy.Limit(written, variable, target, dir="-" if sign < 0 else "+").doit()
    except NO_WAY:
        return None
    if limit.has(sympy.Limit):
        return None
    limit = _signed(limit)
    if not back or not limit.has(*back):
        return limit
    try:
        # (ln 2·ln 3 − ln² 2)/ln 2, as it comes back, is ln 3 − ln 2.
        return sympy.cancel(limit.subs(back))
    except sympy.PolynomialError:
        return limit.subs(back)


def _signed(limit):
    """`limit` with the ∞·sign(bounds) SymPy gives a body that outgrows
    every number, as (2 + sin(1/x))/x² does at 0, made what it says: ∞ or
    −∞ where the bounds are all above 0 or all below it, and bounds with
    no end either way where 0 is inside them."""
    def of_bounds(part):
        return isinstance(part, sympy.sign) and isinstance(part.args[0], sympy.AccumBounds)

    def one(part):
        bounds = part.args[0]
        return sympy.S.One if bounds.min.is_positive else sympy.S.NegativeOne if bounds.max.is_negative else part
    limit = limit.replace(of_bounds, one)
    if isinstance(limit, sympy.Mul):
        signs = [part for part in limit.args if of_bounds(part)]
        rest = sympy.Mul(*[part for part in limit.args if not of_bounds(part)])
        if len(signs) == 1 and rest in (sympy.oo, -sympy.oo) and signs[0].args[0].min.is_negative \
                and signs[0].args[0].max.is_positive:
            return sympy.AccumBounds(-sympy.oo, sympy.oo)
    return limit


def _of_e(body, variable):
    """`body` with each power of a positive number other than e, to an
    exponent that holds the variable, written as a power of e, as the
    docstring above says; and what puts the logarithm back for its symbol."""
    def of_a_number(part):
        return isinstance(part, sympy.Pow) and part.exp.has(variable) and part.base.is_number \
            and part.base.is_positive is True and part.base != 1

    bases = sorted({part.base for part in body.atoms(sympy.Pow) if of_a_number(part)}, key=sympy.default_sort_key)
    if not bases:
        return body, {}
    size, whole = sympy.Dummy("L", positive=True), abs(sympy.log(bases[0]))
    # A power of e beside them is written the same way, with L/|ln c| for
    # 1, so that the exponents of eˣ/2ˣ are of one kind.
    written = body.replace(lambda part: isinstance(part, sympy.exp) and part.args[0].has(variable),
                           lambda part: sympy.exp(part.args[0] * size / whole))
    written = written.replace(of_a_number, lambda part: sympy.exp(
        part.exp * size * sympy.simplify(sympy.log(part.base) / whole)))
    # A product of them is one power of e, with one number for SymPy to
    # take the sign of: it does not order the two of e^(−L·x)·e^(L·x·c).
    written = sympy.powsimp(written, combine="exp").replace(
        lambda part: isinstance(part, sympy.exp), lambda part: sympy.exp(sympy.factor_terms(part.args[0])))
    return written, {size: whole}


def _points(target, sign, steps=STEPS):
    """The three points the body is worked out at on a side of `target`,
    nearest last, or towards it where it is an infinity; None for a target
    that is not real."""
    if target in (sympy.oo, -sympy.oo):
        return [(1 if target is sympy.oo else -1) / step for step in steps]
    if not target.is_real or not target.is_finite:
        return None
    return [target + sign * step for step in steps]


def _values(body, variable, points):
    """The body's values at `points`, or None where it has none at one."""
    values = [samples.settled(body, {variable: point}, MOST) for point in points]
    return None if None in values else values


def _nearer(body, variable, target, sign):
    """The body's values at three points far nearer the target than those
    of `_points`, as the docstring above says, or None where it cannot be
    worked out at one. The body is written by its distance from the target
    first, so that the x − 2 of ∛(x − 2) at 2 is that distance and no
    sum."""
    if target in (sympy.oo, -sympy.oo):
        moved, way = body, 1 if target is sympy.oo else -1
        points = [way * sympy.exp(1 / step) for step in STEPS]
    else:
        moved = body.subs(variable, target + variable)
        points = [sign * sympy.exp(-1 / step) for step in STEPS]
    values = [samples.settled(moved, {variable: point}, MOST, True) for point in points]
    return None if None in values else values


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
        points = _points(target.subs(at), sign)
        values = points and _values(part.base.subs(at), variable, points)
        if not values or not all(_is_real(value) and sympy.re(value) < 0 for value in values):
            return part
        return sympy.Integer(-1) ** part.exp.p * sympy.Pow(-part.base, part.exp)
    return body.replace(odd, real)


def _side(body, variable, target, sign, limit):
    """What the body is shown to do on a side of `target`, with `limit`
    what SymPy gives from that side, or None where it gives nothing, and
    whether the body is real there: True, False, or None where it is real
    at some points and not at others or has no value at one."""
    if _points(target, sign) is None:
        return UNKNOWN, None
    values = _values(body, variable, _points(target, sign)) or _values(body, variable, _points(target, sign, SHORT))
    if values is None:
        return UNKNOWN, None
    reals = {_is_real(value) for value in values}
    real = reals.pop() if len(reals) == 1 else None
    if limit is None:
        return UNKNOWN, real
    if limit.has(sympy.AccumBounds):
        return (BOUNDED if _swings(body, variable, target, sign, limit) else UNKNOWN), real
    if limit in (sympy.oo, -sympy.oo) and real:
        borne = _grows(values, limit, True) or _grows(values, limit, False) \
            and _grows(_nearer(body, variable, target, sign), limit, True)
        return (HAS if borne else UNKNOWN), real
    if limit.has(sympy.oo, -sympy.oo, sympy.zoo, sympy.nan):
        # An infinity is no limit where the body is not real; where it is
        # real, an infinity that is not ∞ or −∞ is not borne out.
        return (UNREAL if real is False else UNKNOWN), real
    size = sympy.N(limit, samples.DIGITS[0])
    if not size.is_number or not size.is_finite:
        return UNKNOWN, real
    borne = _nears(values, size, True) or _nears(values, size, False) \
        and _nears(_nearer(body, variable, target, sign), size, True)
    return (HAS if borne else UNKNOWN), real


def _nears(values, size, fully):
    """Whether the values at three points, nearest last, close in on the
    number `size`: `fully`, as the docstring above says, or else are no
    more than nearer it at each point than at the one before."""
    if values is None:
        return False
    first, before, last = (abs(value - size) for value in values)
    if fully:
        return bool(last <= CLOSE * (1 + abs(size)) and before <= ROUGH * (1 + abs(size)))
    return bool(last < before < first)


def _grows(values, limit, fully):
    """Whether the values at three points, nearest last, run to the
    infinity `limit`: `fully`, as the docstring above says, or else are
    no more than of its sign and larger at each point than at the one
    before."""
    if values is None or not all(_is_real(value) for value in values):
        return False
    first, second, third = (sympy.re(value) * (1 if limit is sympy.oo else -1) for value in values)
    rises = bool(0 < first < second < third)
    return rises and (not fully or bool(third - second >= (second - first) * (1 - CLOSE)))


def _swings(body, variable, target, sign, limit):
    """Whether the body swings on a side of `target` as `limit` says it
    does: bounds SymPy gives, or what holds them, as the docstring above
    says."""
    bounds = limit.atoms(sympy.AccumBounds)
    low = limit.xreplace({one: one.min for one in bounds})
    high = limit.xreplace({one: one.max for one in bounds})
    endless = (low, high) == (-sympy.oo, sympy.oo)
    width = sympy.N(abs(high - low), samples.DIGITS[0])
    if not endless and (not width.is_number or not width.is_finite or not width > 0):
        return False
    way = (1 if target is sympy.oo else -1) if target in (sympy.oo, -sympy.oo) else None
    for step in STEPS:
        # One step at a time: from one step to the next a body that
        # settles slowly, as |x|^(1/100) does, moves as far as one that swings.
        points = [way * swing / step if way else target + sign * swing * step for swing in SWINGS]
        values = _values(body, variable, points)
        if values is None:
            return False
        if endless:
            if not all(_is_real(value) for value in values) or not any(sympy.re(value) > 0 for value in values) \
                    or not any(sympy.re(value) < 0 for value in values):
                return False
        elif max(abs(value - values[0]) for value in values) < width / 8:
            return False
    return not endless or any(abs(value) >= 1 for value in values)


def _is_real(value):
    return bool(abs(sympy.im(value)) <= REAL * abs(value))
