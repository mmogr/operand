"""The answer to an equation whose real solutions have no end: families of
them, each an offset plus a step times k, where k is any whole number, as
x = kπ for sin x = 0, with the roots that belong to no family before them.

SymPy's real solver gives the families, and none is given on its word:

- The set must be families and single roots alone, each family a real
  offset and a real step, in an equation with no name but the variable, no
  absolute value, and the variable under sin, cos, tan, cot, sec and csc
  only as a real multiple of it plus a real number. Anything else, as the
  set SymPy gives sin(ax) = 0 or sin(x²) = 0, says cannot-solve.
- The members at which the equation as typed has no value are found exactly
  (members.py), and what SymPy left out is not relied on. A family that loses
  whole classes of k is given as the classes it keeps; one that loses a
  single member is given from that member, so that the one left out is at
  k = 0, and the answer says so (EXCEPT_ZERO). That is said only of an answer
  with one family, with or without single roots beside it; any other with a
  member to leave out says cannot-solve.
- Each family is tried, as typed, at members.TRIED and at one member of
  each class of k the equation's functions repeat over, and with a whole
  number that is a name put in, which records how it was checked.
- An offset SymPy writes otherwise is written as a rational multiple of π
  where it is shown to be one (`_plain`): atan(√(2 − √2)/√(2 + √2)) is π/8.
  It is one only when it agrees with a multiple of no more than MOST_PARTS
  parts of π to DIGITS digits and its cosine is then shown to be that
  multiple's, exactly, by the minimal polynomial of their difference: two
  numbers with one cosine that are not the same are not that near. One not
  shown to be is left as SymPy wrote it.
- Families are joined where their members are shown to be evenly spaced,
  so π/2 + 2kπ and 3π/2 + 2kπ are π/2 + kπ, and one shown to be inside
  another is dropped. Two offsets, or two steps, are the same only when
  they agree to DIGITS digits and SymPy then simplifies their difference to
  0; decimals alone join nothing, so families not shown to be evenly spaced
  are given apart, which is as true of them. Each member of a family
  before, at the whole numbers of a window, must then be one of a joined
  family, and each of a joined family one of a family before (`_agree`).
  They are given least offset first, each offset from 0 up to its step.
- A single root is given once, however many ways SymPy writes it, and not
  where something the equation divides by is 0, as ln 4 is not of
  sin(x)·(x − ln 4)/(x − 2 ln 2) = 0.
- The real line is scanned for a root that is no member (scan.py). An
  equation repeats when the variable in it is only under those functions
  and the rates it is multiplied by there are in the ratio of whole numbers,
  as in sin 3x = cos x; one turn of it is then scanned whole, at points
  close enough for its fastest part. Any other, as x·sin x = 0, or
  sin x · sin(√2·x) = 0, whose rates are not in such a ratio, is scanned on
  the grid, brought closer for the same, which is no proof past the grid's
  reach, as scan.py says.

The answer says that k is any whole number (WHOLE) when zeros.py shows the
equation has no solution that is not real, and otherwise also that only the
real solutions are listed (WHOLE_REAL_ONLY).

A member is written offset first, then the step with k in it after its
number: π/6 + 2kπ, kπ/2, 30 + 360k.
"""

import sympy
from sympy.polys.polyerrors import NotAlgebraic

from . import members, roots, scan, write, zeros
from .build import WHOLE_NUMBER
from .check import divides_by_zero, simplified_to_zero
from .sentences import Failed

# What a result says of the k in it, and of the complex solutions it may
# leave out; with a member left out at k = 0, the same less that one.
WHOLE = "any-whole-number"
WHOLE_REAL_ONLY = "any-whole-number-real-solutions-only"
EXCEPT_ZERO = {WHOLE: "any-whole-number-except-zero",
               WHOLE_REAL_ONLY: "any-whole-number-except-zero-real-solutions-only"}
