"""The rewrites of solve's method (inner.py): what makes one piece of several. Each gives an equation
that every solution of the first also solves, so none loses a solution. One that can add a number that
is no solution leaves a step on the candidate's way, which settles the candidate by a reason of its own,
exact, and never by the decimals of the whole equation there (`keeps`: True, False, or None where it is
not shown). A candidate at which the equation has no value is dropped whatever its way (stands.py), which
is the reason of the rewrites that add only such numbers: a product or a quotient that is 0, and
g(u) = g(v).

- g(u) = g(v), g a function with one value and none twice, a logarithm, an inverse or a root: u = v.
- Powers of e, as e^(2x) and eˣ, or 4ˣ and 2ˣ: two terms are one power, and exponents in ratios of
  fractions are whole powers of one. Nothing is added.
- A sum of logarithms, each times a fraction: e to each side, a product of powers. It adds where the
  angles of what is under the logarithms are off by a whole number of turns, and the step works that
  number out (`Logs`).
- Powers of one root, the indices all even or all odd: whole powers of one root. Nothing is added.
- Roots with the variable outside them, or several: each is taken out by a resultant, which is 0 where
  some choice of each root solves the equation. The step tries each choice (`Roots`).
- Absolute values, on the real line: each sign of each. The step holds the sign of what is inside
  (`Case`).
- sin, cos and tan and the like as powers of e^(iu), and sinh, cosh and tanh of eᵘ. Nothing is added.
- What factors is 0 where a factor is.
"""

import sympy

from . import decide, limits
from .rows import HYPERBOLIC, OF_AN_ANGLE, ROOT, STRIPS, WAVES, Declined, NeedsReal

# How near a whole number a count of turns is one.
APART = sympy.Rational(1, 10**20)


class Logs:
    """Of Σ nᵢ·ln uᵢ + rest = 0, rewritten as a product of powers: at a candidate the sum is a whole
    number of turns of 2πi, and the candidate solves the equation where that number is 0."""

    def __init__(self, terms, rest):
        self.terms, self.rest = terms, rest

    def keeps(self, at):
        total = sum((count * at.value(source)[0] for count, source in self.terms), at.number(self.rest))
        real, imaginary = sympy.N(total / (2 * sympy.pi * sympy.I), at.digits).as_real_imag()
        turns = sympy.Integer(round(real))
        if abs(real - turns) > APART or abs(imaginary) > APART:
            return None
        return turns == 0


class Roots:
    """Of an equation with roots in it, each taken out by a resultant. Some choice of each root makes its
    upper part 0 at a candidate. The candidate is no solution where the choice that is typed is shown
    not to, and is one where every other choice is shown not to, or the typed one is shown to exactly."""

    def __init__(self, variable, upper, roots):
        self.variable, self.upper, self.roots = variable, upper, roots

    def keeps(self, at):
        typed = [at.value(source)[0] for _, _, source in self.roots]
        choices = [[]]
        for value, (_, index, _) in zip(typed, self.roots):
            # A root that is 0 is the same whichever is chosen.
            turned = [value] if value == 0 else [
                value * sympy.exp(2 * sympy.pi * sympy.I * place / index) for place in range(index)]
            choices = [chosen + [one] for chosen in choices for one in turned]
        if len(choices) > limits.MOST_CHOICES:
            return None
        first, *others = [self._is_nothing(at, chosen) for chosen in choices]
        if not first:
            return False
        if not any(others):
            return True
        exact = self.upper.xreplace({letter: at.exact(source) for letter, _, source in self.roots})
        return True if decide.is_zero(exact.xreplace({self.variable: at.root})) else None

    def _is_nothing(self, at, chosen):
        """Whether the upper part is not told from 0 under a choice of the roots, beside its terms."""
        places = {self.variable: at.point, **{letter: value for (letter, _, _), value in zip(self.roots, chosen)}}
        terms = [sympy.N(term.xreplace(places), at.digits) for term in sympy.Add.make_args(sympy.expand(self.upper))]
        return decide.is_nothing(sum(terms), at.digits, sum(abs(term) for term in terms))


