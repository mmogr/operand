"""An integral of a quotient of polynomials in the sine and the cosine of whole multiples of one thing, as
1/(sin²x + a²): what it comes to between two ends wherever they are, and where the line has a pole between them.

SymPy writes the antiderivative of one with the tangent of half an angle, which jumps where that is a quarter turn: for
1/(2 + cos x) it is 2·tan⁻¹(tan(x/2)/√3)/√3, which is as high at each end of a turn and falls by 2π/√3 at every odd
multiple of π. Between two numbers its jumps are counted. With a letter for an end nothing counts them, and the
difference of the two ends is the integral only where there is no jump between them. So one that has no jump is
written here in its place (`Quotient.between`).

In t, the tangent of an angle v that the waves turn twice as fast as, the line is a quotient of polynomials, and an
antiderivative is made of its partial fractions. One of At² + Bt + C with no real root is 1/D in v, where
D = (A + C) + (C − A)·cos 2v + B·sin 2v is 0 nowhere, and an antiderivative of 1/D is (2v + 2·tan⁻¹(D′/(D + γ)))/γ, with
D′ the slope of D by 2v and γ² = 4AC − B². What that is the tangent of is divided by what is 0 nowhere either, so it has
no jump: that of 1/(2 + cos x) is (x − 2·tan⁻¹(sin x/(cos x + 2 + √3)))/√3. A logarithm of a factor, or a quotient by
one, is of what it is times a power of cos v, which has a value where the tangent has none.

The line has a pole where a factor of what it is divided by is 0, and where t has no value if it grows with t. For
there to be none between the ends (`Quotient.asks`):

- a factor of the second degree in t with a letter in it is to have no real root, as b² > 1 for 1/(b + cos x);
- with a number for one end the other is to be on the same side of the pole before that and of the one after it, as
  −π/2 < a < π/2 is what tan x from 0 to a asks;
- with a letter in both, they are to be less than half a turn of v apart, and what is 0 at the poles alone and changes
  its side at each is to be on one side of 0 at both, as cos a·cos b > 0.
"""

import sympy

from . import check, decide, pieces, real_form

SLOPED = {sympy.tan: lambda under: sympy.sin(under) / sympy.cos(under),
          sympy.cot: lambda under: sympy.cos(under) / sympy.sin(under),
          sympy.sec: lambda under: 1 / sympy.cos(under), sympy.csc: lambda under: 1 / sympy.sin(under)}
WAVES = (sympy.sin, sympy.cos, *SLOPED)
# The most times as fast as the slowest of them a wave may turn: the degree in t is twice that for each.
MOST_TURNS = 6
# The most poles that are looked at one by one.
MOST_POLES = 100


class Diverges(Exception):
    """The line has a pole between the ends, or at one, whatever its letters are."""


def in_two_waves(line, name):
    """A line with each tangent, cotangent, secant and cosecant of `name` in it as sines and cosines."""
    return line.xreplace({part: SLOPED[type(part)](*part.args) for part in line.atoms(*SLOPED) if part.has(name)})


