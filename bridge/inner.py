"""Solve's one method: an equation that is a polynomial, or a quotient of two, in one inner piece is solved
for the piece, and the piece is undone by its row (rows.py). A piece inside another is the same again.

The equation is read as it was typed (`Reading`), and not as SymPy builds it, which makes ∛u of √(u^(2/3))
and so loses a root. Its pieces are the largest parts with the variable in them that are no sum, product
or whole power: a root, e to a power, a logarithm, an absolute value, a function. Each is a letter in a
quotient of polynomials, so SymPy's rules for a power of a power, a logarithm or an absolute value are
never asked. What has no variable in it is worked out. A power to a fraction p/q is the pth power of the
root of index q, b to a power is e to that power times ln b, and a function of its own inverse of
something, as sinh(sinh⁻¹ u) or e^(ln u), is that thing, which it is wherever it has a value. What is known
of a function is its record (rows.RECORDS), and one without a record is a piece that nothing undoes.

`Method.zeros` gives every number at which a part is a value, as candidates:

1. What is not the variable is peeled: a sum with one term that has it, a product with one such factor,
   a whole power, which is each of its n roots in turn and is never multiplied out, and one piece.
2. What cannot be peeled is a quotient of polynomials in its pieces. With one piece, or the variable
   alone, the roots of its upper part are found: by a formula to limits.MOST_FORMULA_DEGREE or of two
   terms, past it as they are written of a polynomial typed alone or by isolating them, the real ones first,
   of numbers that are not real as the ones of it among the roots of it times its conjugate, and of one in a
   power of the piece as the roots of what that power is. With several pieces a rewrite (rewrites.py) makes
   them one, or the method declines (rows.Declined).
3. A piece that is to be w is undone by its row where the row says it is ever w. A row with no end is read
   on the real line, where what is inside it is real by what it is made of, and otherwise asks to be
   (`NeedsReal`).

A candidate carries the rewrites on its way that can add a number that is no solution, each of which
settles it by a reason of its own (stands.py), whether a row's range left it out, and what its rows ask of
the other names (`Candidate.asks`). Every solution is among the candidates, at the values of the names
at which nothing the method divided by is 0 (`Method.taken`): a method that cannot say so declines.
"""

import sympy

from . import build, check, decide, decimals, isolate, limits, parameters, powers, rewrites, roots, rows
from .rows import RECORDS, ROOT, Declined, NeedsReal
from .sentences import Failed

# What marks a candidate that a row's range left out. It is no solution by the row, and is still held to
# the equation, so that a row that is too narrow is seen (stands.py).
LEFT_OUT = "left out"
BY_ZERO = "an equation that divides by 0 whatever the variable is"
PAST = "a polynomial past the second degree whose roots are not isolated"
JOINED = "an odd root of what has a name in it, which SymPy joins with another power"


class Known:
    """A mark on the way to a candidate: what a `piece` is there, where it or its `value` has a name in it."""

    def __init__(self, piece, value):
        self.piece, self.value = piece, value

    def put_in(self, part, variable):
        """A part of the equation as typed with the piece as that value, what a root is of as a power of it, or
        of what the piece is a whole power of (`Method._of_one_power`)."""
        if self.piece.kind is None:
            # (3x)⁷ is read as 3⁷x⁷, and (x³)⁵ as x¹⁵. Beside x³, neither a³ nor (x³ − a³)³ is a power of x.
            powers = {power: (*constant(power.base).as_base_exp(), power.exp) for power in part.atoms(sympy.Pow)}
            lines = {power: (sympy.cancel(base / self.piece.inside), count * times)
                     for power, (base, count, times) in powers.items()
                     if count.is_Integer and times.is_Integer and count * times % self.piece.index == 0}
            return part.xreplace({power: line ** count * self.value ** (count / self.piece.index)
                                  for power, (line, count) in lines.items() if not line.has(variable)})
        if self.piece.kind != ROOT:
            return part.xreplace({self.piece.source: self.value})
        # The fraction it is typed to is not worked out in the equation as typed.
        powers = {power: constant(power.exp) for power in part.atoms(sympy.Pow) if power.base == self.piece.source.base}
        return part.xreplace({self.piece.source.base: self.value ** self.piece.index,
                              **{power: self.value ** count.p for power, count in powers.items()
                                 if count.is_Rational and count.q == self.piece.index}})


