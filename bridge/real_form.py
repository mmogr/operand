"""A real form of an antiderivative of a line that is real. SymPy takes a name for any complex number. So of
1/(x² + a²) it finds two logarithms of numbers that are not real with ⅈ before them, and not tan⁻¹(x/a)/a; of 1/cos x
it finds ln(sin x − 1), which is real at no x; and of 1/√(a² − x²) what is so for a above 0 alone, or a piece for each
side of |x| = |a|.

An antiderivative that is written with no ⅈ and no even root of what is never above 0, as √(−1/(a² + 1)) is, and has a
real value anywhere is given as it is (`is_real`). Of any other, and of none, what may be a real one is tried in turn
(`forms`), each with a logarithm of what is never above 0 made one of its size: what SymPy found; that of a quotient of
polynomials in eˣ, ln x, x², sin x or cos x, or in the tangent of half an angle; what SymPy finds
for names that are real numbers, whole or each of its pieces, and a quotient of polynomials by its partial fractions;
the same with the size of each name of which the line is the same with minus the name, and with each other name above
0 or below it, as it is wherever √(a − x²) is real; and what it found with ln(u²)/2 for each ln u whose u is not above
0 wherever the line is real. None is taken on SymPy's word. Each is to have the line for its slope on both sides of 0
for each name (check.py), and to be real wherever the line is (`is_real_with`), or it is not given.

A logarithm of a number below 0 is no bar, where it is that of a real number: ln(x − a) is given for 1/(x − a), as
ln x is for 1/x, on both sides of the pole.
"""

import sympy

from sympy.functions.elementary.hyperbolic import HyperbolicFunction
from sympy.functions.elementary.trigonometric import TrigonometricFunction

from . import check, pieces, rows

# What is written with ⅈ: a sum over the roots of a polynomial, which are not all real, is once it is worked out.
WITH_I = (sympy.I, sympy.RootSum)
# What the points a value is looked for at are multiplied by: a real value of ln(eˣ − 50) is found past 4 alone.
FAR = (1, 4, sympy.Rational(1, 4), 64, 4096)
# The highest degree in the variable of a denominator that SymPy is asked for the real roots of.
HIGHEST = 4


def _square(variable):
    return variable ** 2


# What a line may be a quotient of polynomials in, times the slope of it.
INNER = (sympy.exp, sympy.log, sympy.sin, sympy.cos, _square)


def is_real(found, line, variable):
    """Whether `found` is written with no ⅈ and no root of what is never above 0, as √(−1/(a² + 1)) is, and has a real
    value where the line has one, at some point tried; or the line is itself written with ⅈ, or has no real value at
    any, and there is nothing to ask."""
    if line.has(sympy.I):
        return True
    whole = pieces.main(found)
    if whole is None:
        return False
    # A sum over the roots of a quadratic is written as the terms it comes to, which are real where the roots are. Those
    # of one of a higher degree are written with ⅈ or not at all, where it does not come apart.
    if any(each.poly.degree() > 2 for each in whole[0].atoms(sympy.RootSum)):
        return False
    found = whole[0].doit() if whole[0].has(sympy.RootSum) else whole[0]
    if is_of_no_real_number(found):
        return False
    if check.is_one_valued(found):
        return True
    return _is_anywhere(_read(found), line, variable) is not False


def is_of_no_real_number(found):
    """Whether `found` is written with ⅈ, or with an even root of what is shown never to be above 0."""
    return found.has(*WITH_I) or any(power.exp.is_Rational and power.exp.q % 2 == 0 and _is_never_above_0(power.base)
                                     for power in found.atoms(sympy.Pow))


def is_real_with(found, line, variable):
    """Whether `found` is written with no ⅈ, and is real at every point tried where the line is, but for a logarithm
    of a real number below 0; and with each side of 0 for the other names has a real value somewhere."""
    if is_of_no_real_number(found):
        return False
    squared, read = _squared(found), _read(found)
    names = _names(found, line, variable)
    for sides in check.sides(len(names) - 1):
        told = False
        for at in _points(names, sides):
            if not _is_real_at(line, at):
                continue
            if _is_real_at(squared, at) is False:
                return False
            told = told or _is_real_at(read, at)
        if told is False and _is_anywhere(read, line, variable, sides) is False:
            return False
    return True


