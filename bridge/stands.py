"""The one place that says what a candidate of solve's method (inner.py) is, and so what the method has
shown of an equation.

A candidate is one of four:

- a root: its rows put it in their ranges, each rewrite on its way that can add keeps it for its own
  reason (rewrites.py), and the equation has a value there;
- no root: the equation has no value there, something divided by or under a logarithm being shown to be
  0, or a rewrite on its way drops it for its reason; over the real numbers, one shown not to be real;
- a wrong row (`WrongRow`, which solve gives as check-failed): the guard contradicts the rows, either way
  round. A root by the rows is to solve the equation. A candidate that a row's range left out is not to,
  which is asked where every other candidate is shown to be no root, as it may be equal to one that is;
- not decided: a cut's side, or a guard that does not tell.

The guard is the equation as typed worked out at the candidate's decimals from the inside (`At`). Each
logarithm, root and inverse on the way is given a number strictly off its cut, by its decimals, or one
on it that is shown to be real, and otherwise nothing is said (`Undecided`). Two workings, to DIGITS, say
whether the sides differ. It is no proof that a candidate is a root, which the rows are: it is what
shows a row to be wrong.

`verdict` says NONE where every solution is among the candidates and none is a root, and ROOT where one
is a root. With other names in the equation it says NONE where the method ends with no candidate at all,
and ROOT where one is a root at a point drawn for the names: the equation of numbers there has a solution.
"""

import sympy

from . import check, decide, inner, limits, rows, sizes, state
from .sentences import Failed

# What the method raised that it was not written for, by the name of each: nothing, unless there is a
# fault to mend. The last twenty are kept.
UNFORESEEN = []

NONE, ROOT = "none", "root"
# The digits of the guard's two workings.
DIGITS = (60, 120)
# The points at which an equation with names is tried for a root.
POINTS = 3
ENTIRE = (sympy.exp, sympy.sin, sympy.cos, sympy.sinh, sympy.cosh)
# The functions that are a quotient, each with what it divides by, of the same number.
DIVIDES = {sympy.tan: sympy.cos, sympy.sec: sympy.cos, sympy.cot: sympy.sin, sympy.csc: sympy.sin,
           sympy.tanh: sympy.cosh}
# The inverses with cuts on the real line outside −1 to 1, and on the imaginary axis outside −i to i.
CUT_PAST_ONE = (sympy.asin, sympy.acos, sympy.atanh)
CUT_PAST_I = (sympy.atan, sympy.asinh)


class WrongRow(Exception):
    """The equation as typed does not bear out what the rows say of a candidate."""


class Undecided(Exception):
    """What the equation comes to at a candidate is not shown."""


class NoValue(Exception):
    """The equation is shown to have no value at a candidate."""