class Taken:
    """What the method took not to be 0, an expression in names. On the way to a candidate it is of that one alone:
    where it is 0, that is none, and nothing else is there in its place. `solves_all` where every number solves a
    part of the equation where it is 0, as of b in x − x = b."""

    def __init__(self, value, solves_all=False):
        self.value, self.solves_all = value, solves_all


class Candidate:
    """A number that may solve the equation, the rewrites and marks on its way, and whether it is written as it
    is to be given."""

    def __init__(self, value, path, is_written=False):
        self.value, self.path, self.is_written = value, path, is_written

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
        record = rows.record(self.kind)
        return record.row or real and record.on_the_line or None

    def record(self):
        """Its record, or None where it has none."""
        return rows.of_power(sympy.Rational(1, self.index), False) if self.kind == ROOT else RECORDS.get(self.kind)

    def is_never_below_0(self):
        """Whether it is so of any real number that it is real of, as eˣ, |x| and √x are."""
        if self.kind != ROOT:
            return decide.is_never_below_0(self.kind(rows.REAL))
        # An odd root has the sign of what it is of, as the app reads it.
        return self.index % 2 == 0


def constant(part):
    """What a part with no variable in it is worth, as the app reads it, by the rule a line is built by
    (build.power): an odd root of a number below 0 is the real one, and one of what has a name in it is an
    `OddRoot` (rows.py), which SymPy joins with no other power."""
    if part.is_Atom:
        return part
    made = [constant(item) for item in part.args]
    found = build.power(*made) if part.is_Pow else part.func(*made)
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


def _told(value):
    """`value`, or the number it is shown to be whatever its names are, as (a·sin π/7 + 1)/(a·cos 5π/14 + 1) is 1."""
    if value.free_symbols and not value.has(rows.OddRoot) and parameters.irrationals(value):
        for place in ({}, *({name: 1} for name in sorted(value.free_symbols, key=str))):
            # Where all but one of the names are 0 the number is short.
            number = value.subs({name: place.get(name, 0) for name in value.free_symbols})
            if not number.has(*decide.NO_VALUE):
                return number if decide.is_zero(sympy.expand_log(value - number, factor=True)) else value
    return value


def _under_each(rest, letter, count):
    """What each power of `letter` in a part is divided by to the same power times `count`, or 1."""
    terms, found = {}, set()
    for part in rest.atoms(sympy.Mul):
        powers = dict(factor.as_base_exp() for factor in part.args)
        if letter in powers:
            terms[part] = sympy.S.Zero
            found.add(sympy.Mul(*(base ** (power / count / -powers[letter]) for base, power in powers.items()
                                  if power.is_Integer and power % (count * powers[letter]) == 0
                                  and power / powers[letter] < 0)))
    return found.pop() if len(found) == 1 and not rest.xreplace(terms).has(letter) else sympy.S.One