def read(line, variable):
    """A line as a quotient of polynomials in the tangent of an angle (`Quotient`), or None where it is none, or has no
    wave of the variable in it."""
    if line.has(sympy.I):
        return None
    real = real_form.real_names(line, variable)
    name = real[variable]
    line = in_two_waves(line.xreplace(real), name)
    waves = sorted((part for part in line.atoms(sympy.sin, sympy.cos) if part.has(name)), key=sympy.default_sort_key)
    paces = [sympy.diff(wave.args[0], name) for wave in waves]
    if not waves or any(pace.free_symbols for pace in paces):
        return None
    first, times = waves[0].args[0], [pace / paces[0] for pace in paces]
    if not all(each.is_Rational and sympy.expand(wave.args[0] - each * first) == 0 for wave, each in zip(waves, times)):
        return None
    slowest = sympy.gcd_list(times)
    turn, sine, cosine, tangent = sympy.expand(slowest * first), *(sympy.Dummy(real=True) for _ in range(3))
    if any(abs(each / slowest) > MOST_TURNS for each in times):
        return None

    def of_one_turn(wave, count):
        size = abs(count)
        return sympy.chebyshevt(size, cosine) if isinstance(wave, sympy.cos) \
            else sympy.sign(count) * sine * sympy.chebyshevu(size - 1, cosine)

    line = line.xreplace({wave: of_one_turn(wave, each / slowest) for wave, each in zip(waves, times)})
    if line.has(name) or not line.is_rational_function(sine, cosine):
        return None
    line = sympy.cancel(sympy.together(line))
    above, under = sympy.fraction(line)
    over, beneath = (part.subs({sine: -sine, cosine: -cosine}, simultaneous=True) for part in (above, under))
    # Half a turn on the line is over/beneath. The one times the other would be the same for its inverse too, which
    # (1 + sin x)/(1 − sin x) turns into, and that has its poles where the line is 0.
    if sympy.expand(above * beneath - over * under) == 0:
        return Quotient(_of_the_same_half_a_turn_on(line, sine, cosine, tangent), tangent, turn, name, real)
    found = Quotient(sympy.cancel(sympy.together(line.subs(
        {sine: 2 * tangent / (1 + tangent ** 2), cosine: (1 - tangent ** 2) / (1 + tangent ** 2)}))), tangent, turn / 2, name, real)
    if sympy.expand(above * beneath + over * under) == 0:
        # Its square is the same half a turn on, and has the poles it has: of 1/cos x there is one in each half turn.
        square = _of_the_same_half_a_turn_on(sympy.cancel(line ** 2), sine, cosine, tangent)
        found.square = Quotient(square, tangent, turn, name, real)
    return found