class Case:
    """Of an equation with each absolute value taken as what is inside it, or as less that: a candidate
    is one of this case where each inside has the sign of the case there, or is 0."""

    def __init__(self, signs):
        self.signs = signs

    def keeps(self, at):
        for source, sign in self.signs:
            value, real = at.value(source)
            if value == 0:
                continue
            if not real:
                return None
            if decide.is_small(value):
                if not decide.is_zero(at.exact(source)):
                    return None
            elif (value > 0) != (sign > 0):
                return False
        return True


def as_powers_of_e(reading, letter):
    """A piece that is a hyperbolic function, or one of an angle, written with e to what is inside it."""
    piece = reading.pieces[letter]
    if piece.kind in HYPERBOLIC:
        one = reading.e_to(piece.inside)
        return {sympy.sinh: (one - 1 / one) / 2, sympy.cosh: (one + 1 / one) / 2,
                sympy.tanh: (one - 1 / one) / (one + 1 / one)}[piece.kind]
    one = reading.e_to(sympy.I * piece.inside)
    sine, cosine = (one - 1 / one) / (2 * sympy.I), (one + 1 / one) / 2
    return {sympy.sin: sine, sympy.cos: cosine, sympy.tan: sine / cosine, sympy.cot: cosine / sine,
            sympy.sec: 1 / cosine, sympy.csc: 1 / sine}[piece.kind]


def with_powers_of_e(method, part):
    """`part` with each such piece written so, but for sin and cos on the real line, which have a row."""
    reading = method.reading
    found = {}
    for letter in _letters(reading, part):
        kind = reading.pieces[letter].kind
        if kind in HYPERBOLIC or kind in OF_AN_ANGLE and not (method.real and kind in WAVES):
            found[letter] = as_powers_of_e(reading, letter)
    return part.xreplace(found) if found else part


def _letters(reading, part):
    """The letters in a part, in the order they were made."""
    return sorted(reading.unknown(part) - {reading.variable}, key=lambda letter: letter.dummy_index)


def rewritten(method, upper, path):
    """The candidates at which `upper`, a polynomial in several pieces, is 0."""
    method.tick()
    reading = method.reading
    written = with_powers_of_e(method, upper)
    if written != upper:
        return method.zeros(written, sympy.S.Zero, path)
    letters = _letters(reading, upper)
    kinds = {reading.pieces[letter].kind for letter in letters}
    outside = upper.has(reading.variable)
    if sympy.Abs in kinds:
        return _by_cases(method, upper, [one for one in letters if reading.pieces[one].kind == sympy.Abs], path)
    same = _the_same_twice(method, upper, letters)
    if same is not None:
        return method.zeros(same, sympy.S.Zero, path)
    if kinds == {sympy.exp} and not outside:
        return _one_power_of_e(method, upper, letters, path)
    if kinds == {sympy.log} and not outside:
        return _a_product(method, upper, letters, path)
    if kinds == {ROOT}:
        return _without_roots(method, upper, letters, path)
    return _each_factor(method, upper, path)


def _the_same_twice(method, upper, letters):
    """u − v where `upper` is a number times g(u) − g(v), g a function that is no value twice."""
    reading = method.reading
    if len(letters) != 2 or upper.has(reading.variable):
        return None
    one, other = (reading.pieces[letter] for letter in letters)
    if one.kind != other.kind or one.index != other.index or one.kind != ROOT and one.kind not in STRIPS:
        return None
    polynomial = sympy.Poly(upper, *letters)
    if set(polynomial.monoms()) != {(1, 0), (0, 1)} or not decide.is_zero(sum(polynomial.coeffs())):
        return None
    return one.inside - other.inside


def _one_power_of_e(method, upper, letters, path):
    reading = method.reading
    polynomial = sympy.Poly(upper, *letters)
    insides = [reading.pieces[letter].inside for letter in letters]
    terms = polynomial.terms()
    if len(terms) == 2:
        # c·e^u + d·e^v = 0 is e^(u − v) = −d/c, as neither power is ever 0.
        (first, times), (second, other) = terms
        power = sum((one - two) * inside for one, two, inside in zip(first, second, insides))
        yield from method.zeros(reading.e_to(power), -other / times, path)
        return
    split = [inside.as_independent(*reading.unknown(inside), as_Add=True) for inside in insides]
    least = min((moving for _, moving in split),
                key=lambda moving: (sympy.count_ops(moving), sympy.default_sort_key(moving)))
    ratios = [sympy.cancel(moving / least) for _, moving in split]
    if not all(ratio.is_Rational for ratio in ratios):
        raise Declined("powers of e that are not whole powers of one")
    scale = sympy.ilcm(1, 1, *(ratio.q for ratio in ratios))
    one = reading.e_to(least / scale)
    powers = {letter: sympy.exp(still) * one ** int(ratio * scale)
              for letter, (still, _), ratio in zip(letters, split, ratios)}
    yield from method.zeros(upper.xreplace(powers), sympy.S.Zero, path)