# The points one turn of an equation is scanned at: at least LEAST, PER for
# each time its fastest part can cross 0, and never more than MOST.
LEAST, PER, MOST = 2048, 16, 60_000
# How near two members are to be the same one.
NEAR = 1e-9
# The digits two numbers are compared to before SymPy is asked whether they
# are the same, and the most parts of π an offset is looked for as a whole
# number of.
DIGITS = 60
MOST_PARTS = 60


def _sets(found):
    """The single roots, the families and what SymPy left out of `found`,
    the set its real solver gave."""
    single, families, left_out = [], [], []
    for piece in found.args if isinstance(found, sympy.Union) else [found]:
        if isinstance(piece, sympy.Complement) and isinstance(piece.args[1], sympy.FiniteSet):
            left_out += piece.args[1]
            piece = piece.args[0]
        if isinstance(piece, sympy.FiniteSet):
            single += piece
        elif isinstance(piece, sympy.ImageSet) and piece.base_sets == (sympy.S.Integers,) \
                and len(piece.lamda.variables) == 1:
            families.append(_family(piece.lamda.expr, piece.lamda.variables[0]))
        else:
            raise Failed("cannot-solve")
    return single, families, left_out


def _family(member, counter):
    """The offset and the step of `member`, the counter times a real number
    that is above 0, plus another from 0 up to it."""
    step = members.rate(member, counter)
    offset = member.subs(counter, 0)
    step = -step if step.is_negative else step
    if not roots.exact(offset) or not roots.exact(step) or step.is_positive is not True:
        raise Failed("cannot-solve")
    return _plain(_within(offset, step)), step


def _within(offset, step):
    return sympy.expand(offset - step * sympy.floor(offset / step))


def _plain(offset):
    """`offset` as a rational multiple of π, where it is shown to be one, as
    the docstring above says; otherwise as it is."""
    if not offset.atoms(sympy.Function):
        return offset
    parts = sympy.Rational(sympy.N(offset / sympy.pi, DIGITS)).limit_denominator(MOST_PARTS)
    plain = parts * sympy.pi
    if abs(sympy.N(offset - plain, DIGITS)) > members.FAR:
        return offset
    # Equal cosines put the two a whole number of turns apart, or the one as
    # far past a turn as the other is short of it; they are nearer than
    # either leaves them, as two multiples of π/MOST_PARTS are.
    letter = sympy.Dummy()
    try:
        difference = sympy.expand_trig(sympy.cos(offset)) - sympy.cos(plain)
        shown = sympy.minimal_polynomial(difference, letter) == letter
    except (NotAlgebraic, NotImplementedError, ValueError, TypeError, ArithmeticError):
        shown = False
    return plain if shown else offset


def _speed(typed, variable):
    """How fast the fastest function of members.WAVES in the equation moves,
    times how many of them it holds, counting each as often as the highest
    power in it: its roots are no closer, in general, than π over this."""
    found = [wave for wave in typed.atoms(*members.WAVES) if wave.has(variable)]
    if not found:
        raise Failed("cannot-solve")
    fastest = max(abs(float(sympy.N(members.rate(wave.args[0], variable)))) for wave in found)
    powers = [part.exp for part in typed.atoms(sympy.Pow) if part.exp.is_Integer and part.exp > 1]
    return fastest * len(found) * max([1] + [int(power) for power in powers])


