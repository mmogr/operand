"""Solve's one method: an equation that is a polynomial, or a quotient of two, in one inner piece is solved
for the piece, and the piece is undone by its row (rows.py). A piece inside another is the same again.

The equation is read as it was typed (`Reading`), and not as SymPy builds it, which makes ∛u of √(u^(2/3))
and so loses a root. Its pieces are the largest parts with the variable in them that are no sum, product
or whole power: a root, e to a power, a logarithm, an absolute value, a function. Each is a letter in a
quotient of polynomials, so SymPy's rules for a power of a power, a logarithm or an absolute value are
never asked. What has no variable in it is worked out. A power to a fraction p/q is the pth power of the
root of index q, b to a power is e to that power times ln b, and a function of its own inverse of
something, as sinh(sinh⁻¹ u) or e^(ln u), is that thing, which it is wherever it has a value. Which
functions are pieces, and all that is known of each, is its record (rows.RECORDS).

`Method.zeros` gives every number at which a part is a value, as candidates:

1. What is not the variable is peeled: a sum with one term that has it, a product with one such factor,
   a whole power, which is each of its n roots in turn and is never multiplied out, and one piece.
2. What cannot be peeled is a quotient of polynomials in its pieces. With one piece, or the variable
   alone, the roots of its upper part are found: by a formula to limits.MOST_FORMULA_DEGREE or of two
   terms, and of fractions by isolating them, the real ones first. With several pieces a rewrite
   (rewrites.py) makes them one, or the method declines (rows.Declined).
3. A piece that is to be w is undone by its row where the row says it is ever w. A row with no end is read
   on the real line, where what is inside it is real by what it is made of, and otherwise asks to be
   (`NeedsReal`).

A candidate carries the rewrites on its way that can add a number that is no solution, each of which
settles it by a reason of its own (stands.py), whether a row's range left it out, and what its rows ask of
the other names (`Candidate.asks`). Every solution is among the candidates, at the values of the names
at which nothing the method divided by is 0 (`Method.taken`): a method that cannot say so declines.
"""

import sympy

from . import decide, decimals, isolate, limits, rewrites, rows
from .rows import RECORDS, ROOT, Declined, NeedsReal
from .sentences import Failed

# What marks a candidate that a row's range left out. It is no solution by the row, and is still held to
# the equation, so that a row that is too narrow is seen (stands.py).
LEFT_OUT = "left out"
BY_ZERO = "an equation that divides by 0 whatever the variable is"
JOINED = "an odd root of what has a name in it, which SymPy joins with another power"


class Known:
    """A mark on the way to a candidate: what a `piece` with a name in its `value` is there."""

    def __init__(self, piece, value):
        self.piece, self.value = piece, value

    def put_in(self, part):
        """A part of the equation as typed with the piece as that value, and a power of a root as its power."""
        if self.piece.kind != ROOT:
            return part.xreplace({self.piece.source: self.value})
        # The fraction it is typed to is not worked out in the equation as typed.
        powers = {power: constant(power.exp) for power in part.atoms(sympy.Pow) if power.base == self.piece.source.base}
        return part.xreplace({power: self.value ** count.p for power, count in powers.items()
                              if count.is_Rational and count.q == self.piece.index})


class Candidate:
    """A number that may solve the equation, and the rewrites and marks on its way."""

    def __init__(self, value, path):
        self.value, self.path = value, path

    @property
    def asks(self):
        """What its way asks of the other names, each a whole statement (decide.Asked)."""
        return [step for step in self.path if isinstance(step, decide.Asked)]


class Piece:
    """A part that is no sum, product or whole power: what it is (`kind`, a function or ROOT with its
    `index`), what is inside it, read, and the part as it was typed (`source`), which a piece a rewrite
    made has none of."""

    def __init__(self, kind, inside, source, index=None):
        self.kind, self.inside, self.source, self.index = kind, inside, source, index

    def row(self, real):
        """Its row, which for a function may be one it has on the real line alone, or None."""
        if self.kind == ROOT:
            return rows.Root(self.index)
        return RECORDS[self.kind].row or real and RECORDS[self.kind].on_the_line or None


