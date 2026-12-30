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
- Powers of one root, the indices all even or all odd, and of what it is the root of, as √(ln x) and ln x: whole
  powers of one root. Nothing is added.
- Roots with the variable outside them, or several: each is taken out by a resultant, which is 0 where
  some choice of each root solves the equation. The step tries each choice (`Roots`).
- Absolute values, on the real line: each sign of each, and one sign between those of a number times
  one thing, wherever they stand in the pieces. The step holds the sign of what is inside (`Case`).
- sin, cos and tan and the like as powers of e^(iu), and sinh, cosh and tanh of eᵘ. Nothing is added.
- What factors is 0 where a factor is.

They are a table, REWRITES, tried in order until one takes the equation and does not decline, so a
rewrite is added as an entry.
"""

import sympy

from . import decide, limits
from .rows import RECORDS, ROOT, Declined, NeedsReal, is_ranged, record

class Logs:
    """Of Σ nᵢ·ln uᵢ + rest = 0, rewritten as a product of powers: at a candidate the sum is a whole
    number of turns of 2πi, and the candidate solves the equation where that number is 0."""

    def __init__(self, terms, rest):
        self.terms, self.rest = terms, rest

    def asks(self, at):
        """What it asks of the names at a candidate, `at` giving what a part comes to there. Where the rest is
        real and there are two logarithms, one less the other, what they are of have one angle. Where each is
        added, and of what is real, no angle is below 0, so each is 0."""
        counts, insides = [count for count, _ in self.terms], [at(source.args[0]) for _, source in self.terms]
        if decide.is_real_valued(self.rest) and sorted(counts) == [-1, 1]:
            return []
        if decide.is_real_valued(self.rest) and min(counts) > 0 and all(map(decide.is_real_valued, insides)):
            return decide.both(*(decide.asks(inside, decide.GT) for inside in insides))
        return [decide.Asked(sympy.Tuple(self.rest, *insides), decide.UNSAID)]

    def keeps(self, at):
        total = sum((count * at.value(source)[0] for count, source in self.terms), at.number(self.rest))
        real, imaginary = sympy.N(total / (2 * sympy.pi * sympy.I), at.digits).as_real_imag()
        turns = sympy.Integer(round(real))
        if abs(real - turns) > decide.APART or abs(imaginary) > decide.APART:
            return None
        return turns == 0


class Roots:
    """Of an equation with roots in it, each taken out by a resultant. Some choice of each root makes its
    upper part 0 at a candidate. The candidate is no solution where the choice that is typed is shown
    not to, and is one where every other choice is shown not to, or the typed one is shown to exactly.
    A choice under which the upper part is the same polynomial is the typed one."""

    def __init__(self, variable, upper, roots):
        self.variable, self.upper, self.roots = variable, upper, roots

    def keeps(self, at):
        typed = [at.value(source)[0] for _, _, source in self.roots]
        turns = [[]]
        for value, (_, index, _) in zip(typed, self.roots):
            # A root that is 0 is the same whichever is chosen.
            units = [sympy.exp(2 * sympy.pi * sympy.I * place / index) for place in range(1 if value == 0 else index)]
            turns = [chosen + [unit] for chosen in turns for unit in units]
        if len(turns) > limits.MOST_CHOICES:
            return None
        if not self._is_nothing(at, typed, turns[0]):
            return False
        if not any(self._is_nothing(at, typed, chosen) for chosen in turns[1:] if self._differs(chosen)):
            return True
        exact = self.upper.xreplace({letter: at.exact(source) for letter, _, source in self.roots})
        return True if decide.is_zero(exact.xreplace({self.variable: at.root})) else None

    def _differs(self, chosen):
        """Whether the upper part is another polynomial under a choice of the roots: √x·√(x − 1) is the
        same with both roots the other way."""
        turned = {letter: unit * letter for (letter, _, _), unit in zip(self.roots, chosen)}
        return sympy.expand(self.upper.xreplace(turned) - self.upper) != 0

    def _is_nothing(self, at, typed, chosen):
        """Whether the upper part is not told from 0 under a choice of the roots, beside its terms."""
        places = {letter: value * unit for (letter, _, _), value, unit in zip(self.roots, typed, chosen)}
        places[self.variable] = at.point
        terms = [sympy.N(term.xreplace(places), at.digits) for term in sympy.Add.make_args(sympy.expand(self.upper))]
        return decide.is_nothing(sum(terms), at.digits, sum(abs(term) for term in terms))


class Case:
    """Of an equation with each absolute value taken as what is inside it, or as less that: a candidate
    is one of this case where each inside has the sign of the case there, or is 0."""

    def __init__(self, signs):
        self.signs = signs

    def asks(self, at):
        """What it asks of the names at a candidate, `at` giving what a part comes to there."""
        return decide.both(*(decide.asks(sign * at(source), decide.GE) for source, sign in self.signs))

    def keeps(self, at):
        for source, sign in self.signs:
            value, real = at.value(source)
            if value == 0:
                continue
            if not real:
                return None
            side = decide.side(at.exact(source)) if decide.is_small(value) else decide.ABOVE if value > 0 else decide.BELOW
            if side not in (decide.ABOVE, decide.BELOW, decide.ZERO):
                return None
            if side == (decide.BELOW if sign > 0 else decide.ABOVE):
                return False
        return True


def is_written(method, piece):
    """Whether a piece is written with powers of e: one whose record says how, but for one with a row of
    its own on the real line, there."""
    known = record(piece.kind)
    return known.of_e is not None and not (method.real and known.on_the_line)


def as_powers_of_e(reading, letter):
    """A piece written with e to what is inside it, or to i times that, as its record says."""
    piece = reading.pieces[letter]
    known = RECORDS[piece.kind]
    return known.of_e(reading.e_to((sympy.I if known.turned else 1) * piece.inside, piece.source))


def rewritten(method, upper, path):
    """The candidates at which `upper`, a polynomial in several pieces, is 0: those of the first of
    REWRITES that takes it and does not decline. Declined, for the reason of the first that did, where
    none does."""
    method.tick()
    reading = method.reading
    letters = sorted(reading.unknown(upper) - {reading.variable}, key=lambda letter: letter.dummy_index)
    kinds, declined = {reading.pieces[letter].kind for letter in letters}, None
    for rewrite in REWRITES:
        try:
            found = rewrite(method, upper, letters, kinds, path)
            if found is not None:
                # All of them first: a rewrite that declines part of the way leaves none behind.
                yield from list(found)
                return
        except Declined as reason:
            declined = declined or reason
    raise declined or Declined("pieces of several kinds")


def by_powers_of_e(method, part):
    """A part of several pieces with each that has a writing with powers of e written so, sin and cos on the real
    line too: with others beside them they are not undone by their row there."""
    pieces = method.reading.pieces
    return part.xreplace({letter: as_powers_of_e(method.reading, letter) for letter in part.free_symbols
                          if letter in pieces and record(pieces[letter].kind).of_e is not None})


def _with_powers_of_e(method, upper, _letters, _kinds, path):
    written = by_powers_of_e(method, upper)
    return method.zeros(written, sympy.S.Zero, path) if written != upper else None


def _by_cases(method, upper, letters, _kinds, path):
    """Each sign of each absolute value among the pieces, wherever else it stands in them: as |x| is x or −x, e^|x| is
    eˣ or e^(−x)."""
    return _of_each_sign(method, upper, [letter for letter in letters if method.reading.pieces[letter].kind is sympy.Abs], path)


def _by_cases_within(method, upper, letters, _kinds, path):
    """The same of those that stand inside the pieces alone, as in e^|x| + eˣ, where nothing else takes them."""
    return _of_each_sign(method, upper, _sizes_within(method.reading, letters), path)


def _sizes_within(reading, letters):
    """The absolute values in the pieces, each once, but for those inside another."""
    found = {}
    for letter in letters:
        if reading.pieces[letter].kind is sympy.Abs:
            found[letter] = None
        else:
            found.update(dict.fromkeys(_sizes_within(reading, sorted(
                reading.unknown(reading.pieces[letter].inside) - {reading.variable}, key=lambda one: one.dummy_index))))
    return list(found)


def _of_each_sign(method, upper, sizes, path):
    reading = method.reading
    if not sizes:
        return None
    if not method.real:
        raise NeedsReal()
    pieces = [reading.pieces[letter] for letter in sizes]
    # Those of a number times one thing have one sign between them, as |x/3| and |−2x| have: the first of
    # each such, and of each piece which first it goes with and whether it is that way round.
    firsts, ways = [], []
    for piece in pieces:
        ratios = [sympy.cancel(piece.inside / first.inside) for first in firsts]
        same = next((place for place, ratio in enumerate(ratios) if ratio.is_positive or ratio.is_negative), len(firsts))
        ways.append((same, -1 if same < len(firsts) and ratios[same].is_negative else 1))
        firsts += [piece] if same == len(firsts) else []
    if len(firsts) > limits.MOST_CASES or not all(reading.is_real(piece.inside) for piece in pieces):
        raise Declined("absolute values that are too many, or of what is not shown to be real")
    # A sign that what is inside has at no real number makes no case: x² + 1 is never below 0.
    every = [()]
    for first in firsts:
        able = [sign for sign in (1, -1) if decide.asks(sign * first.inside, decide.GE) is not None]
        every = [(*signs, sign) for sign in able for signs in every]
    cases = []
    for chosen in every:
        signs = [way * chosen[place] for place, way in ways]
        case = reading.with_signs(upper, {letter: (sign, piece) for letter, piece, sign in zip(sizes, pieces, signs)})
        cases.append((case, Case([(piece.source.args[0], sign) for piece, sign in zip(pieces, signs)])))
    return (found for case, step in cases for found in method.zeros(case, sympy.S.Zero, path + (step,)))


def _the_same_twice(method, upper, letters, _, path):
    """g(u) − g(v), g a function that is no value twice, is 0 where u − v is."""
    reading = method.reading
    if len(letters) != 2 or upper.has(reading.variable):
        return None
    one, other = (reading.pieces[letter] for letter in letters)
    if one.kind != other.kind or one.index != other.index or one.kind != ROOT and not is_ranged(one.kind):
        return None
    polynomial = sympy.Poly(upper, *letters)
    if set(polynomial.monoms()) != {(1, 0), (0, 1)} or not decide.is_zero(sum(polynomial.coeffs())):
        return None
    # c·g(u) − c·g(v) is 0 wherever c is, whatever u and v are: c is taken not to be 0.
    method.is_zero(polynomial.coeffs()[0], True)
    return method.zeros(one.inside - other.inside, sympy.S.Zero, path)


def _one_power_of_e(method, upper, letters, kinds, path):
    reading = method.reading
    if kinds != {sympy.exp} or upper.has(reading.variable):
        return None
    polynomial = sympy.Poly(upper, *letters)
    insides = [reading.pieces[letter].inside for letter in letters]
    terms = polynomial.terms()
    if len(terms) == 2:
        # c·e^u + d·e^v = 0 is e^(u − v) = −d/c, as neither power is ever 0.
        (first, times), (second, other) = terms
        method.is_zero(times, True)
        power = sum((one - two) * inside for one, two, inside in zip(first, second, insides))
        return method.zeros(reading.e_to(power), -other / times, path)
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
    return method.zeros(upper.xreplace(powers), sympy.S.Zero, path)


def _a_product(method, upper, letters, kinds, path):
    reading = method.reading
    if kinds != {sympy.log} or upper.has(reading.variable):
        return None
    polynomial = sympy.Poly(upper, *letters)
    times = [polynomial.coeff_monomial(letter) for letter in letters]
    shares = [sympy.cancel(each / times[0]) for each in times]
    if polynomial.total_degree() != 1 or not all(share.is_Rational for share in shares):
        raise Declined("logarithms that are not in a sum, each times a fraction")
    scale = sympy.ilcm(1, 1, *(share.q for share in shares))
    method.is_zero(times[0], True)
    counts = [int(share * scale) for share in shares]
    rest = polynomial.coeff_monomial(1) * scale / times[0]
    pieces = [reading.pieces[letter] for letter in letters]
    product = sympy.Mul(*(piece.inside ** count for piece, count in zip(pieces, counts)))
    step = Logs([(count, piece.source) for piece, count in zip(pieces, counts)], rest)
    return method.zeros(product, sympy.exp(-rest), path + (step,))


def _without_roots(method, upper, letters, kinds, path):
    reading, variable = method.reading, method.reading.variable
    under = [letter for letter in letters if reading.pieces[letter].kind != ROOT]
    if ROOT not in kinds or len(under) > 1:
        return None
    letters = [letter for letter in letters if letter not in under]
    pieces = [reading.pieces[letter] for letter in letters]
    inside, parities = pieces[0].inside, {piece.index % 2 for piece in pieces}
    if under and inside != under[0]:
        return None
    if all(piece.inside == inside for piece in pieces) and len(parities) == 1 \
            and (inside == variable or not upper.has(variable)):
        # Each is a whole power of the root whose index is the least they all divide.
        index = sympy.ilcm(1, 1, *(piece.index for piece in pieces))
        one = reading.letter(ROOT, inside, None, int(index))
        powers = {letter: one ** int(index / piece.index) for letter, piece in zip(letters, pieces)}
        powers[inside if under else variable] = one ** int(index)
        return method.zeros(upper.xreplace(powers), sympy.S.Zero, path)
    if under:
        return None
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
    return method.zeros(out, sympy.S.Zero, path + (step,))


def _each_factor(method, upper, _letters, _kinds, path):
    if sympy.count_ops(upper) > limits.MOST_OPERATIONS:
        return None
    parts = sympy.Mul.make_args(sympy.factor(upper))
    factors = [factor.base if factor.is_Pow and factor.exp.is_Integer else factor
               for factor in parts if method.reading.unknown(factor)]
    if len(factors) < 2:
        return None
    # A factor of names alone is taken not to be 0.
    _ = [method.is_zero(factor, True) for factor in parts if not method.reading.unknown(factor)]
    return (found for factor in factors for found in method.zeros(factor, sympy.S.Zero, path))


# The rewrites, in the order they are tried. Each is given a polynomial in several pieces, the letters of
# those and their kinds, and gives the candidates at which it is 0, or None where it is not one for it.
REWRITES = (_with_powers_of_e, _by_cases, _the_same_twice, _one_power_of_e, _a_product, _without_roots, _each_factor,
            _by_cases_within)