def forms(found, line, variable):
    """What may be a real antiderivative of `line`, for which SymPy found `found` with any names, in the order they
    are to be tried, each with the logarithm of what is never above 0 made that of its size."""
    is_whole = not found.has(sympy.Integral, *WITH_I) and (not found.has(sympy.Piecewise) or pieces.main(found) is not None)
    if is_whole and _turned(found) != found:
        yield _turned(found)
    for other in _of_an_inner_part(line, variable):
        yield _turned(other)
    for other in _of_each_way(line, variable):
        yield _turned(other)
    if is_whole and found.has(sympy.log):
        yield found.replace(sympy.log, lambda under: sympy.log(under) if _is_above_0(under, line, variable)
                            else sympy.log(under ** 2) / 2)


def _turned(found):
    """`found` with ln(1 − sin x) for ln(sin x − 1): what is under each logarithm the other way round where it is
    never above 0. The two are a constant apart."""
    return found.replace(sympy.log, lambda under: sympy.log(-under if _is_never_above_0(under) else under))


def _of_each_way(line, variable):
    """What SymPy finds with a real number for each name, in each way the names may be asked of (`_of_real_names`). Of
    a line with a sine, a cosine or the like of the variable it finds the same as for any names, and is not asked:
    that of 1/(1 + a²cos²x) takes it 10 s."""
    if any(wave.has(variable) for wave in line.atoms(TrigonometricFunction, HyperbolicFunction)):
        return
    others = line.free_symbols - {variable}
    even = {name for name in others if line.subs(name, -name) == line}
    has_root = any(power.has(variable) and not power.exp.is_Integer for power in line.atoms(sympy.Pow))
    ways = [(set(), set(), set()), (even, set(), set()), (even, others - even, set()), (even, set(), others - even)]
    asked = []
    for way in [ways[1], ways[0], *ways[2:]] if has_root else ways:
        if way not in asked:
            asked.append(way)
            yield from _of_real_names(line, variable, *way)


def real_names(value, *names):
    """A real number to stand for each name of `value`, and for each of `names`."""
    return {name: sympy.Dummy(name.name, real=True)
            for name in sorted(value.free_symbols.union(names), key=lambda name: name.name)}


def of_quotient(line, variable):
    """An antiderivative of a quotient of polynomials whose names are real, from its partial fractions, each by itself,
    as SymPy joins them again; or None (`in_parts`), or where SymPy finds none."""
    parts = in_parts(line, variable)
    if parts is None:
        return None
    parts = [part.as_independent(variable, as_Add=False) for part in parts]
    found = sympy.Add(*(times * _of_a_part(part, variable) for times, part in parts)).replace(
        sympy.log, lambda under: _of_no_multiple(under, variable))
    return None if found.has(sympy.Integral, sympy.RootSum) else found


def _of_a_part(part, variable):
    """An antiderivative of a partial fraction. SymPy gives 0 for that of 1/(x² + |a|) and of 1/(x² + a² − ab + b²), as
    it is not told that what stands with x² is not below 0: it is asked with the square of a number above 0 there. So
    it is at once of a quadratic with a number in it that is no quotient of polynomials, as eᵃx² + 1, whose real roots
    SymPy may look for with no end; and it is not asked of one that has real roots."""
    above, under = sympy.fraction(part)
    number, factors = sympy.factor_list(under, variable)
    is_quadratic = len(factors) == 1 and sympy.degree(factors[0][0], variable) == 2
    is_asked = under.is_rational_function(*under.free_symbols) \
        or len(factors) == 1 and sympy.degree(factors[0][0], variable) == 1
    found = sympy.integrate(part, variable) if is_asked else sympy.S.Zero
    if found != 0 or not is_quadratic:
        return found if is_asked else sympy.Integral(part, variable)
    (factor, count), = factors
    square, slope, rest = sympy.Poly(factor, variable).all_coeffs()
    left = sympy.expand(4 * square * rest - slope ** 2)
    if not _is_never_above_0(-left):
        return found if is_asked else sympy.Integral(part, variable)
    from_turn, size, turn = sympy.Dummy(real=True), sympy.Dummy(positive=True), slope / (2 * square)
    found = sympy.integrate(above.subs(variable, from_turn - turn) / (from_turn ** 2 + size ** 2) ** count, from_turn)
    found = found.subs({from_turn: variable + turn, size: sympy.sqrt(sympy.factor_terms(left)) / (2 * square)})
    return found / (number * square ** count)