def constant(part):
    """What a part with no variable in it is worth, as the app reads it: an odd root of a number below 0
    is the real one, as build.py makes it, and one of what has a name in it is an `OddRoot` (rows.py),
    which SymPy joins with no other power."""
    if part.is_Atom:
        return part
    made = [constant(item) for item in part.args]
    if part.is_Pow:
        base, exponent = made
        if exponent.is_Rational and exponent.q % 2 == 1 and exponent.q > 1:
            if base.free_symbols:
                return rows.odd_root(base, exponent.q) ** exponent.p
            if base.is_number and base.is_extended_negative:
                return (-1 if exponent.p % 2 else 1) * (-base) ** exponent
    found = part.func(*made)
    if found.has(*decide.NO_VALUE):
        raise Declined("a part with no value")
    return found


def as_given(value):
    """A value of the method with each odd root in it written as a power, as an answer has it. The one
    place that says whether that may be given: only where what is written, read as the app reads it, is
    the value again. SymPy makes a^(5/6) of ∛a·√a, a of ∛a·⁶√a·√a and ⁶√a of √∛a, and a^(2/3) of √a·⁶√a,
    none of which is worth the same where a is below 0, and each is declined here whatever made it."""
    value = value.replace(rows.OddRoot, rows.odd_root)
    written = value.replace(rows.OddRoot, lambda under, index: under ** sympy.Rational(1, index))
    if rows.reduced(constant(written)) != rows.reduced(value.doit()):
        raise Declined(JOINED)
    return written


class Reading:
    """An equation as typed, read into quotients of polynomials in the variable and in letters, each
    letter a piece. The same piece is the same letter wherever it stands."""

    def __init__(self, variable, real=False):
        self.variable, self.real, self.pieces, self._letters = variable, real, {}, {}
        # What the equation asks of the names for it to be read, whatever its solutions are (decide.Asked).
        self.asks = []

    def read(self, part):
        if not part.has(self.variable):
            return constant(part)
        if part == self.variable:
            return part
        if part.is_Add or part.is_Mul:
            return part.func(*[self.read(item) for item in part.args])
        if part.is_Pow:
            return self._power(part)
        if isinstance(part, sympy.log):
            if len(part.args) == 2 and part.args[1].free_symbols:
                raise Declined("a logarithm to a base with the variable or a name in it")
            with sympy.evaluate(False):
                natural = sympy.log(part.args[0])
            found = self.letter(sympy.log, self.read(part.args[0]), natural)
            return found if len(part.args) == 1 else found / sympy.log(constant(part.args[1]))
        if isinstance(part, sympy.exp):
            return self.e_to(self.read(part.args[0]), part)
        if type(part) in RECORDS and len(part.args) == 1:
            return self.function(type(part), self.read(part.args[0]), part)
        raise Declined("no row for what the variable is in")

    def function(self, kind, inside, source):
        """A function of `inside`: a piece, or what is inside `inside` where that is the function it
        undoes, as sin(sin⁻¹ u) is u wherever sin⁻¹ u has a value."""
        undone = self.pieces.get(inside)
        if undone is not None and undone.kind is RECORDS[kind].undoes:
            return undone.inside
        return self.letter(kind, inside, source)

    def _power(self, part):
        base, exponent = part.args
        if exponent.has(self.variable):
            if base.has(self.variable):
                raise Declined("the variable in a base and in its power")
            base = constant(base)
            if base.free_symbols:
                # A power of what has a name in it is e to a power where that is not 0, and one that is
                # real, on the real line, where it is above 0.
                asked = decide.asks(base, decide.GT if self.real else decide.NE)
                self.asks += asked or []
                power = sympy.log(base)
            else:
                asked = [] if decide.side(base) == decide.ABOVE else None
                power = sympy.expand_log(sympy.log(base), force=True)
            if asked is None:
                raise Declined("a base that is not shown to be above 0")
            return self.e_to(self.read(exponent) * power, part)
        exponent = constant(exponent)
        if exponent.is_Integer:
            return self.read(base) ** exponent
        if not exponent.is_Rational:
            raise Declined("a power to what is no fraction")
        with sympy.evaluate(False):
            source = sympy.Pow(base, sympy.Rational(1, exponent.q))
        return self.letter(ROOT, self.read(base), source, exponent.q) ** exponent.p

    def e_to(self, inside, source=None):
        """e to `inside`: a piece, or a number where nothing in `inside` is unknown."""
        inside = sympy.expand(inside)
        return self.function(sympy.exp, inside, source) if self.unknown(inside) else sympy.exp(inside)

    def letter(self, kind, inside, source, index=None):
        key = (kind, index, inside)
        if key not in self._letters:
            self._letters[key] = sympy.Dummy("t")
            self.pieces[self._letters[key]] = Piece(kind, inside, source, index)
        return self._letters[key]

    def unknown(self, part):
        """The variable and the letters in a part."""
        return {name for name in part.free_symbols if name == self.variable or name in self.pieces}

    def is_real(self, part):
        """Whether a part is real at every real value of the variable and the names, where it has one."""
        def of_letter(letter):
            piece = self.pieces.get(letter)
            if piece is None:
                return True
            real = piece.index % 2 == 1 if piece.kind == ROOT else RECORDS[piece.kind].real
            return bool(real) and self.is_real(piece.inside)
        return decide.is_real_valued(part, of_letter, self.asks)