def _of_the_same_half_a_turn_on(line, sine, cosine, tangent):
    """A quotient of polynomials in a sine and a cosine as one in the tangent of the angle itself, where it is what it was
    half a turn before, so that its powers of the cosine, with the sine as the tangent times that, are even."""
    def in_the_tangent(value):
        return sympy.Add(*(times / (1 + tangent ** 2) ** (power // 2)
                           for (power,), times in sympy.Poly(value, cosine).terms()))

    above, under = sympy.fraction(sympy.cancel(line.subs(sine, tangent * cosine)))
    return sympy.cancel(sympy.together(in_the_tangent(above) / in_the_tangent(under)))


class Quotient:
    """A line as `line`, a quotient of polynomials in `tangent`, that of `angle`, which is of the first degree in `name`:
    each with a real number for each name, of which `real` gives the names."""

    def __init__(self, line, tangent, angle, name, real):
        self.line, self.tangent, self.angle, self.name, self.real = line, tangent, angle, name, real
        self.back = {number: name for name, number in real.items()}
        self.square = None

    def is_divided(self):
        """Whether it is divided by anything but a number: one that is not, as sin²x, is a sum of waves."""
        return any(factor != 1 + self.tangent ** 2 for factor, _ in self._factors())

    def is_smooth(self):
        """Whether it has no pole where the tangent has no value."""
        above, under = map(self._degree, sympy.fraction(self.line))
        return above <= under

    def _degree(self, value):
        return sympy.degree(value, self.tangent)

    def _factors(self):
        return sympy.factor_list(sympy.denom(self.line), self.tangent)[1]

    def asks(self, low, high):
        """What is asked of the letters for the line to have no pole from `low` to `high` (decide.Asked), or None where
        that is not told; and Diverges where it has one whatever they are."""
        if self.square is not None:
            return self.square.asks(low, high)
        found = self._places()
        if found is None:
            return None
        said, places = found
        ends = [self.angle.subs(self.name, end.xreplace(self.real)) for end in (low, high)]
        for turns, place in _spaced(places):
            asked = _apart(place, turns, *ends)
            if asked is None:
                return None
            said += asked
        return [decide.Asked(one.value.xreplace(self.back), *one[1:]) for one in dict.fromkeys(said)]

    def poles(self, low, high):
        """Where the line has a pole from `low` to `high`, where all of these are numbers; or None where that is not told."""
        if self.square is not None:
            return self.square.poles(low, high)
        found = self._places()
        if found is None:
            return None
        pace, start = sympy.Poly(self.angle, self.name).all_coeffs()
        (first, last), places = sorted([low, high]), []
        for turns, place in _spaced(found[1]):
            step, at = sympy.pi / turns / abs(pace), (place - start) / pace
            least, most = sympy.ceiling((first - at) / step), sympy.floor((last - at) / step)
            if not (least.is_Integer and most.is_Integer and most - least < MOST_POLES):
                return None
            places += [at + count * step for count in range(int(least), int(most) + 1)]
        return places

    def _places(self):
        """What is asked of the letters for each factor of what the line is divided by to have no real root in the tangent,
        or the root it has, as the places where sine·sin v + cosine·cos v is 0, each as the two; or None where that is not
        told."""
        said, places = [], [] if self.is_smooth() else [(0, 1)]
        for factor, _ in self._factors():
            if not self._is_a_pole(factor):
                return None
            polynomial = sympy.Poly(factor, self.tangent)
            coefficients = polynomial.all_coeffs()
            if polynomial.degree() == 1:
                places.append(tuple(coefficients))
            elif not factor.free_symbols - {self.tangent}:
                if polynomial.degree() > 2 and not all(number.is_Rational for number in coefficients):
                    return None
                places += [(1, -root) for root in (sympy.real_roots(polynomial) if polynomial.degree() > 2 else
                                                   sympy.roots(polynomial)) if root.is_real is not False]
            elif polynomial.degree() == 2:
                square, slope, rest = coefficients
                under = 4 * square * rest - slope ** 2
                if under.has(sympy.sin, sympy.cos):
                    # That sin²a > 1 never holds is told of it as −cos²a.
                    under = sympy.trigsimp(under)
                asked = decide.asks(min(sympy.factor(under), sympy.expand(under), key=sympy.count_ops), decide.GT)
                if asked is None:
                    return None
                said += asked
            else:
                return None
        return said, places

    def _is_a_pole(self, factor):
        """Whether what is over the line is shown not to be 0 where a factor of what it is divided by is, but at single
        values of the letters. Two with no factor in common have no root in common where each is a polynomial of the
        letters too, but as they are written alone where it is one of cos a, as sin²x + cos²a − 1 is sin²x − sin²a."""
        above, names = sympy.numer(self.line), sorted(self.line.free_symbols, key=lambda name: name.name)
        if all(value.is_polynomial(*names) and sympy.Poly(value, *names).domain in (sympy.ZZ, sympy.QQ) for value in (above, factor)):
            return True
        return check.is_zero_throughout(sympy.resultant(above, factor, self.tangent)) is False

    def between(self, low, high):
        """What an antiderivative with no jump between them but at a pole comes to from `low` to `high`, and whether it
        has a tangent inverted in it, as that of what has a mean that is not 0 does; or None where its partial fractions
        are not found (real_form.in_parts) or have a factor past the second degree."""
        self.found, self.logarithms, self.first, self.inverted = sympy.S.Zero, sympy.S.Zero, {}, {}
        turns = [self.angle.subs(self.name, end) / sympy.pi + sympy.S.Half for end in (low, high)]
        # Between two numbers with no quarter turn from the one to the other the tangent itself has no jump.
        self.is_in_one_turn = all(turn.is_number and not turn.is_integer for turn in turns) \
            and sympy.floor(turns[0]) == sympy.floor(turns[1])
        parts = real_form.in_parts(sympy.cancel(self.line / (1 + self.tangent ** 2)), self.tangent)
        for part in parts or ():
            times, part = part.as_independent(self.tangent, as_Add=False)
            above, under = sympy.fraction(part)
            power = sympy.degree(above, self.tangent)
            (factor, count), = sympy.factor_list(under, self.tangent)[1] or [(sympy.S.One, 1)]
            degree = sympy.degree(factor, self.tangent)
            if factor == 1:
                self.found += times * sympy.tan(self.angle) ** (power + 1) / (power + 1)
            elif degree == 1:
                self._of_the_first(times, *sympy.Poly(factor, self.tangent).all_coeffs(), count)
            elif degree == 2 and power < 2:
                self._of_the_second(times, power, tuple(sympy.Poly(factor, self.tangent).all_coeffs()), count)
            else:
                return None
        if parts is None:
            return None
        for factor, (times, slope) in self.first.items():
            self._of_a_factor(factor, times, slope)
        if sympy.simplify(self.logarithms) != 0:
            self.found -= self.logarithms * sympy.log(abs(sympy.cos(self.angle)))

        def along(value):
            first, last = (value.subs(self.name, end.xreplace(self.real)) for end in (low, high))
            return last - first

        pace, turned = sympy.diff(self.angle, self.name), 0 if self.is_in_one_turn else sympy.expand(along(2 * self.angle))
        found = along(self.found) + sympy.Add(*(rate * (turned + 2 * along(sympy.atan(under)))
                                                for under, rate in self.inverted.items()))
        return (found / pace).xreplace(self.back), sympy.simplify(sum(self.inverted.values())) != 0

    def _of_the_first(self, times, slope, rest, count):
        """What a multiple of (slope·t + rest)^(−count) adds."""
        factor, cosine = slope * sympy.sin(self.angle) + rest * sympy.cos(self.angle), sympy.cos(self.angle)
        if count > 1:
            self.found -= times * (cosine / factor) ** (count - 1) / (slope * (count - 1))
            return
        self.found += times / slope * sympy.log(abs(factor))
        self.logarithms += times / slope

    def _of_the_second(self, times, power, factor, count):
        """What a multiple of t^power/(At² + Bt + C)^count adds, with 0 or 1 for the power: by parts, a quotient by one
        power of the factor less, until what is left is of its first power, which is put with the rest of that."""
        square, slope, rest = factor
        under = 4 * square * rest - slope ** 2
        while count > 1:
            count -= 1
            if power:
                self.found -= times / (2 * square * count) * self._over(factor, (0, 0, 1), count)
                times, power = -times * slope / (2 * square), 0
            self.found += times / (count * under) * self._over(factor, (0, 2 * square, slope), count)
            times *= 2 * (2 * count - 1) * square / (count * under)
        own, of_slope = self.first.get(factor, (0, 0))
        self.first[factor] = (own, of_slope + times) if power else (own + times, of_slope)

    def _over(self, factor, above, count):
        """A polynomial of the second degree in t over a power of one, both times the power of cos²v that leaves each
        with a value at every v."""
        return self._doubled(above) * ((1 + sympy.cos(2 * self.angle)) / self._doubled(factor)) ** count \
            / (1 + sympy.cos(2 * self.angle))

    def _doubled(self, coefficients):
        """2·cos²v times At² + Bt + C, in cos 2v and sin 2v."""
        square, slope, rest = coefficients
        return square + rest + (rest - square) * sympy.cos(2 * self.angle) + slope * sympy.sin(2 * self.angle)

    def _of_a_factor(self, factor, times, slope):
        """What (times + slope·t)/(At² + Bt + C) adds: a logarithm, and 2v with twice an inverted tangent of what is put
        in `inverted`, with what the two are taken times."""
        square, middle, rest = factor
        turn = 2 * self.angle
        level, wave, other = parts = square + rest, rest - square, middle
        common = sympy.gcd_list(parts)
        level, wave, other = (sympy.cancel(part / common) for part in parts)
        under = level ** 2 - wave ** 2 - other ** 2
        under = min(sympy.factor(under), sympy.expand(under), key=sympy.count_ops)
        side = pieces.sign(under) if under.free_symbols else sympy.sign(under)
        if factor != (1, 0, 1) and slope != 0:
            whole = self._doubled(factor)
            self.found += slope / (2 * square) * sympy.log(whole if level.is_positive and under.is_positive else abs(whole))
        self.logarithms += slope / square
        times -= slope * middle / (2 * square)
        times = sympy.factor(times)
        if times == 0:
            return
        if side == -1:
            # Two real roots: a logarithm of the one factor over the other, each times cos v.
            size = sympy.sqrt(middle ** 2 - 4 * square * rest)
            sine, cosine = 2 * square * sympy.sin(self.angle), sympy.cos(self.angle)
            self.found += times / size * (sympy.log(abs(sine + (middle - size) * cosine))
                                          - sympy.log(abs(sine + (middle + size) * cosine)))
            return
        size = sympy.sqrt(under)
        if self.is_in_one_turn:
            # Its root on either side of 0 does: with no size taken it is as short as may be.
            size = size.replace(sympy.Abs, lambda of: of) * common
            self.inverted[sympy.cancel((2 * square * sympy.tan(self.angle) + middle) / size)] = times / size
            return
        sign = pieces.sign(level) or level / abs(level)
        steep = other * sympy.cos(turn) - wave * sympy.sin(turn)
        under = steep / (level + wave * sympy.cos(turn) + other * sympy.sin(turn) + sign * size)
        self.inverted[under] = self.inverted.get(under, 0) + times * sign / (common * size)


def _spaced(places):
    """The places where sine·sin v + cosine·cos v is 0, for each pair of numbers in `places`, as those where one wave is:
    how many times as fast as sin v it turns, and what it is of. Those of cos x, which are two in a turn of x and as
    far from each other as from the next, are of the one wave cos x, and not of two in x/2."""
    apart = [sympy.pi / 2 if sine == 0 else (sine, cosine) if (sympy.S.One * cosine / sine).free_symbols
             else -sympy.atan(sympy.S.One * cosine / sine) for sine, cosine in dict.fromkeys(places)]
    count = len(apart)
    if count > 1 and all(isinstance(place, sympy.Expr) and (place / sympy.pi).is_Rational for place in apart):
        apart.sort()
        if all(place - apart[0] == sympy.pi * index / count for index, place in enumerate(apart)):
            return [(count, apart[0])]
    return [(1, place) for place in apart]


def _apart(place, turns, low, high):
    """What is asked of the ends, as angles, for none of the places that are a whole number of times π/turns from `place`
    to be from the one to the other. A place with a letter in it is given as `_spaced` has it."""
    between, step = sympy.expand(high - low), sympy.pi / turns
    is_near = between.is_number and abs(between) < step
    if between.is_number and not is_near:
        raise Diverges
    is_of_a_letter = isinstance(place, tuple)
    at = [sympy.simplify((end - place) / step) if end.is_number and not is_of_a_letter else None for end in (low, high)]
    if None not in at:
        least, most = sorted(at)
        if sympy.ceiling(least) <= sympy.floor(most):
            raise Diverges
        return []
    if at != [None, None]:
        number, end = (at[0], high) if at[1] is None else (at[1], low)
        if number.is_integer:
            raise Diverges
        before = place + sympy.floor(number) * step
        return _all(decide.asks(end - before, decide.GT), decide.asks(end - before - step, decide.LT))
    if is_of_a_letter or not (place / sympy.pi).is_Rational:
        sine, cosine = place if is_of_a_letter else (1, -sympy.tan(place))
        values = [sine * sympy.sin(end) + cosine * sympy.cos(end) for end in (low, high)]
    else:
        values = [sympy.sin(turns * (end - place)) for end in (low, high)]
    sides = _on_one_side(values)
    # Where one is not to be 0 the answer has no value there.
    sides = [one for one in sides if one.relation != decide.NE]
    return sides if is_near else _all(decide.asks(between, decide.LT, step), decide.asks(between, decide.GT, -step), sides)


def _on_one_side(values):
    """What is asked of two values for both to be on one side of 0; and Diverges where they never are."""
    return _all(decide.asks(sympy.Mul(*values), decide.GT))


def _all(*asked):
    """The statements of each list, or Diverges where one of them never holds."""
    if None in asked:
        raise Diverges
    return decide.both(*asked)