class At:
    """What parts of an equation as typed come to at a candidate, to `digits`."""

    def __init__(self, variable, root, digits):
        self.variable, self.root, self.digits, self._kept = variable, root, digits, {}
        self.tiny = sympy.Float(10) ** -(digits // 2)
        point = decide.near(root, digits)
        if point is None:
            raise Undecided("a candidate with no value")
        self.real = decide.side(root) in (decide.ABOVE, decide.BELOW, decide.ZERO)
        if not self.real and self._is_tiny(point.as_real_imag()[1], point):
            raise Undecided("whether a candidate is real is not shown")
        self.point = sympy.re(point) if self.real else point

    def _is_tiny(self, part, beside=1):
        return bool(abs(part) <= self.tiny * abs(beside))

    def number(self, value, real=False):
        """A number to the digits, real where it is said to be."""
        found = sympy.N(value, self.digits)
        if not found.is_number or found.has(*decide.NO_VALUE):
            raise Undecided("no decimals on the way")
        return sympy.re(found) if real else found

    def exact(self, part):
        """A part at the candidate, exact, where it is short enough to be asked of."""
        with sympy.evaluate(False):
            there = part.xreplace({self.variable: self.root})
        if self.root.has(decide.Isolated) or sympy.count_ops(there) > limits.MOST_OPERATIONS:
            raise Undecided("too long to ask of exactly")
        return inner.constant(there)

    def _is_zero(self, part, found):
        """Whether a part that came to `found` is 0: not where its decimals are told from 0, beside the
        sizes of its terms, and otherwise only where it is shown exactly."""
        if not decide.is_nothing(found, self.digits, self.size(part)):
            return False
        if not decide.is_zero(self.exact(part)):
            raise Undecided("a part is not told from 0")
        return True

    def _off(self, inside, low):
        """Refuses a number that is not shown to be real and is on a cut, the real numbers up to `low`,
        or not told from it."""
        real, imaginary = inside.as_real_imag()
        if self._is_tiny(imaginary, inside) and real <= low + self.tiny * abs(inside):
            raise Undecided("on a cut, and not shown to be real")

    def value(self, part):
        """What a part comes to, and whether that is shown to be real."""
        return self._worked(part)[:2]

    def size(self, part):
        """The sizes of the terms that a part is the sum of, added up, each a product of such sizes."""
        return self._worked(part)[2]

    def _worked(self, part):
        if part not in self._kept:
            self._kept[part] = self._value(part)
        return self._kept[part]

    def _value(self, part):
        if part == self.variable:
            return self.point, self.real, abs(self.point)
        if not part.has(self.variable):
            worth = inner.constant(part)
            terms = [decide.near(term, self.digits) for term in sympy.Add.make_args(worth)]
            if None in terms:
                raise Undecided("a part with no decimals")
            real = worth.is_real is True
            return self.number(sum(terms), real), real, sum(abs(term) for term in terms)
        if part.is_Add or part.is_Mul:
            found = [self._worked(item) for item in part.args]
            real = all(shown for _, shown, _ in found)
            return self.number(part.func(*(value for value, _, _ in found)), real), real, \
                part.func(*(size for _, _, size in found))
        if part.is_Pow:
            value, real = self._power(part)
        elif len(part.args) == 2 and isinstance(part, sympy.log):
            with sympy.evaluate(False):
                quotient = sympy.log(part.args[0]) / sympy.log(part.args[1])
            return self._worked(quotient)
        elif len(part.args) != 1:
            raise Undecided("a part with no decimals")
        else:
            value, real = self._function(type(part), part.args[0], *self.value(part.args[0]))
        return value, real, abs(value)

    def _power(self, part):
        base, real = self.value(part.base)
        exponent = inner.constant(part.exp) if not part.exp.has(self.variable) else None
        if exponent is not None and exponent.is_Integer:
            if exponent < 0 and self._is_zero(part.base, base):
                raise NoValue()
            return self.number(base ** int(exponent), real), real
        if exponent is not None and exponent.is_Rational:
            if self._is_zero(part.base, base):
                if exponent < 0:
                    raise NoValue()
                return sympy.S.Zero, True
            if real and base < 0 and exponent.q % 2:
                # The real root, as build.py makes it.
                return self.number((-((-base) ** sympy.Rational(1, exponent.q))) ** exponent.p, True), True
            if not real:
                self._off(base, 0)
            return self.number(base ** exponent, real and base > 0), bool(real and base > 0)
        power, shown = self.value(part.exp)
        if self._is_zero(part.base, base):
            raise Undecided("0 to a power")
        if not real:
            self._off(base, 0)
        real = bool(real and base > 0 and shown)
        return self.number(sympy.exp(power * sympy.log(base)), real), real

    def _function(self, kind, typed, inside, real):
        if kind in ENTIRE:
            return self.number(kind(inside), real), real
        if kind is sympy.Abs:
            return self.number(abs(inside), True), True
        if kind in DIVIDES:
            if self._is_tiny(self.number(DIVIDES[kind](inside))):
                raise Undecided("a function at what is not told from where it has no value")
            return self.number(kind(inside), real), real
        if kind is sympy.log:
            if self._is_zero(typed, inside):
                raise NoValue()
            if not real:
                self._off(inside, 0)
            return self.number(sympy.log(inside), real and inside > 0), bool(real and inside > 0)
        if kind in CUT_PAST_ONE or kind is sympy.acosh:
            return self._past_one(kind, typed, inside, real)
        if kind in CUT_PAST_I:
            parts = inside.as_real_imag()
            if not real and self._is_tiny(parts[0], inside) and abs(parts[1]) >= 1 - self.tiny:
                raise Undecided("on a cut, and not shown to be imaginary")
            return self.number(kind(inside), real), real
        raise Undecided("a function with no decimals")


    def _past_one(self, kind, typed, inside, real):
        """An inverse whose cut is the real numbers past 1, either way, or for cosh⁻¹ those below 1."""
        at, off = inside.as_real_imag()
        upper = kind is sympy.acosh
        for end in ((1,) if upper else (1, -1)):
            if self._is_tiny(at - end) and self._is_tiny(off):
                # At the end of a cut the function has the value it has there, or none.
                if not decide.is_zero(self.exact(typed) - end):
                    raise Undecided("not told from the end of a cut")
                found = kind(sympy.Integer(end))
                if found.has(*decide.NO_VALUE):
                    raise NoValue()
                return self.number(found, True), True
        if not real and self._is_tiny(off, inside) and (at <= 1 if upper else abs(at) >= 1):
            raise Undecided("on a cut, and not shown to be real")
        within = bool(real and (inside > 1 if upper else abs(inside) < 1))
        return self.number(kind(inside), within), within


def comes_to_zero(equation, variable, root, first=None):
    """Whether the sides of an equation as typed are equal at a candidate: True where neither of two
    workings tells their difference from 0, beside the sizes of their terms, False where both do."""
    found = []
    for digits in DIGITS:
        at = first if first is not None and first.digits == digits else At(variable, root, digits)
        difference = at.number(at.value(equation.lhs)[0] - at.value(equation.rhs)[0])
        found.append(decide.is_nothing(difference, digits, at.size(equation.lhs) + at.size(equation.rhs)))
    if found[0] != found[1]:
        raise Undecided("two workings do not tell what a candidate leaves from 0")
    return found[0]


def is_root(equation, variable, candidate, real):
    """Whether a candidate that is a number is a root of an equation as typed: True, False where it is
    shown to be none, and None where it is not decided."""
    root = candidate.value
    if root.has(*decide.NO_VALUE):
        return False
    try:
        if real:
            side = decide.side(root)
            if side is None or side == decide.NOT_REAL:
                return None if side is None else False
        at = At(variable, root, DIGITS[0])
        at.value(equation.lhs), at.value(equation.rhs)
        kept = [step.keeps(at) for step in candidate.path if step != inner.LEFT_OUT]
        if False in kept or None in kept:
            return False if False in kept else None
        solves = comes_to_zero(equation, variable, root, at)
    except NoValue:
        return False
    except Undecided:
        return None
    if not solves:
        raise WrongRow("a candidate that is a root by the rows does not solve the equation")
    return True


def _of_numbers(equation, variable, real):
    """What the method shows of an equation of numbers, over the real numbers where `real`: ROOT, NONE,
    or None; and NeedsReal where it is to be asked over the real numbers."""
    method, left_out, decided = inner.Method(variable, real), [], True
    for count, candidate in enumerate(method.solutions(equation)):
        if count >= limits.MOST_CANDIDATES:
            raise rows.Declined("too many candidates")
        if inner.LEFT_OUT in candidate.path:
            left_out.append(candidate)
            continue
        found = is_root(equation, variable, candidate, real)
        if found:
            return ROOT
        decided = decided and found is not None
    for candidate in left_out if decided else ():
        try:
            if comes_to_zero(equation, variable, candidate.value) and not (
                    real and decide.side(candidate.value) == decide.NOT_REAL):
                raise WrongRow("a candidate that a row's range left out solves the equation")
        except (Undecided, NoValue):
            continue
    return NONE if decided else None


def _of_names(equation, variable, real, names):
    """The same of an equation with other names in it."""
    method = inner.Method(variable, real)
    try:
        if next(method.solutions(equation), None) is None:
            return NONE
    except rows.Declined:
        pass
    points = check.Points(check.SEED)
    for _ in range(POINTS):
        with sympy.evaluate(False):
            there = equation.xreplace({name: points.draw() for name in names})
        try:
            if _of_numbers(there, variable, real) == ROOT:
                return ROOT
        except rows.Declined:
            continue
    return None


def verdict(equation, variable, over_reals):
    """What the method shows of an equation as typed: (ROOT, _) where a number solves it, (NONE, real)
    where none does, over the real numbers where `real`, and (None, _) where it shows neither. It is
    asked over the complex numbers first, unless `over_reals`, and over the real numbers where a row has
    no end over the complex ones. WrongRow where a row is shown to be wrong, and nothing else is raised
    but what is no Exception, as a cancel is: what the method was not written for is a decline too, and
    is counted apart (UNFORESEEN), as it is a fault to mend."""
    names = sorted(equation.free_symbols - {variable}, key=lambda name: name.name)
    decide.forget()
    try:
        for real in ((True,) if over_reals else (False, True)):
            try:
                if names:
                    return _of_names(equation, variable, real, names), real
                return _of_numbers(equation, variable, real), real
            except rows.NeedsReal:
                continue
            except (rows.Declined, sizes.TooLarge, Failed):
                break
            except WrongRow:
                raise
            except Exception as error:  # noqa: BLE001 - what the method cannot do is a decline, and is counted
                # SymPy raised partway, and may have left its state half done.
                state.restore()
                UNFORESEEN.append(type(error).__name__)
                del UNFORESEEN[:-20]
                break
        return None, over_reals
    finally:
        decide.forget()