class Reading:
    """An equation as typed, read into quotients of polynomials in the variable and in letters, each
    letter a piece. The same piece is the same letter wherever it stands."""

    def __init__(self, variable, real=False):
        self.variable, self.real, self.pieces, self._letters, self._real = variable, real, {}, {}, {}
        # What the equation asks of the names for it to be read, whatever its solutions are (decide.Asked).
        self.asks = []
        # Whether a function of the inverse of another is written with roots, and whether one was (`function`).
        self.by_roots, self.has_roots = True, False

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
            found = self.function(sympy.log, self.read(part.args[0]), natural)
            return found if len(part.args) == 1 else found / sympy.log(constant(part.args[1]))
        if isinstance(part, sympy.exp):
            return self.e_to(self.read(part.args[0]), part)
        if isinstance(part, sympy.Function) and len(part.args) == 1:
            return self.function(type(part), self.read(part.args[0]), part)
        raise Declined("no row for what the variable is in")

    def function(self, kind, inside, source):
        """A function of `inside`: a piece, or what is inside `inside` where that is the function it
        undoes, as sin(sin⁻¹ u) is u wherever sin⁻¹ u has a value. One of the inverse of another is what SymPy
        has it as with roots, as cos(sin⁻¹ u) is √(1 − u²), whose real part is never below 0 (`Method.solutions`)."""
        undone = self.pieces.get(inside)
        if undone is not None and undone.kind is rows.record(kind).undoes:
            return undone.inside
        if self.real and kind is sympy.log and undone is not None and undone.kind is sympy.exp and self.is_real(undone.inside):
            # On the real line ln eᵘ is u where u is real.
            return undone.inside
        if self.by_roots and undone is not None and undone.source is not None and rows.is_ranged(undone.kind) and rows.record(kind).of_e:
            of = sympy.Dummy()
            made = kind(undone.kind(of))
            if not made.has(sympy.Function):
                with sympy.evaluate(False):
                    made = made.xreplace({of: undone.source.args[0]})
                self.has_roots = True
                return self.read(made)
        return self.letter(kind, inside, source)

    def _power(self, part):
        base, exponent = part.args
        if base.has(self.variable) and exponent.has(self.variable):
            # u to the power x/x is u, wherever x/x has a value.
            exponent = self.read(exponent)
            if self.unknown(exponent):
                raise Declined("the variable in a base and in its power")
        if exponent.has(self.variable):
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
        # e^(2·ln u) is u², wherever ln u has a value.
        logs = {letter: inside.coeff(letter) for letter in self.unknown(inside)
                if letter in self.pieces and self.pieces[letter].kind is sympy.log}
        whole = {letter: times for letter, times in logs.items() if times.is_Integer and times != 0}
        if whole and inside not in whole:
            rest = inside - sum(times * letter for letter, times in whole.items())
            if not any(rest.has(letter) for letter in whole):
                return sympy.Mul(self.e_to(rest), *(self.pieces[letter].inside ** times for letter, times in whole.items()))
        return self.function(sympy.exp, inside, source) if self.unknown(inside) else sympy.exp(inside)

    def with_signs(self, part, signs):
        """A part with each absolute value of `signs`, a letter's sign and piece, as that sign times what is inside
        it, and so in what the other pieces are of. As typed each is then of the same."""
        typed = {piece.source: (sign, piece.source.args[0]) for sign, piece in signs.values() if piece.source is not None}

        def of(letter):
            if letter in signs:
                sign, piece = signs[letter]
                return sign * piece.inside
            piece = self.pieces.get(letter)
            inside = piece and piece.inside.xreplace({one: of(one) for one in self.unknown(piece.inside)})
            if piece is None or inside == piece.inside:
                return letter
            source = piece.source
            if source is not None:
                with sympy.evaluate(False):
                    source = source.xreplace({size: sign * under for size, (sign, under) in typed.items()})
            if piece.kind == ROOT:
                return self.letter(ROOT, inside, source, piece.index)
            return (self.e_to(inside, source) if piece.kind is sympy.exp else self.function(piece.kind, inside, source))
        return part.xreplace({letter: of(letter) for letter in self.unknown(part)})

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
        """Whether a part is real at every real value of the variable and the names, where it has one: by what
        its pieces are."""
        def of_letter(letter):
            piece = self.pieces.get(letter)
            known = piece and piece.record()
            return piece is None or known is not None and decide.is_met(
                known.needed(piece.inside), self.is_real, self.asks, self._as_real)
        return decide.is_real_valued(part, of_letter, self.asks)

    def _as_real(self, part):
        """A part with each letter in it a real one, which is not below 0 where its piece is not, as eˣ and |x| are."""
        for letter in part.free_symbols & set(self.pieces) - set(self._real):
            self._real[letter] = sympy.Dummy(real=True, nonnegative=self.pieces[letter].is_never_below_0() or None)
        return part.xreplace(self._real)