def _turn(typed, variable):
    """What the equation repeats every, a number, if the variable in it is
    only under members.WAVES and its rates there are in the ratio of whole
    numbers; None for any other, as for sin x · sin(√2·x) = 0."""
    with sympy.evaluate(True):
        difference = (typed.lhs - typed.rhs).doit()
    found = members.waves(difference, variable)
    if not found:
        return None
    rates = [members.rate(wave.args[0], variable) for wave in found]
    ratios = [sympy.simplify(rate / rates[0]) for rate in rates]
    if not all(ratio.is_Rational for ratio in ratios):
        return None
    # The least number each rate takes to a whole multiple of 2π.
    shared = sympy.ilcm(1, 1, *(ratio.q for ratio in ratios))
    return 2 * sympy.pi * shared / abs(rates[0]) / sympy.igcd(0, 0, *(ratio.p * shared // ratio.q for ratio in ratios))


def _missed(typed, variable, single, families):
    speed = _speed(typed, variable)
    turn = _turn(typed, variable)
    if turn is None:
        return scan.missed(typed, variable, single, families, scan.grid(max(1.0, speed)))
    if single:
        # A root of an equation that repeats is one of a family.
        return True
    length = float(sympy.N(turn))
    count = max(LEAST, int(PER * speed * length / 3.14) + 1)
    if count > MOST:
        raise Failed("cannot-solve")
    return scan.missed(typed, variable, [], families, scan.across(length, count))


def _kept(family, lost):
    """The families that are `family` less the classes of k it loses, and
    the members they still hold that are lost."""
    (offset, step), (count, classes, single) = family, lost
    kept = [(_within(offset + step * k, step * count), step * count) for k in range(count) if k not in classes]
    return kept, [offset + step * k for k in single]


def _same(one, other):
    """Whether two numbers are shown to be the same: they agree to DIGITS
    digits, and SymPy then simplifies their difference to 0. Most pairs
    differ, and are told apart without SymPy's simplifying anything."""
    difference = one - other
    if difference == 0:
        return True
    return abs(sympy.N(difference, DIGITS)) <= members.FAR and simplified_to_zero(difference)


def _holds(family, number):
    """Whether `number` is a member of the family."""
    offset, step = family
    return members.whole((number - offset) / step) is not None


def _inside(inner, outer):
    """Whether every member of `inner` is one of `outer`."""
    return members.whole(inner[1] / outer[1]) is not None and _holds(outer, inner[0])


def _decimal(number):
    return float(sympy.N(number))


def _spaced(families, decimals, index, count):
    """The families of `families` with the step of the one at `index` whose
    offsets are `count` even steps on from its offset, or None when one is
    missing. `decimals` are each family's offset and step as decimals, by
    which most are passed over before SymPy is asked anything."""
    offset, step = families[index]
    found = []
    for place in range(count):
        at = _within(offset + step * place / count, step)
        near = _decimal(at)
        match = next((other for other, (beside, apart) in zip(families, decimals)
                      if abs(apart - decimals[index][1]) <= NEAR and abs(beside - near) <= NEAR
                      and _same(other[1], step) and _same(other[0], at)), None)
        if match is None:
            return None
        found.append(match)
    return found


def _once(families):
    """`families` with one of them that is shown to be inside another
    dropped, or with those shown to be evenly spaced made one; None when
    there is neither."""
    decimals = [(_decimal(offset), _decimal(step)) for offset, step in families]

    def may_hold(outer, inner):
        (start, apart), (offset, step) = decimals[outer], decimals[inner]
        return all(abs(part - round(part)) <= NEAR for part in (step / apart, (offset - start) / apart))
    for index, inner in enumerate(families):
        for place, outer in enumerate(families):
            # Of two that are the same, the first is kept.
            if place != index and may_hold(place, index) and _inside(inner, outer) \
                    and (place < index or not _inside(outer, inner)):
                return families[:index] + families[index + 1:]
    for count in range(len(families), 1, -1):
        for index, (offset, step) in enumerate(families):
            spaced = _spaced(families, decimals, index, count)
            if spaced is not None:
                step = step / count
                return [family for family in families if family not in spaced] + [(_within(offset, step), step)]
    return None


def joined(families):
    """`families` with those whose members are shown to be evenly spaced made
    one, and one shown to be inside another dropped, least offset first.
    Those not shown to be are left as they are."""
    families = list(families)
    while (fewer := _once(families)) is not None:
        families = fewer
    return sorted(families, key=lambda family: (float(sympy.N(family[0])), float(sympy.N(family[1]))))


def _agree(before, after):
    """Whether each member of the families `before`, at the whole numbers of
    a window wide enough for as many families as there are to have been
    joined, is a member of one of `after`, and each of theirs of one of
    `before`. It is a check on the joining, in decimals."""
    window = range(-2 * len(before) - 2, 2 * len(before) + 3)
    one, other = ([(_decimal(offset), _decimal(step)) for offset, step in group] for group in (before, after))

    def within(members, families):
        return all(any(abs((offset + step * k - start) / apart - round((offset + step * k - start) / apart)) * apart
                       <= NEAR * (1 + abs(offset + step * k)) for start, apart in families)
                   for offset, step in members for k in window)
    return within(one, other) and within(other, one)


def _member(offset, step):
    """The structure of offset + step·k, as the docstring above says."""
    k = write.write(WHOLE_NUMBER)
    by = write.write(step)

    def times(part):
        if part == 1:
            return k
        if isinstance(part, int):
            return ["mul", part, k]
        if isinstance(part, list) and part[0] == "mul":
            return ["mul", part[1], k] + part[2:] if isinstance(part[1], int) else ["mul", k] + part[1:]
        return ["mul", k, part]

    term = ["div", times(by[1]), by[2]] if isinstance(by, list) and by[0] == "div" else times(by)
    if offset == 0:
        return term
    start = write.write(offset)
    return (start if isinstance(start, list) and start[0] == "add" else ["add", start]) + [term]


def given(checks, found, typed, difference, variable):
    """The forms of the answer `found`, the set SymPy's real solver gave the
    equation `typed`, holds, each checked as the docstring above says; or
    cannot-solve. `difference` is the two sides taken one from the other.
    What the answer says beside itself is put in `checks.remark`."""
    if typed.free_symbols != {variable} or typed.has(sympy.Abs):
        raise Failed("cannot-solve")
    single, families, left_out = _sets(found)
    gaps = members.without_a_value(typed, variable)
    kept, holes = [], []
    for family in families:
        whole, lost = _kept(family, members.lost(gaps, variable, *family))
        kept += whole
        holes += lost
    families = joined(kept)
    if not families or not _agree(kept, families):
        raise Failed("cannot-solve")
    holes = [hole for index, hole in enumerate(holes) if not any(_same(hole, other) for other in holes[:index])]
    if any(not any(_same(point, hole) for hole in holes) and any(_holds(family, point) for family in families)
           for point in left_out):
        # SymPy leaves out a member this would give.
        raise Failed("cannot-solve")
    remark = WHOLE if zeros.all_real(difference, variable) else WHOLE_REAL_ONLY
    if holes:
        if len(holes) > 1 or len(families) > 1:
            raise Failed("cannot-solve")
        families = [(holes[0], families[0][1])]
        remark = EXCEPT_ZERO[remark]
    for offset, step in families:
        if not members.all_solve(typed, variable, offset, step, but=(0,) if holes else ()):
            raise Failed("cannot-solve")
        value = difference.subs(variable, offset + step * WHOLE_NUMBER)
        checks.passed.append("symbolically" if not holes and simplified_to_zero(value) else "numerically")
    single = roots.each_once(
        [root for root in single if not value_less(difference, variable, root)
         and not any(_holds(family, root) for family in families)
         and not divides_by_zero(difference, variable, root)])
    if not all(map(roots.exact, single)) or _missed(typed, variable, single, families):
        raise Failed("cannot-solve")
    checks.remark = remark
    listed = [sympy.Eq(variable, root) for root in roots.given(checks, difference, variable, single)]
    return listed + [write.Written(["eq", write.write(variable), _member(*family)]) for family in families]


def value_less(difference, variable, root):
    """Whether the equation has no value at `root`."""
    return difference.subs(variable, root).has(sympy.nan, sympy.zoo, sympy.oo, -sympy.oo)
