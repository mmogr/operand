"""The decimal of a line of numbers with an integral from one number to another in it that has no exact form SymPy
finds, or none the app can write, as ∫₀¹ e^(cos x) dx: each such integral is worked out in two ways that share
nothing but the stretches below, and the decimal is given only where the two have the digits that are shown.

It is worked out in stretches, from the one end to the other by way of each place that can be read off the line, where
something in it of the first or the second degree in the variable is 0 or turns: a kink, a root, or the middle of a
narrow peak. The decimal is SymPy's of each stretch (decimals.py), by a rule whose points crowd towards the ends of it
(tanh-sinh), so that such a place at an end is no harm. It has 15 digits or a few more, of which the app shows 10: 30
take twice as long. The second way is Gauss's rule of five points in doubles (areas.py), from many parts that are halved
until the halves agree, with a variable t for which x leaves an end as t⁵ does (`_flat`), so that a root or a logarithm
that is 0 at an end is smooth in it.

Each stretch is held by itself, within a share of the size of the whole: over a pole the halves do not agree, nor do the
two ways, and what is too much on one side of it is not to be taken from what is too much on the other. Where the line
swings for ever the halves do not agree either, and there is no decimal. What the whole line comes to is then held to
its own digits, and not to a share of its size: of sin x·e^(−10000 sin²x) from 2 to 4 what is above 0 is all but what is
below, and no digit is told of the 10⁻²⁴⁹² that is left. It is a check at points, and no proof."""

import sympy

from . import areas, build, decimals, rows, sample, write
from .sentences import Failed

# How near the two are to be in each stretch, against the integral of the line's size, as over a pole they are not; and
# how near what the whole comes to by each is to be, against that: half of one in the last of the ten digits that the app
# shows is 5·10⁻¹¹ of it at the least.
CLOSE, HELD = 1e-8, 5e-11
# How near a part and its two halves are to be by the second way, against the same, and how often one is halved. One that
# is halved further has a kink or a root at a place that is not read off the line, as |cos x − x| has, of which SymPy, by
# points that crowd towards the ends alone, shows no 15 digits either, and takes seconds to say so.
SETTLED, DEEPEST = 1e-12, 10
# The digits a decimal is asked for to: 15 of them are to be shown, and in one asked for to 15 alone 14 can be.
DIGITS = 20
# What else is worked out first in a line, for which there is no second way here.
OTHERS = tuple(template for template in build.TEMPLATES if template is not sympy.Integral)
HYPERBOLIC = (sympy.sinh, sympy.cosh, sympy.tanh, sympy.coth, sympy.sech, sympy.csch)


def decimal(line):
    """The decimal of a line of numbers with an integral in it, worked out as the integrals of its stretches; or None:
    where it is no expression, has a name standing free or something else that is worked out first, has an integral
    whose stretches are not held, or comes by the second way to another number, or to none that shows its digits, as
    where what is above 0 in it is all but what is below. Failed where its digits are not shown."""
    if not isinstance(line, sympy.Expr) or isinstance(line, sympy.MatrixBase) or line.free_symbols \
            or not line.has(sympy.Integral) or line.has(*OTHERS):
        return None
    came_to, second, kept = {}, {}, decimals.workings()
    for template in line.atoms(sympy.Integral):
        stretches, area = (None, None) if template.function.has(sympy.Integral) else _held(template, kept)
        if stretches is None:
            return None
        came_to[template], second[template] = sympy.Add(*stretches), sympy.Float(area, DIGITS)
    found = decimals.decimal(line.xreplace(came_to), DIGITS, kept)
    return found if abs(sympy.N(line.xreplace(second), DIGITS) - found) <= HELD * abs(found) else None


def _held(template, kept):
    """The integrals of an integral's stretches, one after another, as quick to work out in decimals as they can be,
    and what it comes to by the second way; or None and None where the two are not near in one."""
    (variable, low, high), = template.limits
    line = build.as_read(template.function)
    ends = [low, *_places(line, variable, low, high), high]
    stretches = [template.func(line, (variable, *each)) for each in zip(ends, ends[1:])]
    # SymPy has a quick way to work out e and a size, and none for sinh and its like or an odd root as the app reads one.
    line = line.rewrite(HYPERBOLIC, sympy.exp).replace(
        rows.OddRoot, lambda under, index: under * abs(under) ** (1 / index - 1))
    quick = [stretch.func(line, *stretch.limits) for stretch in stretches]
    try:
        areas_of = [_area(stretch) for stretch in stretches]
        size = sum(size for _, size in areas_of)
        if size > areas.LEAST and all(abs(decimals.decimal(stretch, DIGITS, kept) - value) <= CLOSE * size
                                      for stretch, (value, _) in zip(quick, areas_of)):
            return quick, sum(value for value, _ in areas_of)
    except (Failed, areas.Untold, areas.Beyond, sample.Unsampled, *sample.NO_VALUE):
        pass
    return None, None


def _places(line, variable, low, high):
    """The places of `line` between two ends, from the one to the other."""
    found = set()
    for part in sympy.preorder_traversal(line):
        inside = (part.base, part.exp) if part.is_Pow else part.args if isinstance(part, sympy.Function) else ()
        for factor in {factor for each in inside for factor in sympy.Mul.make_args(each) if factor.has(variable)}:
            if not factor.is_polynomial(variable) or not sympy.degree(factor, variable) <= 2:
                continue
            *square, slope, rest = sympy.Poly(factor, variable).all_coeffs()
            if not square:
                found.add(-rest / slope)
                continue
            turn, under = -slope / (2 * square[0]), slope ** 2 - 4 * square[0] * rest
            found |= {turn, *(turn + way * sympy.sqrt(under) / (2 * square[0]) for way in (1, -1) if under > 0)}
    least, most = sympy.Min(low, high), sympy.Max(low, high)
    return sorted((place for place in found if least < place < most), reverse=bool(low > high))


def _flat(t):
    """How far along a stretch t is, from 0 to 1, and its slope: 126t⁵ to begin with, and as slow to end."""
    return t ** 5 * (126 + t * (-420 + t * (540 + t * (-315 + t * 70)))), 630 * (t * (1 - t)) ** 4


def _area(template):
    """An integral of a line of numbers in doubles, and that of its size. It raises what areas.area does, a ValueError
    where the line has no real value, and sample.Unsampled where it is not worked out in doubles."""
    (variable, low, high), = template.limits
    if low > high:
        value, size = _area(template.func(template.function, (variable, high, low)))
        return -value, size
    ends = [(end, way) for end, way in ((low, 1), (high, -1)) if end.is_finite] or [(sympy.S.Zero, 1), (sympy.S.Zero, -1)]
    far = float(high - low) / 2 if low.is_finite and high.is_finite else areas.INFINITE
    return tuple(map(sum, zip(*(_from(template.function, variable, end, way, far) for end, way in ends))))


def _from(line, variable, end, way, far):
    """`_area` from an end that is a number, as far as `far` from it, up or down. The line is written with how far its
    variable is from the end: 1 − x has few right digits in doubles where x is near 1, and that has them all."""
    line = line.xreplace({variable: end + way * variable}).replace(
        lambda part: part.is_Add and part.is_polynomial(variable), sympy.expand)
    line = sample.function(write.write(build.as_read(line)), variable.name, {})

    def height(t):
        (along, slope), left = _flat(t), _flat(1 - t)[0]
        from_end, slope = (along / left, slope / left ** 2) if far == areas.INFINITE else (far * along, far * slope)
        return line(from_end) * slope

    return areas.area(height, 0.0, 1.0, (), True, SETTLED, DEEPEST)