def _a_product(method, upper, letters, path):
    reading = method.reading
    polynomial = sympy.Poly(upper, *letters)
    times = [polynomial.coeff_monomial(letter) for letter in letters]
    shares = [sympy.cancel(each / times[0]) for each in times]
    if polynomial.total_degree() != 1 or not all(share.is_Rational for share in shares):
        raise Declined("logarithms that are not in a sum, each times a fraction")
    scale = sympy.ilcm(1, 1, *(share.q for share in shares))
    counts = [int(share * scale) for share in shares]
    rest = polynomial.coeff_monomial(1) * scale / times[0]
    pieces = [reading.pieces[letter] for letter in letters]
    product = sympy.Mul(*(piece.inside ** count for piece, count in zip(pieces, counts)))
    step = Logs([(count, piece.source) for piece, count in zip(pieces, counts)], rest)
    yield from method.zeros(product, sympy.exp(-rest), path + (step,))


def _without_roots(method, upper, letters, path):
    reading, variable = method.reading, method.reading.variable
    pieces = [reading.pieces[letter] for letter in letters]
    inside, parities = pieces[0].inside, {piece.index % 2 for piece in pieces}
    if all(piece.inside == inside for piece in pieces) and len(parities) == 1 \
            and (inside == variable or not upper.has(variable)):
        # Each is a whole power of the root whose index is the least they all divide.
        index = sympy.ilcm(1, 1, *(piece.index for piece in pieces))
        one = reading.letter(ROOT, inside, None, int(index))
        powers = {letter: one ** int(index / piece.index) for letter, piece in zip(letters, pieces)}
        powers[variable] = one ** int(index)
        yield from method.zeros(upper.xreplace(powers), sympy.S.Zero, path)
        return
    size, out = sympy.Poly(upper, variable, *letters).total_degree(), upper
    for piece in pieces:
        size *= piece.index
        if reading.unknown(piece.inside) - {variable} or piece.source is None:
            raise Declined("a root with another piece inside it, beside others")
    if size > limits.MOST_ELIMINATED or upper.free_symbols - {variable} - set(letters):
        raise Declined("roots that are too much to take out, or have names beside them")
    for letter, piece in zip(letters, pieces):
        over, under = sympy.fraction(sympy.together(piece.inside))
        out = sympy.resultant(out, under * letter ** piece.index - over, letter)
    step = Roots(variable, upper, [(letter, piece.index, piece.source) for letter, piece in zip(letters, pieces)])
    yield from method.zeros(out, sympy.S.Zero, path + (step,))


def _by_cases(method, upper, sizes, path):
    reading = method.reading
    if not method.real:
        raise NeedsReal()
    pieces = [reading.pieces[letter] for letter in sizes]
    if len(sizes) > limits.MOST_CASES or not all(reading.is_real(piece.inside) for piece in pieces):
        raise Declined("absolute values that are too many, or of what is not shown to be real")
    for number in range(2 ** len(sizes)):
        signs = [-1 if number >> place & 1 else 1 for place in range(len(sizes))]
        case = upper.xreplace({letter: sign * piece.inside for letter, piece, sign in zip(sizes, pieces, signs)})
        step = Case([(piece.source.args[0], sign) for piece, sign in zip(pieces, signs)])
        yield from method.zeros(case, sympy.S.Zero, path + (step,))


def _each_factor(method, upper, path):
    if sympy.count_ops(upper) > limits.MOST_OPERATIONS:
        raise Declined("pieces of several kinds")
    factors = [factor for factor in sympy.Mul.make_args(sympy.factor(upper)) if method.reading.unknown(factor)]
    if len(factors) < 2:
        raise Declined("pieces of several kinds")
    for factor in factors:
        yield from method.zeros(factor.base if factor.is_Pow and factor.exp.is_Integer else factor, sympy.S.Zero, path)