def _of_an_inner_part(line, variable):
    """What may be an antiderivative of a quotient of polynomials in t times the slope of t, for t one of INNER of the
    variable, as eˣ/(e²ˣ + a²), 1/(x·(ln²x + 1)), cos x/(sin²x + a²) and x/(x⁴ + a² + 1); or of one in a sine and a
    cosine, for t the tangent of half of what they are of, as 1/(a² + 1 + cos x)."""
    real = real_names(line, variable)
    name, power = real[variable], sympy.Dummy(real=True)
    line = line.xreplace(real)
    for inner in INNER:
        if not (line.has(inner(name)) or inner is _square and line.is_rational_function(name)):
            continue
        rest = sympy.cancel((line / sympy.diff(inner(name), name)).subs(inner(name), power))
        if rest.has(name) or not rest.is_rational_function(power):
            continue
        found = of_quotient(rest, power)
        if found is not None:
            yield found.subs(power, inner(name)).xreplace({number: name for name, number in real.items()})
    waves = {wave for wave in line.atoms(sympy.sin, sympy.cos) if wave.has(name)}
    turns = {wave.args[0] for wave in waves}
    if len(turns) == 1 and (pace := sympy.diff(*turns, name)).is_number:
        turn, = turns
        rest = sympy.cancel(line.xreplace({sympy.sin(turn): 2 * power / (1 + power ** 2),
                                           sympy.cos(turn): (1 - power ** 2) / (1 + power ** 2)}) * 2 / (1 + power ** 2))
        found = of_quotient(rest, power) if not rest.has(name) and rest.is_rational_function(power) else None
        if found is not None:
            yield (found / pace).subs(power, sympy.tan(turn / 2)).xreplace({number: name for name, number in real.items()})


def _of_real_names(line, variable, sizes, above, below):
    """What SymPy finds for `line` with a real number for each name: one above 0 for each of `sizes`, for which its
    size is then written, and for each of `above`; and minus one above 0 for each of `below`, as it finds of
    1/√(x² + a) then what is so for each a, and for a above 0 what is so for that alone."""
    real = {name: sympy.Dummy(name.name, positive=True) if name in sizes | above | below else number
            for name, number in real_names(line, variable).items()}
    asked = line.xreplace({name: -number if name in below else number for name, number in real.items()})
    found = of_quotient(asked, real[variable]) if asked.is_rational_function(real[variable]) \
        else sympy.integrate(asked, real[variable])
    if found is None or found.has(sympy.Integral, sympy.RootSum):
        return
    parts = [found]
    if found.has(sympy.Piecewise) and pieces.main(found) is None:
        # One for each stretch of values. One that leaves single values out, as where ln a is 0, is not to lose them.
        is_whole = found.is_Piecewise and not any(each.has(sympy.Ne, sympy.Eq) for _, each in found.args)
        parts = [part for part, _ in found.args] if is_whole else []
    for part in parts:
        # |x| for x, as SymPy asked of x² has it: what is so on both sides of 0 is held to be.
        part = part.xreplace({abs(real[variable]): real[variable]})
        yield of_names(part.subs({real[name]: -name for name in below}).xreplace(
                           {real[name]: name for name in real if name not in sizes}),
                       {name: real[name] for name in sizes})


def _of_no_multiple(under, variable):
    """The logarithm of a polynomial, less that of what it is a multiple of with no variable in it."""
    if not under.is_polynomial(*under.free_symbols) or not under.has(variable):
        return sympy.log(under)
    return sympy.log(sympy.Mul(*(factor ** count for factor, count in sympy.factor_list(under)[1] if factor.has(variable))))


def in_parts(line, variable):
    """The partial fractions of a quotient of polynomials, one for each power of the variable above, so that no name
    but what is divided by has is asked of with it; or None where SymPy would look long for the real roots of what one
    is divided by, or find none: where a factor of that is of a degree past the second, but for one up to HIGHEST with
    no other name, as x³ + 4, or with one in place of a number, as x⁴ + a⁴. Those of (x² + a²)(x² + b²) together it
    does not find in 20 s, and each by itself in 0.03. A number in it that is no quotient of polynomials, as eᵃ, stands
    as a name meanwhile: SymPy takes none apart that has one."""
    parts = []
    numbers = {part: sympy.Dummy(real=True) for part in line.atoms(sympy.Function, sympy.Pow)
               if part.free_symbols and not part.has(variable) and not (part.is_Pow and part.exp.is_Integer)}
    line, back = line.xreplace(numbers), {name: part for part, name in numbers.items()}
    for term in sympy.Add.make_args(sympy.apart(sympy.factor(line), variable)):
        above, under = sympy.fraction(sympy.together(term))
        number, factors = sympy.factor_list(under, variable)
        for factor, _ in factors:
            others = factor.free_symbols - {variable}
            if sympy.degree(factor, variable) > (HIGHEST if not others or len(others) == 1 and sympy.Poly(
                                                     factor, *others, variable).is_homogeneous else 2):
                return None
        under = sympy.Mul(*(factor ** count for factor, count in factors))
        parts += [(times / number * (variable ** power / under)).xreplace(back)
                  for (power,), times in sympy.Poly(above, variable).terms()]
    return parts