class Method:
    """One asking of an equation's solutions: over the real numbers where `real`, and otherwise over the
    complex ones. It declines past limits.MOST_STEPS, and past `most` in the numbers it comes to, added up.
    Where `is_in_one` it takes only an equation with the variable in one square root, or in one whole power of a
    line. The roots of a whole power are then written, and in order, as powers.py has them, which may be the first
    alone (`leaves_out`)."""

    def __init__(self, variable, real, most=limits.MOST_WORK, is_in_one=False):
        self.is_in_one, self.leaves_out = is_in_one, False
        self.reading, self.variable, self.real = Reading(variable, real), variable, real
        self.steps, self.work, self.most = 0, 0, most
        # What was taken not to be 0 on the way, as it is not in general (`Taken`): where one is 0 the equation is
        # another, and may have solutions that are no candidates.
        self.taken = ()
        # Whether a root was taken as a formula past the second degree writes it (`_of_a_polynomial`): no solution is
        # then written another way, as that is shown by an exact test.
        self.is_as_found = False

    def solutions(self, equation):
        """The candidates of an equation as typed. Where a function of an inverse was written with roots and it is not
        solved so, they are those with that left as it is: tanh(sinh⁻¹ x) = a is solved for e^(sinh⁻¹ x)."""
        found = self._solutions(equation)
        if not self.reading.has_roots:
            return found
        try:
            return iter(list(found))
        except Declined:
            self.taken, self.reading = (), Reading(self.variable, self.real)
            self.reading.by_roots = False
            return self._solutions(equation)

    def _solutions(self, equation):
        left, right = self.reading.read(equation.lhs), self.reading.read(equation.rhs)
        if self.reading.unknown(right):
            left, right = left - right, sympy.S.Zero
        if self.is_in_one:
            pieces = [self.reading.pieces.get(letter) for letter in self.reading.unknown(left)]
            if len(pieces) != 1 or pieces[0] is None or pieces[0].index != 2:
                return self._of_one_power(left - right)
        if left.is_Mul and right == 0 and self.reading.unknown(left):
            # A name typed as a factor, as in a·eˣ = 0, is not noted as one at which every number is a solution.
            still, left = left.as_independent(*self.reading.unknown(left), as_Add=False)
            if self.is_zero(still, True):
                raise Declined("a factor that is 0")
        return self.zeros(left, right, ())

    def _of_one_power(self, part):
        """The candidates at which a part is 0 that is a quotient of polynomials in one whole power of a line, and
        has the variable nowhere else: where each factor of the upper one says what that power is."""
        found = [power for power in part.atoms(sympy.Pow) if self._is_a_line(power.base)]
        count, letter = int(sympy.igcd(0, 0, *(power.exp for power in found))), sympy.Dummy("z")
        rest = part.xreplace({power: letter ** (power.exp / count) for power in found}) if count > 1 else part
        if len({power.base for power in found}) != 1 or rest.has(self.variable, *self.reading.pieces) \
                or part.free_symbols == {self.variable}:
            raise Declined("the variable in more than one root or power, or no other name")
        # ((x + c)/b)³⁶ is read as (x + c)³⁶/b³⁶, and is a power of (x + c)/b as it was typed.
        under = _under_each(rest, letter, count)
        rest = rest.subs(letter, letter * under ** count) if under != 1 else rest
        # So is 4b²/(x + c)², which every x solves as 0 where b is 0.
        self.is_zero(under, True)
        line, upper, factors = found[0].base / under, sympy.fraction(sympy.together(rest))[0], [rest]
        self.reading.pieces[letter] = Piece(None, line, None, count)
        degree, times = sympy.degree(upper, letter), sympy.LC(upper, letter)
        if degree > 1:
            if not decide.is_short(rest):
                raise Declined("a quotient in a power that is too long to factor")
            found = [factor for factor, _ in sympy.factor_list(upper)[1]]
            factors = sorted((factor for factor in found if factor.has(letter)), key=sympy.count_ops)
            for times in set(found) - set(factors):
                self.is_zero(times, True)
        elif degree and not decide.is_short(times) and times.is_polynomial(*times.free_symbols):
            # (a + b)¹² is taken out of what multiplies the power, as it was typed. Of degree 0 the power has
            # cancelled out, and what is left says of no power what it is.
            factors = [sympy.factor(times) * letter + upper.subs(letter, 0)]
        for factor in factors:
            powers_of = sympy.Poly(factor, letter).monoms() if degree > 1 else ()
            if len(powers_of) > 1 and powers_of[0] != (1,):
                # Where it is z², as in z³ = a·z, it is the power to twice the index that is found.
                if len(powers_of) > 2 or powers_of[1] != (0,):
                    raise Declined("a power that is a root of a polynomial of more than two terms")
                whole = sympy.Dummy("z")
                self.reading.pieces[whole] = Piece(None, line, None, count * powers_of[0][0])
                factor = factor.subs(letter ** powers_of[0][0], whole)
            yield from self.zeros(factor, sympy.S.Zero, ())

    def _is_a_line(self, part):
        return part.is_polynomial(self.variable) and sympy.degree(part, self.variable) == 1

    def tick(self, value=sympy.S.Zero, times=1):
        self.steps += 1
        self.work += times * decimals.size_written(value)
        if self.steps > limits.MOST_STEPS or self.work > self.most:
            raise Declined("too many steps")

    def is_zero(self, value, taken=False, solves_all=False):
        """Whether a number is 0, or an expression in names is whatever they are. `taken` where the method
        goes on as though it is not, which is noted of names (`Taken`)."""
        found = decide.is_zero(value)
        if found is None:
            raise Declined("a number is not told from 0")
        if taken and not found and value.free_symbols:
            self.taken += (Taken(value, solves_all),)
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
            # b·y = −b is solved by every y where b is 0, as b·y = 0 is.
            if self.is_zero(still, True, self.is_zero(value) or not (value / still).free_symbols):
                raise Declined("a factor that is 0")
            # Nothing solves b·y = 1 where b is 0, and what solves b·y = c there is not told where c may be 0 too.
            is_own = not value.free_symbols and not self.is_zero(value)
            yield from self.zeros(moving, value / still, path + (self.taken[-1:] if is_own and still.free_symbols else ()))
        elif part.is_Pow and part.exp.is_Integer:
            yield from self._power(part.base, int(part.exp), value, path)
        elif part.is_Mul and self.is_zero(value):
            written = rewrites.by_powers_of_e(self, part)
            if written != part:
                # tan u · cot u is 1 wherever it has a value, and sec u · cot u is 2i·y/(y² − 1), y a power of e: never 0.
                terms = sympy.Add.make_args(sympy.fraction(sympy.cancel(written))[0])
                named = [self.reading.pieces.get(letter) for letter in self.reading.unknown(terms[0])]
                if len(terms) == 1 and all(piece is not None and piece.kind is sympy.exp for piece in named):
                    self.dropped_out(terms[0].subs({letter: 1 for letter in self.reading.unknown(terms[0])}))
                    return
            # A product is 0 where a factor is, and what divides is never 0.
            for factor in part.args:
                if not (factor.is_Pow and factor.exp.is_negative):
                    yield from self.zeros(factor, sympy.S.Zero, path)
        else:
            yield from self.quotient(part - value, path)

    def dropped_out(self, rest):
        """The variable has dropped out and `rest` is to be 0: no number solves that where it is not 0."""
        if self.is_zero(rest, True, True):
            raise Declined("every number solves a part")

    def _power(self, base, count, value, path):
        if count < 0:
            # 1 over something is never 0.
            if not self.is_zero(value, True):
                yield from self.zeros(base ** -count, 1 / value, path + (self.taken[-1:] if value.free_symbols else ()))
        elif self.is_zero(value):
            yield from self.zeros(base, sympy.S.Zero, path)
        else:
            for root in self._roots_of(value, count, base):
                if self.is_in_one and self._is_a_line(base) and not self.is_zero(sympy.LC(base, self.variable), True):
                    yield Candidate(powers.solved_for(base, self.variable, root, count), path, is_written=True)
                else:
                    yield from self.zeros(base, root, path)

    def _roots_of(self, value, count, base):
        """The `count` numbers whose power is `value`, which is not 0: as xⁿ = c has them written
        (binomials.py), and of what has a name or an isolated root in it, or is not real and is past
        limits.MOST_PARTED, one root times each root of 1: the principal one, or of an odd index and what
        has a name in it the one the app reads. On the real line those of a `base` that is real there are
        the real ones, where there are names: the first, and less the first of an even index."""
        if self.is_in_one and count > 1 and self._is_a_line(base):
            found = powers.of_a_power(value, count, lambda under, index:
                                      (rows.odd_root if index % 2 else sympy.root)(under, index))
            if found is None:
                raise Declined("a root too long to give")
            self.leaves_out = self.leaves_out or not found.is_whole
            yield from found.roots
            return
        if count > limits.MOST_CANDIDATES:
            raise Declined("too many roots")
        if not value.free_symbols and not value.has(decimals.Isolated) \
                and (sympy.count_ops(value) <= limits.MOST_PARTED or value.is_real):
            letter = sympy.Dummy()
            yield from sympy.polys.polyroots.roots_binomial(sympy.Poly(letter ** count - value, letter))
            return
        is_odd = count > 1 and count % 2 and value.free_symbols
        # SymPy looks for the sign of what it takes a root of: of one with an isolated root in it, for 4 s each time.
        plain = not value.has(decimals.Isolated)
        first = rows.odd_root(value, count) if is_odd else sympy.Pow(value, sympy.Rational(1, count), evaluate=plain)
        real = self.real and value.free_symbols and self.reading.is_real(base)
        yield from (sympy.Mul(sympy.exp(2 * sympy.pi * sympy.I * place / count), first, evaluate=plain)
                    for place in range(count) if not real or 2 * place % count == 0)

    def _through(self, letter, value, path):
        """The candidates at which a piece is `value`: what is inside it is what its row undoes it to."""
        self.tick()
        piece, value = self.reading.pieces[letter], _told(value) if self.is_in_one else value
        if piece.kind is None:
            yield from self._power(piece.inside, piece.index, value, path + (Known(piece, value),))
            return
        is_known = piece.source is not None and (value.free_symbols or piece.source.free_symbols - {self.variable})
        path += (Known(piece, value),) if is_known else ()
        row = piece.row(self.real)
        if rewrites.is_written(self, piece):
            if self.real and not value.free_symbols and self.reading.is_real(piece.inside):
                found = rows.undone_on_the_line(piece.kind, value)
                if found is not None:
                    for inside in found:
                        yield from self.zeros(piece.inside, inside, path)
                    return
            if self.real and value.free_symbols and self.reading.is_real(piece.source):
                # What is real is no value that is not, and so asks of the names that the value is real.
                asked = decide.real_where(value)
                if asked is None:
                    return
                path += () if decide.is_unsaid(asked) else tuple(asked)
            yield from self.zeros(rewrites.as_powers_of_e(self.reading, letter), value, path)
            return
        if row is None:
            if not self.real and rows.record(piece.kind).on_the_line:
                raise NeedsReal()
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
                if piece.kind is sympy.exp and self.reading.is_real(sympy.expand(piece.inside / sympy.I)) \
                        and row.is_turned_to(value) is False:
                    return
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
            self.taken = self.taken[:taken]

    def quotient(self, difference, path):
        """The candidates at which a quotient of polynomials in pieces is 0: those of its upper part."""
        self.tick()
        upper, under = sympy.fraction(sympy.together(difference))
        unknown = self.reading.unknown(upper)
        if not unknown:
            self.dropped_out(upper)
        elif len(unknown) > 1:
            taken = self.taken
            try:
                yield from list(rewrites.rewritten(self, upper, path))
            except Declined:
                written = rewrites.by_powers_of_e(self, difference)
                if written == difference or not self.reading.unknown(under):
                    raise
                # sin u over tan u is cos u wherever it has a value, as their powers of e say.
                self.taken = taken
                yield from self.quotient(sympy.cancel(written), path)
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
        if polynomial.is_zero:
            raise Declined("every number solves a part")
        times, over = polynomial.LC(), ()
        if times.free_symbols and not self.is_in_one:
            # One that is a polynomial of numbers times what has a name in it, which is taken not to be 0, is that one.
            over = [sympy.cancel(each / times) for each in polynomial.all_coeffs()]
            over = () if any(each.free_symbols for each in over) else over
            polynomial = sympy.Poly(over, letter) if over else polynomial
        self.is_zero(times, True, bool(over))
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
        if polynomial.as_expr().free_symbols == {letter} and not all(each.is_Rational for each in times):
            # 2 is a root of x² − (2 + e)·x + 2e: the formula would write it as (2 + e − √((2 + e)² − 8e))/2.
            factors = parameters.factors_of_numbers(polynomial.as_expr(), letter) if degree > 1 else ()
            if len(factors) > 1:
                for factor in factors:
                    yield from self.roots(factor.as_expr(), letter)
                return
        if len(polynomial.terms()) == 2:
            yield from self._roots_of(-times[-1] / times[0], degree, letter)
        elif self.is_in_one and letter == self.variable:
            # Of what is under the one root, as p²c² + m²c⁴ is: those that such a polynomial alone has.
            factors = [factor for factor, _ in sympy.factor_list(polynomial.as_expr(), letter)[1]]
            try:
                found = roots.of_factors(check.Checks(check.Points(check.SEED)), factors, letter)
            except ValueError as error:
                raise Declined("a polynomial that SymPy does not solve, with an absolute value in it") from error
            if found is None:
                raise Declined("a polynomial whose roots are not written")
            self.leaves_out = self.leaves_out or not found.is_whole
            # They are roots whichever cube root one in them is, so with the one the app reads.
            yield from map(constant, found.roots)
        elif degree <= limits.MOST_FORMULA_DEGREE:
            under = sympy.sqrt(times[1] ** 2 - 4 * times[0] * times[2])
            yield from ((-times[1] + sign * under) / (2 * times[0]) for sign in (1, -1))
        elif (shared := int(sympy.igcd(0, 0, *(power for power, in polynomial.monoms())))) > 1 \
                and not (degree <= limits.MOST_DEGREE and all(each.is_Rational for each in times)):
            # One in a power of the letter, as t⁴ − 4it² − 1 is one in t², is solved for that.
            in_power = {(power // shared,): each for (power,), each in polynomial.terms()}
            for root in self.roots(sympy.Poly(in_power, letter).as_expr(), letter):
                yield from self._roots_of(root, shared, letter)
        elif polynomial.as_expr().free_symbols != {letter}:
            raise Declined(PAST)
        elif not all(each.is_real for each in times):
            yield from self._not_real(times, letter)
        else:
            # On the real line a root of a polynomial in the variable itself that is not real is no candidate.
            is_real = self.real and letter == self.variable
            yield from (root for root in self._of_a_polynomial(polynomial, letter)
                        if not (is_real and decide.side(root) == decide.NOT_REAL))

    def _of_a_polynomial(self, polynomial, letter):
        """The roots of a polynomial of real numbers past the degree of the formula, in the variable or in a piece:
        written by the formulas a polynomial typed alone has (roots.py), where each is then exact, and otherwise,
        as where one that is real is written with roots of numbers that are not, isolated."""
        whole = polynomial.as_expr()
        found = roots.written_in_full(whole, letter, self.real)
        if found is None:
            if polynomial.degree() > limits.MOST_DEGREE:
                raise Declined(PAST)
            yield from self._isolated(polynomial, letter)
            return
        self.is_as_found = True
        yield from found

    def _not_real(self, times, letter):
        """The roots of a polynomial whose coefficients are numbers that are not all real: those of it times its
        conjugate, which is the square of its real part and that of its imaginary one, less each that is shown to
        be none of it."""
        if len(times) > limits.MOST_DEGREE + 1 or not all(map(decide.is_short, times)):
            raise Declined(PAST)
        real, imaginary = (sympy.Poly.from_list(part, letter) for part in zip(*(each.as_real_imag() for each in times)))
        for factor in parameters.factors_of_numbers((real ** 2 + imaginary ** 2).as_expr(), letter):
            is_short = factor.degree() <= limits.MOST_FORMULA_DEGREE
            for root in self.roots(factor.as_expr(), letter) if is_short else self._isolated(factor, letter):
                if decide.is_zero(real.as_expr().subs(letter, root) + sympy.I * imaginary.as_expr().subs(letter, root)) \
                        is not False:
                    yield root

    def _isolated(self, polynomial, letter):
        """The roots of a polynomial of real numbers, the real ones first: those of each factor by a formula
        where it is short enough for one, and otherwise as isolate.py tells them apart."""
        found = []
        of_fractions = isolate.polynomial(polynomial.as_expr(), letter)
        for factor in [polynomial] if of_fractions is None else [factor for factor, _ in of_fractions.factor_list()[1]]:
            if factor.degree() <= limits.MOST_FORMULA_DEGREE:
                found += list(self.roots(factor.as_expr(), letter))
                continue
            try:
                found += isolate.held(factor)
            except Failed as failed:
                raise Declined("roots that are not told apart") from failed
        real = [root for root in found if root.is_real]
        yield from real
        yield from (root for root in found if root not in real)