class Method:
    """One asking of an equation's solutions: over the real numbers where `real`, and otherwise over the
    complex ones. It declines past limits.MOST_STEPS, and past `most` in the numbers it comes to, added up."""

    def __init__(self, variable, real, most=limits.MOST_WORK):
        self.reading, self.variable, self.real = Reading(variable, real), variable, real
        self.steps, self.work, self.most = 0, 0, most
        # What was taken not to be 0 on the way, as it is not in general, each an expression in names: where
        # one is 0 the equation is another, and may have solutions that are no candidates.
        self.taken = []

    def solutions(self, equation):
        """The candidates of an equation as typed."""
        left, right = self.reading.read(equation.lhs), self.reading.read(equation.rhs)
        if self.reading.unknown(right):
            left, right = left - right, sympy.S.Zero
        return self.zeros(left, right, ())

    def tick(self, value=sympy.S.Zero, times=1):
        self.steps += 1
        self.work += times * decimals.size_written(value)
        if self.steps > limits.MOST_STEPS or self.work > self.most:
            raise Declined("too many steps")

    def is_zero(self, value, taken=False):
        """Whether a number is 0, or an expression in names is whatever they are. `taken` where the method
        goes on as though it is not, which is noted of names."""
        found = decide.is_zero(value)
        if found is None:
            raise Declined("a number is not told from 0")
        if taken and not found and value.free_symbols:
            self.taken.append(value)
        return found

    def zeros(self, part, value, path):
        """Each candidate at which `part` is `value`, a number or an expression in names."""
        # A candidate is worked out again as it is held to the equation, and as it is given.
        self.tick(value, 3 if part == self.variable else 1)
        unknown = self.reading.unknown(part)
        if not unknown:
            self.dropped_out(part - value)
        elif part == self.variable:
            yield Candidate(value, path)
        elif part in self.reading.pieces:
            yield from self._through(part, value, path)
        elif part.is_Add and part.as_independent(*unknown, as_Add=True)[0] != 0:
            still, moving = part.as_independent(*unknown, as_Add=True)
            yield from self.zeros(moving, value - still, path)
        elif part.is_Mul and part.as_independent(*unknown, as_Add=False)[0] != 1:
            still, moving = part.as_independent(*unknown, as_Add=False)
            if self.is_zero(still, True):
                raise Declined("a factor that is 0")
            yield from self.zeros(moving, value / still, path)
        elif part.is_Pow and part.exp.is_Integer:
            yield from self._power(part.base, int(part.exp), value, path)
        elif part.is_Mul and self.is_zero(value):
            # A product is 0 where a factor is, and what divides is never 0.
            for factor in part.args:
                if not (factor.is_Pow and factor.exp.is_negative):
                    yield from self.zeros(factor, sympy.S.Zero, path)
        else:
            yield from self.quotient(part - value, path)

    def dropped_out(self, rest):
        """The variable has dropped out and `rest` is to be 0: no number solves that where it is not 0."""
        if self.is_zero(rest, True):
            raise Declined("every number solves a part")

    def _power(self, base, count, value, path):
        if count < 0:
            # 1 over something is never 0.
            if not self.is_zero(value, True):
                yield from self.zeros(base ** -count, 1 / value, path)
        elif self.is_zero(value):
            yield from self.zeros(base, sympy.S.Zero, path)
        else:
            for root in self._roots_of(value, count, base):
                yield from self.zeros(base, root, path)

    def _roots_of(self, value, count, base):
        """The `count` numbers whose power is `value`, which is not 0: as xⁿ = c has them written
        (binomials.py), and of what has a name or an isolated root in it, or is not real and is past
        limits.MOST_PARTED, one root times each root of 1: the principal one, or of an odd index and what
        has a name in it the one the app reads. On the real line those of a `base` that is real there are
        the real ones, where there are names: the first, and less the first of an even index."""
        if count > limits.MOST_CANDIDATES:
            raise Declined("too many roots")
        if not value.free_symbols and not value.has(decimals.Isolated) \
                and (sympy.count_ops(value) <= limits.MOST_PARTED or value.is_real):
            letter = sympy.Dummy()
            yield from sympy.polys.polyroots.roots_binomial(sympy.Poly(letter ** count - value, letter))
            return
        is_odd = count > 1 and count % 2 and value.free_symbols
        first = rows.odd_root(value, count) if is_odd else value ** sympy.Rational(1, count)
        real = self.real and value.free_symbols and self.reading.is_real(base)
        yield from (first * sympy.exp(2 * sympy.pi * sympy.I * place / count) for place in range(count)
                    if not real or 2 * place % count == 0)

    def _through(self, letter, value, path):
        """The candidates at which a piece is `value`: what is inside it is what its row undoes it to."""
        self.tick()
        piece = self.reading.pieces[letter]
        path += (Known(piece, value),) if piece.source is not None and value.free_symbols else ()
        row = piece.row(self.real)
        if rewrites.is_written(self, piece):
            if self.real and value.free_symbols and self.reading.is_real(piece.source):
                # What is real is no value that is not, and so asks of the names that the value is real.
                asked = decide.real_where(value)
                if asked is None:
                    return
                path += () if decide.is_unsaid(asked) else tuple(asked)
            yield from self.zeros(rewrites.as_powers_of_e(self.reading, letter), value, path)
            return
        if row is None:
            raise Declined("no row for what the variable is in")
        fits = row.fits(value, self.real)
        if fits is None:
            raise Declined("a range is not decided")
        if isinstance(fits, tuple):
            # What the row asks of the names goes with each candidate it gives.
            path += fits
        if row.ends and fits is False:
            yield from self._left_out(piece, row.undone(value), path + (LEFT_OUT,))
        elif row.ends:
            for inside in row.undone(value):
                yield from self.zeros(piece.inside, inside, path)
        elif fits or self.real:
            # What the row is never on the real line it may be where what is inside it is not real, as
            # e^(2·tanh⁻¹ x) is below 0 where x is past 1: so that is shown before the row says never.
            if not self.real:
                raise NeedsReal()
            if not self.reading.is_real(piece.inside):
                written = RECORDS.get(type(piece.source))
                turned = written is not None and written.turned
                raise Declined("no row on the real line yet for a function of an angle" if turned
                               else "what is inside a row with no end is not shown to be real")
            found = row.real(value) if fits else []
            if found is None:
                raise Declined("a sign is not decided")
            for inside in found:
                yield from self.zeros(piece.inside, inside, path)

    def _left_out(self, piece, undone, path):
        """The candidates a range leaves out, as far as they are found. None is a solution, so what is
        taken not to be 0 on the way to one is asked of nothing."""
        taken = len(self.taken)
        try:
            for inside in undone:
                yield from self.zeros(piece.inside, inside, path)
        except (Declined, NeedsReal):
            return
        finally:
            del self.taken[taken:]

    def quotient(self, difference, path):
        """The candidates at which a quotient of polynomials in pieces is 0: those of its upper part."""
        self.tick()
        upper, under = sympy.fraction(sympy.together(difference))
        unknown = self.reading.unknown(upper)
        if not unknown:
            self.dropped_out(upper)
        elif len(unknown) > 1:
            yield from rewrites.rewritten(self, upper, path)
        else:
            (letter,) = unknown
            for root in self.roots(upper, letter):
                # Where the lower part is 0 as well the quotient has no value there.
                if not self.is_zero(under.subs(letter, root)):
                    yield from self.zeros(letter, root, path)
                elif self.is_zero(under):
                    raise Declined(BY_ZERO)

    def roots(self, upper, letter):
        """Each root of a polynomial in one letter, once."""
        try:
            polynomial = sympy.Poly(upper, letter)
        except sympy.PolynomialError as error:
            raise Declined("not a polynomial in a piece") from error
        # A coefficient that is 0, though it is not written so, is no term: (ln 6 − ln 2 − ln 3)·t² is none.
        polynomial = sympy.Poly.from_dict(
            {power: times for power, times in polynomial.terms() if not self.is_zero(times)}, letter)
        if polynomial.is_zero or self.is_zero(polynomial.LC(), True):
            raise Declined("every number solves a part")
        degree, zero = polynomial.degree(), polynomial.monoms()[-1][0]
        if degree == 0:
            self.dropped_out(polynomial.as_expr())
            return
        if zero:
            yield sympy.S.Zero
            polynomial = sympy.Poly(sympy.cancel(polynomial.as_expr() / letter ** zero), letter)
            degree -= zero
            if degree == 0:
                return
        times = polynomial.all_coeffs()
        if len(polynomial.terms()) == 2:
            yield from self._roots_of(-times[-1] / times[0], degree, letter)
        elif degree <= limits.MOST_FORMULA_DEGREE:
            under = sympy.sqrt(times[1] ** 2 - 4 * times[0] * times[2])
            yield from ((-times[1] + sign * under) / (2 * times[0]) for sign in (1, -1))
        elif degree > limits.MOST_DEGREE or not all(times.is_Rational for times in polynomial.coeffs()):
            raise Declined("a polynomial past the second degree whose roots are not isolated")
        else:
            yield from self._isolated(sympy.Poly(polynomial.as_expr(), letter, domain="QQ"))

    def _isolated(self, polynomial):
        """The roots of a polynomial over the fractions, the real ones first: those of each factor by a
        formula where it is short enough for one, and otherwise as isolate.py tells them apart."""
        found = []
        for factor, _ in polynomial.factor_list()[1]:
            if factor.degree() <= limits.MOST_FORMULA_DEGREE:
                found += list(self.roots(factor.as_expr(), factor.gen))
                continue
            try:
                found += isolate.held(factor)
            except Failed as failed:
                raise Declined("roots that are not told apart") from failed
        real = [root for root in found if root.is_real]
        yield from real
        yield from (root for root in found if root not in real)