def of_names(value, sizes):
    """`value` with |name| for what stands for the size of each name, and the name itself in each even power."""
    names = {size: name for name, size in sizes.items()}
    even = {part: names[part.base] ** part.exp for part in value.atoms(sympy.Pow)
            if part.base in names and part.exp.is_even}
    return value.xreplace(even).xreplace({size: abs(name) for size, name in names.items()})


def _is_never_above_0(value):
    """Whether `value` is shown to be above 0 at no real number: by what decide.py shows of it; or as a quotient of
    polynomials of the second degree in a name, whose square there has nothing above 0 before it, and whose
    discriminant is never above 0; or as one in the sine or the cosine of one thing, which is from −1 to 1, that is 0
    at no number between them."""
    if value.free_symbols and rows.is_never_below_0(-value) or pieces.sign(value) == -1:
        return True
    if value.is_rational_function(*value.free_symbols):
        above, under = sympy.fraction(sympy.together(value))
        value = sympy.expand(above * under)
        return any(sympy.degree(value, name) == 2 and _is_never_above_0(sympy.Poly(value, name).LC())
                   and _is_never_above_0(sympy.expand(sympy.discriminant(value, name))) for name in value.free_symbols)
    waves = value.atoms(sympy.sin, sympy.cos)
    if len(waves) != 1:
        return False
    wave, = waves
    of_wave = sympy.Dummy()
    value = value.xreplace({wave: of_wave})
    if value.free_symbols != {of_wave} or not value.is_polynomial(of_wave):
        return False
    polynomial = sympy.Poly(value, of_wave)
    if not all(number.is_Rational for number in polynomial.coeffs()) or not polynomial.eval(0) < 0:
        return False
    return polynomial.count_roots(-1, 1) == sum(polynomial.eval(end) == 0 for end in (-1, 1))


def _is_above_0(value, line, variable):
    """Whether `value` is above 0 at each point tried where the line is real."""
    names = _names(value, line, variable)
    return all(_is_real_at(sympy.log(value), at) for sides in check.sides(len(names) - 1)
               for at in _points(names, sides) if _is_real_at(line, at))


def _squared(value):
    """`value` with ln(u²)/2 for each ln u: its real part where u is real, and not real where u is not."""
    return value.replace(sympy.log, lambda under: sympy.log(under ** 2) / 2)


def _read(value):
    """`value` with that for the logarithm of each polynomial that is not shown to be below 0 everywhere, which is of
    a number above 0 somewhere, though it may be at no point that is tried: as ln(x − 5000)."""
    return value.replace(
        lambda part: isinstance(part, sympy.log) and part.args[0].is_polynomial(*part.args[0].free_symbols)
        and pieces.sign(part.args[0]) != -1, _squared)


def _names(found, line, variable):
    return [variable, *sorted((found.free_symbols | line.free_symbols) - {variable}, key=lambda name: name.name)]


def _is_anywhere(value, line, variable, others=None):
    """Whether `value` is real at some point tried where the line is, with `others` the side of 0 of each other name:
    True or False, and None where the line is real at none."""
    names, told = _names(value, line, variable), None
    for sides in [others] if others is not None else check.sides(len(names) - 1):
        for at in _points(names, sides, FAR):
            if _is_real_at(line, at):
                if _is_real_at(value, at):
                    return True
                told = False
    return told


def _points(names, sides, scales=check.SCALES):
    """Points with the variable, the first of `names`, on each side of 0, and each other on its own of `sides`, each
    near 0 and further from it in turn."""
    points = check.Points(check.SEED)
    for number in range(2 * check.TRIES):
        way = 1 if number % 2 else -1
        yield {name: sympy.N(side * abs(points.draw()) * scales[(number // 2) // len(scales) ** place % len(scales)],
                             check.DIGITS)
               for place, (name, side) in enumerate(zip(names, (way, *sides)))}


def _is_real_at(value, at):
    """Whether `value` is a real number at a point, or None where it has no finite value there."""
    found = sympy.N(value, check.DIGITS, subs=at)
    if not found.is_number or not found.is_finite:
        return None
    return bool(abs(sympy.im(found)) <= check.TOLERANCE * max(1, abs(found)))
