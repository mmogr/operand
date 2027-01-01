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
on it that is shown to be real, and otherwise nothing is said (`Undecided`). Two workings say whether
the sides differ, and what is told from 0 in one is decide.py's to say. It is no proof that a candidate
is a root, which the rows are: it is what shows a row to be wrong.

`verdict` says NONE where every solution is among the candidates and none is a root, and ROOT where one
is a root. With other names in the equation it says NONE where each candidate, if there is any, is none
whatever they are, and ROOT where one is a root at a point drawn for the names: the equation of numbers there
has a solution. It says NONE too where the sides are shown never to be equal by the sign of what they differ
by, at any number or at a real one (`_by_sign`).
`solutions` gives every solution, and of an equation with other names what they ask of the names too
(`_with_names`), which `asked_of` gives of the solutions that a route of solve's found.
"""

import sympy

from . import check, coding, decide, decimals, inner, limits, parameters, powers, roots, rows, shared, sizes, state, write
from .sentences import Failed

# What the method raised that it was not written for, by the name of each: nothing, unless there is a
# fault to mend. The last twenty are kept.
UNFORESEEN = []

# How far out the points of each round are, as a power of two.
FARTHER = (0, 1, 2, -1, 3, 0, -2, 4, 1, 5, -3, 2, 7, 0, -5, 9, 1, 3, 12, 2, 6, 21, 27)
# How far beside the end of a bound a point is, for a statement that is met at none of them.
BESIDE = sympy.Rational(1, 10**9)

# Where a power to a fraction is cut, which is where the logarithm is: the real numbers up to 0.
BELOW_0 = rows.RECORDS[sympy.log].cut

NONE, ROOT = "none", "root"
# The fewest digits told of what a part is off a number, for it to be worked with where it is not that number.
FEWEST = 8
LONG = "a sinh, cosh or tanh of what is not shown to be real, and is too long for SymPy to build"


class WrongRow(Exception):
    """The equation as typed does not bear out what the rows say of a candidate."""


class Nowhere(rows.Declined):
    """A solution the method has of an equation with names is seen to be one at none of the values tried. They are
    not given, and a route is not asked for them."""


class Undecided(Exception):
    """What the equation comes to at a candidate is not shown."""


class TooFew(Undecided):
    """More digits than were worked with are wanted at a candidate."""


class NoValue(Exception):
    """The equation is shown to have no value at a candidate."""


class At:
    """What parts of an equation as typed come to at a candidate, to `digits`."""
    is_principal = False

    def __init__(self, variable, root, digits):
        self.variable, self.root, self.digits, self._kept = variable, root, digits, {}
        point = decide.near(root, digits)
        if point is None:
            raise Undecided("a candidate with no value")
        self.real = decide.side(root) in (decide.ABOVE, decide.BELOW, decide.ZERO)
        if not self.real and self._is_tiny(point.as_real_imag()[1], point):
            raise Undecided("whether a candidate is real is not shown")
        self.point = sympy.re(point) if self.real else point

    def _is_tiny(self, part, beside=sympy.S.One):
        return decide.is_nothing(part, self.digits, beside)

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
        if self.root.has(decimals.Isolated) or sympy.count_ops(there) > limits.MOST_OPERATIONS:
            raise Undecided("too long to ask of exactly")
        return inner.constant(there)

    def _is_zero(self, part, found):
        """Whether a part that came to `found` is 0: not where its decimals are told from 0, beside the
        sizes of its terms, and otherwise only where it is shown exactly."""
        return self._is_tiny(found, self.size(part)) and self._is(part, sympy.S.Zero, found, self.size(part))

    def _is(self, part, number, off, beside):
        """Whether a part is a number, where its decimals, `off` it by so much, are not told from those of it: as
        1/10⁴⁰ is shown not to be 0, though it is near it beside 1. It is refused where that is not shown, and
        where it is not that number and too few digits are left to go on with."""
        found = decide.is_zero(self.exact(part) - number)
        if found is None:
            raise Undecided("a part is not told from a number it is near")
        if not found and decide.size(off) <= sympy.Float(10) ** (FEWEST - self.digits) * decide.size(beside):
            raise TooFew("a part is not a number it is near, and has too few digits to go on with")
        return found

    def _beside(self, _, __):
        """What a part less an end of its cut is told from 0 beside, for the part to be at that end."""
        return sympy.S.One

    def _is_along(self, part, axis):
        """Whether a part is shown to be on the real axis (0) or the imaginary one (1)."""
        return decide.is_zero((sympy.re if axis else sympy.im)(self.exact(part))) is True

    def _is_on(self, part, inside, cut):
        """Whether a part that came to `inside`, and is not known to be real, is on a cut. One not told from it that is
        not shown to be on it is refused."""
        if not decide.is_on(inside, self.digits, *cut):
            return False
        if not self._is_along(part, cut[0]):
            raise Undecided("on a cut, and not shown to be off it")
        return True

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
            return self.point, self.real, decide.size(self.point)
        if not part.has(self.variable):
            worth = inner.constant(part)
            terms = [decide.near(term, self.digits) for term in sympy.Add.make_args(worth)]
            if None in terms:
                raise Undecided("a part with no decimals")
            real = worth.is_real is True
            return self.number(sum(terms), real), real, sum(abs(term) for term in terms)
        return self._made(part)

    def _made(self, part):
        """The same of a part with something in it that is not known until it is worked out."""
        if part.is_Add or part.is_Mul:
            found = [self._worked(item) for item in part.args]
            real = all(shown for _, shown, _ in found)
            size = sum(size for _, _, size in found) if part.is_Add else self._of_a_product(found)
            return self.number(part.func(*(value for value, _, _ in found)), real), real, size
        if part.is_Pow:
            value, real = self._power(part)
            return value, real, self._spread(value, part.base, self.value(part.exp)[0])
        if len(part.args) == 2 and isinstance(part, sympy.log):
            with sympy.evaluate(False):
                quotient = sympy.log(part.args[0]) / sympy.log(part.args[1])
            return self._worked(quotient)
        if len(part.args) != 1:
            raise Undecided("a part with no decimals")
        value, real = self._function(type(part), part.args[0], *self.value(part.args[0]))
        # As far off it as what it is of may be is counted in: |u| and tanh u are no further from 0 than u is.
        step = sympy.Float(10, self.digits) ** -(self.digits // 2)
        beside = self.number(part.func(self.value(part.args[0])[0] + step * self.size(part.args[0])))
        return value, real, decide.size(value) + decide.size(self.number(beside - value)) / step

    @staticmethod
    def _of_a_product(found):
        """The size of a product: that of each factor times what the others came to, and not times their sizes, as
        three of cosh⁻¹ x at −1, each far off it for what x is off −1, would be too far off to be told from 0."""
        sizes, before = [], sympy.S.One
        after = [sympy.S.One]
        for value, _, _ in reversed(found[1:]):
            after.append(after[-1] * decide.size(value))
        for (value, _, size), others in zip(found, reversed(after)):
            sizes.append(before * size * others)
            before *= decide.size(value)
        return sum(sizes)

    def _spread(self, found, base, exponent):
        """The size of a power: as far off it as what is raised may be is counted in, as that of a function
        is, or ln 1 and (ln 1)⁵ would be told from 0 by the rounding of what they are of."""
        under, _, size = self._worked(base)
        return decide.size(found) * (1 + abs(exponent) * size / decide.size(under)) if under != 0 else size ** sympy.re(exponent)

    def _power(self, part):
        base, real = self.value(part.base)
        exponent = inner.constant(part.exp) if not part.exp.free_symbols else None
        if exponent is not None and exponent.is_Integer:
            if exponent < 0 and self._is_zero(part.base, base):
                raise NoValue()
            return self.number(base ** int(exponent), real), real
        if exponent is not None and exponent.is_Rational:
            if self._is_zero(part.base, base):
                if exponent < 0:
                    raise NoValue()
                return sympy.S.Zero, True
            if not real and self._is_on(part.base, base, BELOW_0):
                base, real = sympy.re(base), True
            if real and base < 0 and exponent.q % 2 and not self.is_principal:
                # The real root, as build.py makes it.
                return self.number((-((-base) ** sympy.Rational(1, exponent.q))) ** exponent.p, True), True
            return self.number(base ** exponent, real and base > 0), bool(real and base > 0)
        power, shown = self.value(part.exp)
        if self._is_zero(part.base, base):
            raise Undecided("0 to a power")
        if not real and self._is_on(part.base, base, BELOW_0):
            base, real = sympy.re(base), True
        real = bool(real and base > 0 and shown)
        return self.number(sympy.exp(power * sympy.log(base)), real), real

    def _function(self, kind, typed, inside, real):
        """A function of a number, by its record: one with a cut as `_cut` says, and any other where what
        it divides by is told from 0."""
        record = rows.RECORDS.get(kind)
        if record is None:
            raise Undecided("a function with no decimals")
        if record.cut is not None:
            return self._cut(kind, record, typed, inside, real)
        if record.divides is not None and self._is_tiny(self.number(record.divides(inside))):
            raise Undecided("a function at what is not told from where it has no value")
        shown = record.real == rows.ALWAYS or bool(real and record.real)
        return self.number(kind(inside), shown), shown

    def _cut(self, kind, record, typed, inside, real):
        """A function with a cut along an axis, outside two numbers on it. At one of those that the
        number is shown to be, it has the value it has there, or none. On the cut it is given a number
        only where that is shown to be on the axis."""
        axis, low, high = record.cut
        along, across = inside.as_real_imag()[::-1 if axis else 1]
        for end in (low, high):
            if end.is_finite and all(self._is_tiny(part, self._beside(typed, end)) for part in (along - end, across)):
                there = end * sympy.I if axis else end
                if not self._is(typed, there, along - end, self._beside(typed, end)):
                    continue
                found = kind(there)
                if found.has(*decide.NO_VALUE):
                    raise NoValue()
                return self.number(found, not axis), not axis
        if (axis or not real) and self._is_on(typed, inside, record.cut):
            return self.number(kind(sympy.I * along if axis else along)), False
        shown = bool(real and (record.real if axis else low < inside < high))
        return self.number(kind(inside), shown), shown


class AtPoint(At):
    """What parts of an equation with names come to at a point drawn for them (`at`, a number for each).
    Nothing is worked with but decimals of `digits`, from the first step, and what is not told from 0, from
    a real number or from an end of a cut is that. SymPy, given a solution there as an exact number, looks
    for its sign, and took over 20 s for one of (tanh(−3/x))⁵ + b = −1. A power to a fraction is read as the
    app reads it, or as the method's own working has it where `is_principal` (rows.OddRoot)."""

    def __init__(self, digits, at, is_principal=False):
        self.digits, self.is_principal, self.count = digits, is_principal, 0
        self._kept = {name: (near, True, abs(near)) for name, near in zip(at, (sympy.N(at[name], digits) for name in at))}

    def put(self, variable, root):
        """Has the variable be a solution, which is worked out from the inside as the equation is. What has the names
        alone in it is kept from the one before."""
        self._kept = {part: worked for part, worked in self._kept.items() if not part.has(variable)}
        try:
            self._kept[variable] = self._worked(root)
        except NoValue as none:
            raise Undecided("a candidate with no value") from none

    def _is(self, *_):
        return True

    def _is_along(self, *_):
        return False

    def _beside(self, typed, end):
        return self.size(typed) + abs(end)

    def _value(self, part):
        self.count += 1
        if part.is_Atom or isinstance(part, decimals.Isolated):
            found = decide.near(part, self.digits)
            return found, found.is_real, abs(found)
        if isinstance(part, rows.OddRoot):
            (under, real), index = self.value(part.args[0]), part.args[1]
            sign = -1 if real and under < 0 else 1
            found = self.number(sign * (sign * under) ** (1 / index), real)
            return found, real, self._spread(found, part.args[0], 1 / index)
        raised = [part.exp] if part.is_Pow and part.exp.free_symbols else \
            part.args if part.is_Function and not rows.is_ranged(type(part)) else []
        if any(abs(self.value(inside)[0]) > limits.MOST_EXPONENT for inside in raised):
            raise Undecided("e to a power too large to work out")
        found, real, size = self._made(part)
        if self._is_tiny(found, size):
            return sympy.S.Zero, True, size
        if not real and self._is_tiny(found.as_real_imag()[1], size):
            found, real = sympy.re(found), True
        return found, real, size

    def _function(self, kind, typed, inside, real):
        if kind in rows.RECORDS:
            return super()._function(kind, typed, inside, real)
        return self.number(kind(inside)), False


def at_point(part, at, is_principal=False):
    """What an expression in names comes to at a point drawn for them, in decimals, and its size
    (`At.size`), or None where it is not shown to have a value there."""
    try:
        found = AtPoint(decide.WORKINGS[0], at, is_principal)
        return found.value(part)[0], found.size(part)
    except (Undecided, NoValue):
        return None


def comes_to_zero(equation, variable, root, first=None, workings=None, is_quick=False, counts=decide.WORKINGS):
    """Whether the sides of an equation as typed are equal at a candidate: True where neither of two
    workings, of `counts` digits, tells their difference from 0, beside the sizes of their terms, False where both do. `workings`
    are the workings at a point drawn for the names of the equation and of the candidate, where they have any, and there
    the equation has no value only by both workings: 1/2 + e^(−77) is told from 1/2 by the second alone. Where
    `is_quick` the first says False by itself."""
    found = []
    for place, digits in enumerate(counts):
        if workings is not None:
            at = workings[place]
            at.put(variable, root)
        else:
            at = first if first is not None and first.digits == digits else At(variable, root, digits)
        try:
            difference = at.number(at.value(equation.lhs)[0] - at.value(equation.rhs)[0])
            found.append(decide.is_nothing(difference, digits, at.size(equation.lhs) + at.size(equation.rhs)))
        except NoValue:
            if workings is None or found == [None]:
                raise
            found.append(None)
        if is_quick and found == [False]:
            return False
    if found[0] != found[1]:
        raise Undecided("two workings do not tell what a candidate leaves from 0")
    return found[0]


def is_root(equation, variable, candidate, real, counts=decide.WORKINGS):
    """Whether a candidate that is a number is a root of an equation as typed: True, False where it is
    shown to be none, and None where it is not decided. It is asked again with four times the digits of `counts` where
    they are too few, once."""
    root = candidate.value
    if root.has(*decide.NO_VALUE):
        return False
    try:
        if real:
            side = decide.side(root)
            if side is None or side == decide.NOT_REAL:
                return None if side is None else False
        at = At(variable, root, counts[0])
        at.value(equation.lhs), at.value(equation.rhs)
        kept = [step.keeps(at) for step in candidate.path if step != inner.LEFT_OUT]
        if False in kept or None in kept:
            return False if False in kept else None
        solves = comes_to_zero(equation, variable, root, at, counts=counts)
    except NoValue:
        return False
    except TooFew:
        return is_root(equation, variable, candidate, real, tuple(4 * count for count in counts)) \
            if counts == decide.WORKINGS else None
    except Undecided:
        return None
    if not solves:
        raise WrongRow("a candidate that is a root by the rows does not solve the equation")
    return True


def _of_numbers(equation, variable, real, every=None):
    """The roots the method shows of an equation of numbers, over the real numbers where `real`: the
    first it comes to, or each of them where `every` is the method to ask for them, and so none where it shows
    that there is none. None where a candidate is not decided and no root is given; NeedsReal where it is to be
    asked over the real numbers."""
    # Whether there is a root at all is asked with no bound on the numbers: "no solution" is said on a decline.
    method = every or inner.Method(variable, real, sympy.oo)
    left_out, kept, decided = [], [], True
    for count, candidate in enumerate(method.solutions(equation)):
        if count >= limits.MOST_CANDIDATES:
            raise rows.Declined("too many candidates")
        if inner.LEFT_OUT in candidate.path:
            left_out.append(candidate)
            continue
        found = is_root(equation, variable, candidate, real)
        if found:
            kept.append(candidate.value)
            if not every:
                return kept
        decided = decided and found is not None
    if not decided:
        return None
    for candidate in left_out:
        try:
            if comes_to_zero(equation, variable, candidate.value) and not any(
                    _is_near(_decimals(candidate.value), _decimals(root)) for root in kept) and not (
                    real and decide.side(candidate.value) == decide.NOT_REAL):
                raise WrongRow("a candidate that a row's range left out solves the equation")
        except (Undecided, NoValue):
            continue
    return kept


def _decimals(root):
    """The real part, the imaginary part and the size of a number, by its decimals."""
    found = decide.near(root)
    return (*found.as_real_imag(), abs(found))


def _is_near(one, other):
    """Whether two numbers are not told apart by their decimals, as `_decimals` gives those."""
    return all(decide.is_small(one[part] - other[part], other[2]) for part in (0, 1))


def _each_once(found):
    """Roots less each that is another of them: one not told from another by its decimals is to be
    shown to be the same number, or the method declines."""
    kept = []
    for root in found:
        at = _decimals(root)
        same = [decide.is_zero(root - other) for other, there in kept if _is_near(at, there)]
        if None in same:
            raise rows.Declined("two solutions that are not told apart")
        if True not in same:
            kept.append((root, at))
    return [root for root, _ in kept]


def plain(root):
    """A root written the shortest of a few ways that are shown to be the same number."""
    best = root
    for other in (sympy.expand_log(root, factor=True), sympy.expand(root), sympy.radsimp(root)):
        if sympy.count_ops(other) < sympy.count_ops(best) and decide.is_zero(other - root):
            best = other
    return best


def _plainly(found, is_as_found=False):
    """The roots each written plainly, where every one is then short enough to be given exactly. Where one
    is not, each is given as a decimal (roots.shown), and only one that may be a fraction, which is given
    as that, is written: of the 54 s of ln(x³ + 1)⁵ = 2 SymPy took 41 to shorten roots given as decimals.
    Each is left `is_as_found` where one comes of a formula past the second degree: that another writing of
    (∛(3x − 9))³·(−2/7) − √2·∛(3x − 9)/2 = 8's one solution is the same number was asked for over 10 s, and not shown."""
    written = {}
    for root in sorted(found, key=sympy.count_ops, reverse=True):
        written[root] = root if is_as_found or _is_long(root) else plain(root)
        if not roots.exact(written[root]):
            return [written.get(root) or (
                plain(root) if _may_be_a_fraction(root) and not _is_long(root) else root) for root in found]
    return [written[root] for root in found]


def _is_long(root):
    """Whether a root is not written another way: no way is shown to be the same number (decide.py)."""
    return root.has(decimals.Isolated) or sympy.count_ops(root) > limits.MOST_OPERATIONS


def _may_be_a_fraction(root):
    """Whether the decimals of each part of a root are those of a fraction with at most three digits below. One
    near 0 is where it is not told from it: 4.47/10²⁶ is none, and that it is another writing was asked for 20 s."""
    found = decide.near(root)
    if decide.is_small(found):
        return not decimals.is_told_from_0(root)
    return all(decide.is_small(part - sympy.Rational(part).limit_denominator(999), part) for part in found.as_real_imag())


def _drawn(names, rounds=1):
    """Each point drawn for the names: decide.POINTS of them from −2 to 2, and in each round after the first
    as many that are farther out by two to a power, or nearer in, each name by a power of its own."""
    points = check.Points(check.SEED)
    return [{name: points.draw() * sympy.Integer(2) ** FARTHER[place * order % len(FARTHER)]
             for order, name in enumerate(names, 1)} for place in range(rounds) for _ in range(decide.POINTS)]


def _of_names(equation, variable, real, names):
    """The same of an equation with other names in it: NONE where each candidate is shown to be none whatever
    they are, as 0 is of ln(ax) = ln(2ax), which has no value there. It is not where every number solves the
    equation at some of them, as at b = 0 in |2x| − 2|x| = b, but for a name typed as a factor, as in a·eˣ = 0."""
    method = inner.Method(variable, real, sympy.oo)
    try:
        if all(inner.LEFT_OUT not in candidate.path and _asked_on_the_way(
                equation, variable, real, candidate, [], candidate.value, ()) is None
               for candidate in method.solutions(equation)) and not method.reading.asks \
                and not any(one.solves_all and _not_0(one.value, needs_of(equation)) for one in method.taken):
            return NONE
    except rows.Declined:
        pass
    for at in _drawn(names):
        with sympy.evaluate(False):
            there = equation.xreplace(at)
        try:
            if _of_numbers(there, variable, real):
                return ROOT
        except rows.Declined:
            continue
    return None


def _written(root, is_in_one=False):
    """A root with names in it, written the shorter way where that is the same number whatever the names
    are: with what its terms share taken out, as √(4a² + 4)/2 is √(a² + 1), and with the logarithms of
    numbers made one, as ln 3 − ln 2 is ln(3/2). A logarithm of a root is left as it is, as ln ∛a is a
    third of ln a only where a is not below 0. Of an equation with its variable in one root it is factored
    too, as a((a² − b²)²/(a + b)² − 1) is a(a − b − 1)(a − b + 1). One that is not worked on (`_is_short`) is not written
    another way, and what is written is what is held to the equation (`_held`)."""
    # With the root of a sum in it, SymPy took 19 s to factor one of 17 operations, and it has e^(10¹²·a) as a power of eᵃ.
    is_factored = is_in_one and not root.has(sympy.exp) and not any(
        part.base.is_Add and not part.exp.is_Integer for part in root.atoms(sympy.Pow))
    ways = sympy.factor_terms, sympy.logcombine, *((sympy.factor,) if is_factored else ())
    for way in ways if decide.is_short(root) else ():
        other = way(root)
        root = other if sympy.count_ops(other) < sympy.count_ops(root) + (way == sympy.factor) else root
    times, terms = root.as_coeff_Mul()
    # −a − √b, and not −(a + √b).
    return sympy.Add(*(-term for term in terms.args)) if is_in_one and times == -1 and terms.is_Add else root


def needs_of(root, theirs=None, at=None):
    """What is 0 only where a root, as it is written, has no value: what it divides by (parameters.py),
    and the upper part of what a logarithm in it is of. Where another writing is given to the reader, whose own
    are `theirs`, by what each root of it is `at` a point, only what is 0 where that root has none too:
    k/(m/v − 1) has none where v is 0, and k·v/(m − v) is 0."""
    try:
        needs = parameters.divisors(root) + [part.args[0].as_numer_denom()[0] for part in root.atoms(sympy.log)]
    except ZeroDivisionError as error:
        # SymPy's own, of an equation that divides by 0 as it was typed.
        raise rows.Declined(inner.BY_ZERO) from error
    if theirs is None:
        return tuple(needs)
    there = at_point(root, at, True)
    same = [own for one, own in theirs if there and one and decide.is_small(there[0] - one[0], one[0])]
    return tuple(need for need in needs if all(is_none_at(own, need) for own in same or [own for _, own in theirs]))


def is_none_at(needs, part):
    """Whether one of `needs` is 0 wherever `part` is, which is shown where each factor of its upper part
    that has a name in it divides one. Only what is short is factored or divided (`_is_short`), and what is a
    factor of one as it stands is neither: SymPy does not divide by a power to a name, as (1 + r)ᵗ."""
    those = {factor for need in needs for factor in sympy.Mul.make_args(need)}
    if all(factor in those for factor in sympy.Mul.make_args(part) if factor.free_symbols):
        return True
    needs = [need for need in dict.fromkeys(needs) if need.free_symbols and decide.is_short(need)]
    if not decide.is_short(part):
        return False
    # e^1024t and e^512t are powers of one eᵗ to SymPy, which factors by the degree in that: each is a name here,
    # but for one that is 1 over another.
    named = {}
    for power in sorted((power for each in (part, *needs) for power in each.atoms(sympy.exp)), key=str):
        named[power] = 1 / named[1 / power] if 1 / power in named else named.get(power, sympy.Dummy())
    numbers = {name for power, name in named.items() if not power.free_symbols}
    part, needs = part.xreplace(named), [sympy.fraction(sympy.together(need.xreplace(named)))[0] for need in needs]
    try:
        factors = shared.factor_list(sympy.fraction(sympy.together(part))[0])[1]
        return all(any(factor.free_symbols <= need.free_symbols and sympy.rem(need, factor) == 0 for need in needs)
                   for factor, _ in factors if factor.free_symbols - numbers)
    except sympy.polys.polyerrors.BasePolynomialError:
        return False


def _as_undone(part):
    """A function of what undoes it, as ln(e^w) is: w, where that is in the function's range."""
    row, inside = rows.RECORDS[type(part)].row, part.args[0]
    if isinstance(inside, row.back):
        return inside.args[0] if row.fits(inside.args[0]) is True else part
    for way in (sympy.expand, sympy.cancel) if decide.is_short(inside) else ():
        plain = part.func(way(inside))
        if plain != part and (way is sympy.expand or isinstance(plain.args[0], row.back)):
            return plain.replace(lambda part: rows.is_ranged(type(part)), _as_undone)
    return part


def _asked_as_typed(equation, variable, root, known):
    """What the equation as typed asks of the names to have a value at a root, or None where it is shown to
    have none whatever they are: that what it divides by there is not 0, and that what a function is of is no
    end of its cut at which it has no value, as ln 0 has none. A statement is left out where it is shown. What is
    `known` of the pieces is put in for them, as sin⁻¹x is a at sin a, where that is the root."""
    asked, is_built = [], decide.is_short(root) and sympy.count_ops(root) <= limits.MOST_BUILT
    for part in sympy.preorder_traversal(equation):
        known_of = rows.record(type(part))
        wanted = known_of.off_its_ends(part.args[0]) if known_of.cut else []
        if known_of.divides and not part.has(variable):
            # tan a has no value where cos a is 0. Of the variable, a root says it: tan⁻¹ of a number is no such place.
            wanted = [known_of.divides(part.args[0])]
        if part.is_Pow:
            with sympy.evaluate(True):
                power = part.exp.doit()
            # The record is of a number, and a power with a name in it is taken to be below 0 where it is written so.
            wanted = [part.base] * bool(power.as_coeff_Mul()[0].is_negative) if power.free_symbols \
                else rows.of_power(power).without_a_value(part.base)
        for typed in wanted:
            inside = typed
            for mark in known:
                inside = mark.put_in(inside, variable)
            inside = typed if inside.has(variable) else inside
            # SymPy works on a function of a long root as it builds it, so of one it is built as it stands.
            with sympy.evaluate(is_built):
                there = inside.xreplace({variable: root})
            # (∛u)³ is u, of which more may be shown, and of 1/∛u less is as (∛u)²/u.
            made = [inner.constant(there), rows.reduced(inner.constant(there))] if is_built else [there]
            if is_built:
                made = [form.replace(lambda part: rows.is_ranged(type(part)), _as_undone) for form in made]
                made[1] = rows.reduced(made[1])
            there = made[0]
            if decide.is_long_to_build(there):
                raise rows.Declined(LONG)
            if part.is_Function and known_of.row and any(
                    isinstance(way * (there - inside + part.args[0]), known_of.row.back) for way in (1, -1)):
                # No number has what undoes a function be where that has no value: eʷ is never 0, nor tanh w 1.
                continue
            if decide.is_zero(there):
                if not typed.has(variable) or decide.is_zero(inner.constant(typed)):
                    raise rows.Declined(inner.BY_ZERO)
                return None
            # What cancels does so multiplied out.
            forms = *made, sympy.expand(made[-1]) if decide.is_short(made[-1]) else there
            asked += min((_not_0(form) for form in dict.fromkeys(forms)),
                         key=lambda those: sum(1 + sympy.count_ops(one.value) for one in those))
    return asked


def _not_0(part, *needs):
    """What is asked of the names for a part not to be 0, but where one of each of `needs`, those of each root that
    is given, is 0 wherever it is: b in (x + c)⁴ = (x + c)²/b is asked not to be 0, as −c has a value there, which is
    no solution, and √(1/b) − c has none."""
    def is_none(value):
        return bool(needs) and all(is_none_at(each, value) for each in needs)
    asked = [] if is_none(part) else decide.asks(part, decide.NE)
    if asked is None:
        raise rows.Declined("a part that is 0 whatever the names are")
    return [one for one in asked if not is_none(one.value - one.bound)]


def _asked_on_the_way(equation, variable, real, candidate, always, root, needs):
    """What a candidate asks of the names in all: what its rows ask, what the equation asks to be
    read (`always`), what it asks as typed, what each rewrite on its way that can add asks, and on the real
    line that it is real; or None where it is shown to be none whatever they are. What it asks as typed is left out
    where one of `needs` is 0 wherever it fails, as the root has no value there, and is given beside it in full."""
    known = {*candidate.asks, *always}
    marks = [step for step in candidate.path if isinstance(step, inner.Known)]
    typed = _asked_as_typed(equation, variable, root, marks)
    asked = [candidate.asks, always, typed and [one for one in typed if not is_none_at(needs, one.value - one.bound)]]
    for step in candidate.path:
        if hasattr(step, "asks"):
            asked.append(step.asks(lambda part: inner.constant(part.xreplace({variable: root}))))
        elif hasattr(step, "keeps"):
            asked.append([decide.Asked(root, decide.UNSAID)])
    asked = decide.both(*asked, decide.real_where(root, known=known) if real else [])
    asked = asked and decide.settled(asked)
    if asked is None or decide.is_never(asked) or any(
            is_none_at(needs, one.value - one.bound) for one in _pinned(asked)):
        return None
    return asked, typed


def _of_either(ways):
    """What a solution found in several ways asks: what one of them does, which is what the one asks that every
    other shows to hold. Nothing where two of them are both sides of a bound, as √x is a, or is −a, wherever a is;
    and otherwise what nothing writes."""
    for way in ways:
        if all(decide.is_shown(way, other) for other in ways):
            return way
    if any(decide.is_one_shown(way, other) for way in ways for other in ways):
        return []
    return [decide.Asked(sympy.Tuple(*(one.value for way in ways for one in way)), decide.UNSAID)]


def _closed(asked):
    """What each solution asks, by the solution, with the end of a strip one of its values where another's is.
    One of e^√a and e^(−√a) solves (ln x)² = a where a is −π², and the other is not in the range of ln there, but
    it is the same number, as each is the other with √a, or i, taken as less itself. The two of (sinh⁻¹x)² − 4·sinh⁻¹x = a
    are other numbers at the end, 2 + iπ/2 and 2 − iπ/2 being so far from each other, and one is none there."""
    found = {}
    for root, those in asked.items():
        for one in those:
            end = one.related(decide.LOOSE.get(one.relation))
            same = [_is_same_at(one, root, other) for other, its in asked.items() if end in its and _is_turned(root, other)]
            if True in same:
                those = [end if each == one else each for each in those]
            elif None in same:
                those = [*those, decide.Asked(root, decide.UNSAID)]
        found[root] = those
    return found


def _but_with_no_value(those, needs):
    """The statements of a solution, less what they say of where it has no value, as one of `needs` is 0:
    that something is not 0, and that a bound is one of the values."""
    said = []
    for one in those:
        if one.relation not in (decide.NE, *decide.STRICT) or not is_none_at(needs, one.value - one.bound):
            said.append(one)
        elif one.relation != decide.NE:
            said.append(one.related(decide.STRICT[one.relation]))
    return said


def _pinned(those):
    """The statements that others face with the same bound, so that their value is to be that number, as of a ≥ 1
    and a ≤ 1."""
    bounds = [decide.bounded(one) for one in those if one.relation in decide.MIRRORED]
    return [one for over, strict, one in bounds for other, is_too, _ in bounds
            if not strict and not is_too and sympy.expand(over + other) == 0]


def _is_another(root, those, other, its):
    """Whether a solution is one only where another is too, and is the same number: it asks that something is no
    more than a number and no less, and there each comes to the other. Of the five of x^(5/3) = a, two are ones
    only where a is 0, and they are 0 there as the others are."""
    if root == other or its and not set(its) <= set(those):
        return False
    return any(_is_same_at(one, root, other) for one in _pinned(those))


def _is_same_at(one, root, other):
    """Whether two solutions are one number where the value of a statement is its bound, and not where one has none."""
    # A name that it is a number of times and a sum is what it is there, and otherwise what is pinned is a number, and
    # so is what is under a square root that is a number of times it and a sum.
    part = one.value - one.bound
    at, is_told = decide.where_0(part) or {one.value: one.bound}, decide.where_0(part) is not None
    for power in {power for power in (root - other).atoms(sympy.Pow) if power.exp == sympy.S.Half and power.free_symbols}:
        name = min(power.free_symbols & part.free_symbols, key=str, default=None)
        if name is not None and decide.is_short(power.base) and decide.is_short(part):
            times = sympy.cancel(power.base.diff(name) / part.diff(name))
            there = sympy.cancel(sympy.expand(power.base - times * part))
            at.update({} if times.free_symbols or there.free_symbols else {power: sympy.sqrt(there)})
    apart = inner.constant(root.subs(at) - other.subs(at))
    if apart.has(*decide.NO_VALUE):
        return False
    found = decide.is_zero(apart)
    # Not 0 whatever the names are says nothing of those at which the value is its bound.
    return None if found is False and not is_told and apart.free_symbols & part.free_symbols else found


def _is_turned(root, other):
    """Whether a solution is another with a square root in it, or i, or both taken as less itself."""
    under = [part for part in root.atoms(sympy.Pow) if part.exp == sympy.S.Half and part.free_symbols]
    turned = [[part] for part in [sympy.I, *under]] + [[part, sympy.I] for part in under]
    wanted = _multiplied_out(other)
    return any(_multiplied_out(root.xreplace({part: -part for part in parts})) == wanted for parts in turned)


class Needs:
    """Every statement of the names that the solutions of an equation are under, with none left out: a solution has a
    value only where all hold, and at each real value of the names at which they do the solutions are all there are,
    which may be none.

    - `apart` is what is not to be 0 or another number: what the method divided by, what the equation as typed divides
      by at a solution, and what a solution does as it is written.
    - `taken` is those of it that the method divided by, or read the equation by. Where all of these hold, and the others
      of `apart` do not, there is still no solution but those given.
    - `bounds` is what is to be above a number, or below one, and what nothing writes, and `read` is those of them that the
      equation is read by.
    - `is_alike` is whether each solution asks all of the bounds: where one that is not `read` fails, and what is `read` or
      `taken` holds, there is then no solution."""

    def __init__(self, apart=(), taken=(), bounds=(), read=(), is_alike=False):
        self.apart, self.taken, self.bounds, self.read, self.is_alike = apart, taken, bounds, read, is_alike


def _by_letters(one):
    """What is not to be a number, as what no letter is to be: a + b ≠ 0 as a ≠ −b, and of (r + 1)² ≠ 1 that r is
    neither 0 nor −2. It is as it stands where none of it can be written so."""
    part, those = one.value - one.bound, [one]
    if decide.where_0(part) is None and decide.is_short(part):
        upper = sympy.fraction(sympy.together(part))[0]
        factors = shared.factor_list(upper)[1] if upper.is_polynomial(*upper.free_symbols) else [(upper, 1)] * bool(decide.where_0(upper))
        those = decide.both(*(_not_0(factor) for factor, _ in factors)) or those
    found = []
    for each in those:
        if each.value.is_Pow and each.bound.is_number and (
                each.value.exp.as_coeff_Mul()[0].is_negative if each.bound else each.value.exp.could_extract_minus_sign()):
            # (r + 1)⁻ᵗ is 0, or has no value, wherever (r + 1)ᵗ has none, or is 0. Where r + 1 is not 0, which what is
            # typed so asks (`_asked_as_typed`), it is 2 where that is ½.
            each = decide.Asked(1 / each.value, decide.NE, 1 / each.bound if each.bound else each.bound)
        found.append(as_a_letter(each))
    return found


def as_a_letter(one):
    """What is not to be a number as what a letter is not to be, as the case where it is that number has it: a ≠ −b, and not
    a + b ≠ 0. It is as it stands where that alone is narrow enough to be said."""
    at = decide.where_0(one.value - one.bound) if one.relation == decide.NE else None
    if not at:
        return one
    (letter, value), = at.items()
    there = decide.Asked(letter, decide.NE, value)
    return one if not _is_narrow(there) and _is_narrow(one) else there


def _in_full(method, asked, typed, needs):
    """The statements of a list of solutions (`Needs`), from what each is `asked`, what the equation as `typed` asks at them,
    and what is 0 where they have no value."""
    def parted(those):
        return [one for one in those if one.relation == decide.NE], [one for one in those if one.relation != decide.NE]
    apart_read, read = parted(method.reading.asks)
    taken = decide.both(*(_not_0(one.value) for one in method.taken), apart_read)
    each = [parted(those) for those in asked]
    bounds = decide.both(read, *(those for _, those in each))
    apart = decide.both(taken, *(those for those, _ in each), typed, *map(_not_0, dict.fromkeys(needs)))
    # Two ways of writing one statement are one.
    told = {}
    apart, taken = ([*dict.fromkeys(
        told.setdefault((there.value, sympy.expand(there.bound)), there) for one in those for there in _by_letters(one))]
        for those in (apart, taken))
    return Needs(apart, taken, bounds, read, bool(each) and all({*those, *read} == set(bounds) for _, those in each))


def _with_names(equation, variable, real, names, theirs, is_in_one=False):
    """Every solution of an equation with other names in it, each once and written plainly, and the statements
    of the names that they ask for (decide.Asked). At each real value of the names at which every one of
    them has a value and the statements hold, they are all the solutions there are, or all the real ones
    where `real`, and each is one; and where a statement fails that is not so. Where another
    writing of them is given to the reader, `theirs` is what that has no value at (`needs_of`).

    - What the method took not to be 0 as it divided (`Method.taken`) is asked not to be, where it is not
      shown never to be, and one of the solutions it turns on has a value where it is: e^(bx) = 1 gives 0, only
      where b is not 0, as there every number solves it.
    - What is left out of the statements, as the solutions have no value where it fails, is among those given last
      (`Needs`), which are all there are.
    - A solution is given only where what is written is read as it was found, an odd root of what has a
      name in it as the real one (inner.as_given), which is asked of each before anything else is.
    - A statement is dropped, or a candidate with it, only by a proof (decide.asks) and never for values
      tried. The points drawn for the names show that a row is wrong (`_held`)."""
    method, candidates, found = inner.Method(variable, real, is_in_one=is_in_one), [], {}
    given, needs, ways, typed = {}, {}, [], []
    longest = powers.MOST_ALONE if is_in_one else limits.MOST_OPERATIONS
    for candidate in method.solutions(equation):
        candidates.append(candidate)
        if len(candidates) > limits.MOST_NAMED and not is_in_one or sympy.count_ops(candidate.value) > longest:
            raise rows.Declined("candidates with names that are too many, or too long, to hold")
    for candidate in candidates:
        if inner.LEFT_OUT in candidate.path or candidate.value.has(*decide.NO_VALUE):
            continue
        if decide.is_long_to_build(candidate.value):
            raise rows.Declined(LONG)
        if candidate.value.has(decimals.Isolated) and candidate.value.free_symbols:
            raise rows.Declined("a root that is only isolated, beside other names")
        written = inner.as_given(candidate.value if candidate.is_written else _written(candidate.value, is_in_one))
        # As it is read again: a/∛a, which has no value where a is 0, is written a^(2/3), which has one.
        root = inner.constant(written)
        given[root], needs[root] = written, needs_of(root, theirs, _drawn(names)[0])
        ways.append((candidate.path, needs[root]))
        asked = _asked_on_the_way(equation, variable, real, candidate, method.reading.asks, root, needs[root])
        if asked is not None:
            found.setdefault(root, []).append(asked[0])
            typed += asked[1]
    near, kept = {root: (at_point(root, _drawn(names)[0], True) or (None,))[0] for root in found}, []
    # By their parts, as 200 are 19,900 pairs.
    near = {root: None if at is None else (*at.as_real_imag(), decide.NEAR * max(1, decide.size(at)))
            for root, at in near.items()}
    for root in found:
        # One not told from another at a point is to be shown to be that one, written otherwise, or not.
        same = {other: decide.is_zero(root - other) for other in kept if None in (near[root], near[other])
                or all(abs(near[root][part] - near[other][part]) <= near[other][2] for part in (0, 1))}
        if None in same.values():
            raise rows.Declined("two solutions that are not told apart")
        if True in same.values():
            found[next(other for other in same if same[other])] += found[root]
        else:
            kept.append(root)
    each = _closed({root: _of_either(found[root]) for root in kept})
    for root in list(kept):
        # One at a time, as of two that are each the other one is to be left.
        if any(_is_another(root, each[root], other, each[other]) for other in kept):
            kept.remove(root)
    full = _in_full(method, [each[root] for root in kept], typed, [
        need for those in (map(needs_of, kept) if theirs is None else [own for _, own in theirs]) for need in those])
    each = {root: _but_with_no_value(each[root], needs[root]) for root in kept}
    # What was taken on the way to some of them alone turns on those, and otherwise it does on each that is given, or
    # with none on the equation, which has no value where b is 0 in −b/√((x/b)³) = b.
    every_need = [needs[root] for root in kept] or [needs_of(equation)]
    taken = dict.fromkeys((one.value, tuple(dict.fromkeys([of for way, of in ways if one in way] or every_need)))
                          for one in method.taken)
    general = decide.both(*(_not_0(part, *of) for part, of in taken))
    if not kept and general and _is_solved_at_a_point(equation, variable, real, names):
        raise rows.Declined("a solution at values of the names where the method finds none")
    said = sentence(decide.both(*each.values(), general))
    if kept:
        said = _held(equation, variable, real, names,
                     {given[root]: decide.both(each[root], general) for root in kept}, said, is_in_one)
    listed = [given[root] for root in kept]
    return listed if any(one.is_written for one in candidates) else roots.ordered(listed), said, method.leaves_out, full


def _is_solved_at_a_point(equation, variable, real, names):
    """Whether an equation with other names is seen to have a solution at numbers drawn for them."""
    with sympy.evaluate(False):
        there = equation.xreplace(_drawn(names)[0])
    try:
        return bool(_of_numbers(there, variable, real))
    except (rows.Declined, rows.NeedsReal):
        return False


# What writing a statement raises: an odd root that SymPy joins with another power, and what the encoded form has no place for.
NOT_WRITTEN = rows.Declined, Failed


def sentence(asked, most=coding.MAXIMUM_STATEMENTS):
    """What is said of statements that are all to hold, as cases.of_one takes it: each written, or, where
    nothing writes one, or they are past the `most` there may be or a line, the names they are of, in order."""
    if not asked:
        return ()
    names = sorted({name.name for one in asked for name in sympy.Tuple(one.value, one.bound).free_symbols})
    try:
        # One that is long is not compared with the others.
        is_short = not decide.is_unsaid(asked) and all(map(_is_narrow, asked))
        said = decide.joined(asked) if is_short else None
        # b + 1 ≠ 0 and −b − 1 ≠ 0 are written alike.
        written = [_statement(one) for one in said or ()]
        written = [one for place, one in enumerate(written) if one not in written[:place]]
        if 0 < len(written) <= most:
            return written
    except NOT_WRITTEN:
        pass
    return [coding.Name(name) for name in names]


def _is_narrow(one):
    """Whether a statement is written, on one line. One that is long is not given to be written."""
    try:
        return sympy.count_ops(one.value) <= 2 * limits.MOST_SHOWN and not decide.is_long_to_build(one.value, True) \
            and _width(_statement(one)) <= limits.MOST_SHOWN
    except NOT_WRITTEN:
        return False


def _statement(one):
    """A statement as the encoded form has it: the relation and its sides, and of a chain the first of the two
    in the place of the left side."""
    left = _statement(one.value) if isinstance(one.value, decide.Asked) else one.value
    return [one.relation] + [side if isinstance(side, list) else write.write(inner.as_given(side))
                             for side in (left, one.bound)]


def _width(part):
    """About how many signs a structure is across, a quotient being as wide as the wider of its parts."""
    if not isinstance(part, list):
        return len(str(part))
    head, parts = part[0], part[1:]
    if head == "constant":
        return 1
    each = [_width(item) for item in parts]
    if head == "div":
        return max(each)
    signs = {"mul": 0, "pow": 0, "sqrt": 1, "root": 0, "ln": 2, "abs": 2}
    return sum(each) + signs.get(head, len(each) - 1 if head in ("add", *decide.RELATIONS) else len(head) + 2)


def _held(equation, variable, real, names, found, said, is_in_one=False):
    """Holds the solutions of an equation with names to it at points drawn for them, of limits.MOST_ROUNDS rounds.
    `found` is what each asks. Where that is met it is to solve the equation, and to be real where `real`, or a
    row is wrong. Where statements are given they are all to be solutions at a point, and at one where a statement
    is not met they are not. Where the names alone are, for what nothing writes, each is to be one at some point,
    and at some point one is none. The second point is the first with each name the other way, so a name is both
    above 0 and below it, where the app reads an odd root as the real one and SymPy as the principal one. Gives
    `said`, or None where what every solution of one root or power (`is_in_one`) asks alike has no writing, and is
    met wherever they were tried."""
    seen, are_all, tried, parts = set(), set(), 0, 0
    is_named = bool(said) and isinstance(said[0], coding.Name)
    for place, at in enumerate(_points(names, [one for those in found.values() for one in those], is_named)):
        is_seen = seen == set(found) and False in are_all if is_named else True in are_all
        if place > 1 and is_seen or tried > limits.MOST_HELD or parts > limits.MOST_PARTS:
            break
        worked = AtPoint(decide.WORKINGS[0], at, True)
        meets = {root: [_meets(one, worked) for one in those] for root, those in found.items()}
        parts += worked.count
        looked_at = list(found)
        if place > 1 and not is_named and any(False in each for each in meets.values()):
            looked_at = []
        elif place > 1 and is_named and (False in are_all or all(all(each) for each in meets.values())):
            looked_at = [root for root in found if root not in seen and False not in meets[root]]
        tried += len(looked_at)
        try:
            workings = [AtPoint(digits, at) for digits in decide.WORKINGS]
            solve = {root: _solves(equation, variable, real, root, workings, not all(meets[root])) for root in looked_at}
        except (Undecided, rows.Declined):
            continue
        if any(all(meets[root]) and solve[root] is False for root in solve):
            raise WrongRow("a solution by the rows does not solve the equation at values of the names")
        seen.update(root for root in solve if solve[root])
        if len(solve) == len(found):
            if all(solve.values()) and any(False in each for each in meets.values()):
                raise rows.Declined("solutions where the statements of the names are not met")
            # One with no value where what is not to be 0 is 0 says nothing of what is not written.
            are_all.add(all(solve[root] or solve[root] is None and at_point(root, at, True) is None and any(
                is_met is not True and one.relation == decide.NE for one, is_met in zip(found[root], meets[root]))
                for root in solve))
    is_alike = is_in_one and len({tuple(each) for each in found.values()}) == 1
    if is_alike and any(map(decide.is_unsaid, found.values())) and seen and False not in are_all:
        return None
    if seen != set(found):
        raise Nowhere("solutions that are none at any values of the names tried")
    if (False if is_named else True) not in are_all:
        raise rows.Declined("solutions that are not shown to be all of them at some values of the names, or not to be at some")
    return said


def _points(names, those, is_named):
    """The points at which solutions that ask for some statements are held, as `_held` says. No point drawn has what is
    not to be 0 be that, so one with it 0 is given too, where the names alone are said; and at the last some beside
    the end of each bound, as one that is met between two that are near each other is met at none drawn."""
    first, *rest = _drawn(names, limits.MOST_ROUNDS)
    yield first
    yield {name: -value for name, value in first.items()}
    if is_named:
        for name, end in _ends(those, (decide.NE,), first):
            yield {**first, name: sympy.S.Zero if end is None else end}
    yield from rest
    for name, end in _ends(those, decide.MIRRORED, first):
        for way in (1, -1) if end is not None else ():
            yield {**first, name: end + way * (1 + abs(end)) * BESIDE}


def _ends(those, relations, at):
    """Each name of each statement of some relations, and what it is where the value is the bound and the other names
    are what they are at a point: of what is a sum of a number times it, over any other, or is that times what it is
    with a root taken as less itself. None of any other."""
    for one in [one for one in dict.fromkeys(those) if one.relation in relations and decide.is_short(one.value)][:limits.MOST_CASES]:
        for name in sorted(one.value.free_symbols, key=str):
            part = (one.value - one.bound).xreplace({other: at[other] for other in at if other != name})
            root = next((root for root in part.atoms(sympy.Pow) if root.exp == sympy.S.Half and root.free_symbols), None)
            part = part if root is None or not decide.is_short(part ** 2) else sympy.expand(part * part.xreplace({root: -root}))
            part = sympy.expand(sympy.fraction(sympy.together(part))[0])
            slope = part.diff(name)
            end = None if slope.free_symbols or slope == 0 else sympy.expand(name - part / slope)
            yield name, end if end is not None and end.is_real else None


def _solves(equation, variable, real, root, workings, is_quick):
    """Whether a solution is one at a point drawn for the names, by the `workings` there, and real where
    `real`: None where the equation has no value there as far as the decimals tell, as where it divides by
    x + b − b and x is 10⁻⁸⁴."""
    try:
        return (not real or workings[0].value(root)[1]) and comes_to_zero(
            equation, variable, root, workings=workings, is_quick=is_quick)
    except NoValue:
        return None


def _meets(one, worked):
    """Whether a statement holds at a point drawn for the names, or None where that is not told."""
    if one.relation == decide.UNSAID:
        return None
    try:
        value, real = worked.value(one.value)
        bound = decide.near(one.bound, worked.digits)
        if decide.is_nothing(value - bound, worked.digits, worked.size(one.value) + abs(bound)):
            return None
        return one.relation == decide.NE or real and (value > bound) == (one.relation in (decide.GE, decide.GT))
    except (Undecided, NoValue):
        return None


def _asked(ask, over_reals=False):
    """What `ask` gives, asked over the complex numbers first, unless `over_reals`, and over the real
    numbers where a row has no end over the complex ones; None where the method declines. WrongRow where
    a row is shown to be wrong, Nowhere where what it has is seen to hold nowhere, and nothing else is
    raised but what is no Exception, as a cancel is: what the method was not written for is a decline too, and
    is counted apart (UNFORESEEN), as it is a fault to mend."""
    decide.forget()
    try:
        for real in ((True,) if over_reals else (False, True)):
            try:
                return ask(real), real
            except rows.NeedsReal:
                continue
            except (WrongRow, Nowhere):
                raise
            except (rows.Declined, sizes.TooLarge, Failed):
                break
            except Exception as error:  # noqa: BLE001 - what the method cannot do is a decline, and is counted
                # SymPy raised partway, and may have left its state half done.
                state.restore()
                UNFORESEEN.append(type(error).__name__)
                del UNFORESEEN[:-20]
                break
        return None, over_reals
    finally:
        decide.forget()


def verdict(equation, variable, over_reals):
    """What the method shows of an equation as typed: (ROOT, _) where a number solves it, (NONE, real)
    where none does, over the real numbers where `real`, and (None, _) where it shows neither."""
    names = sorted(equation.free_symbols - {variable}, key=lambda name: name.name)

    def ask(real):
        if names:
            return _of_names(equation, variable, real, names)
        found = _of_numbers(equation, variable, real)
        return None if found is None else ROOT if found else NONE
    found, was_real = _asked(ask, over_reals)
    if found is None or found == NONE and was_real:
        shown, of_the_real = _by_sign(equation, variable)
        return (NONE, of_the_real) if shown else (found, was_real)
    return found, was_real


def _by_sign(equation, variable):
    """Whether no number solves an equation, whatever real numbers its other names are, by the sign of what its
    sides differ by (decide.asks), and whether that is of the real ones alone. An absolute value is that of
    a real number, whatever it is of, so |x|³ + π|x| + 2 is above 0 at every number; x² + 2 is at each real one."""
    def ask(real):
        apart = inner.constant(equation.lhs) - inner.constant(equation.rhs)
        if not real:
            apart = apart.xreplace({size: sympy.Abs(sympy.Dummy()) for size in apart.atoms(sympy.Abs) if size.has(variable)})
        if not apart.has(variable) and decide.asks(apart, decide.NE) == []:
            return True
        if not real:
            raise rows.NeedsReal
        return decide.asks(apart, decide.NE) == []
    return _asked(ask)


def every(equation, variable, real, theirs=None, is_in_one=False):
    """Every solution of an equation as typed, each once and written plainly, over the real numbers
    where `real`, what they ask of other names, as cases.of_one takes it (`sentence`), whether there are
    others that are not given, as of one long power (inner.Method), and every statement they are under
    (`Needs`); or None where a candidate is not decided. Declined where the method does not have them all,
    NeedsReal where it is to be asked over the real numbers. `theirs` is as `_with_names` says."""
    names = sorted(equation.free_symbols - {variable}, key=lambda name: name.name)
    if names:
        return _with_names(equation, variable, real, names, theirs, is_in_one)
    method = inner.Method(variable, real, limits.MOST_WORK)
    roots = _of_numbers(equation, variable, real, method)
    return None if roots is None else (_plainly(_each_once(roots), method.is_as_found), (), False, None)


def solutions(equation, variable, is_in_one=False):
    """Every solution of an equation as typed, what they ask of other names, whether they are the real ones
    alone, whether there are others, and every statement they are under (`Needs`); or None where the method does not show
    that it has them all. Where `is_in_one` they are asked for over the complex numbers alone, of an equation
    with its variable in one root or power."""
    shown, real = _asked(lambda real: None if real and is_in_one else every(equation, variable, real, None, is_in_one))
    if not is_in_one and (shown is None or not shown[0] and real):
        is_none, of_the_real = _by_sign(equation, variable)
        if is_none:
            return [], (), of_the_real, False, Needs()
    if shown is None:
        return None
    return *shown[:2], real, *shown[2:]


def needs_of_every(equation, variable, given, factors):
    """Every statement (`Needs`) of the other names that an equation is under which every number but some `given` solves, or
    none but those: that what is typed in it with no variable in it has a value, that each of those has, and that none of
    the `factors` is 0, of what it divides by (gaps.py) or what the highest power of a polynomial is times. None where one
    is not told."""
    def ask(_):
        asked = _asked_as_typed(equation, variable, variable, ())
        if asked is None:
            return None
        asked = [one for one in asked if not one.value.has(variable)]
        needs = [need for one in given for need in needs_of(one)]
        asked = decide.both(asked, *map(_not_0, dict.fromkeys([*factors, *needs])))
        return Needs([*dict.fromkeys(there for one in asked for there in _by_letters(one))])
    return _asked(ask)[0]


def needs_of_numbers(equation, variable):
    """The same of an equation whose other names all cancel, as in x + a − a = 3 and x·a/a = 3, whatever solves it: that it
    has a value. None of any other."""
    def is_of_numbers(_):
        return not any(inner.constant(side).free_symbols - {variable} for side in equation.args)
    return needs_of_every(equation, variable, (), ()) if _asked(is_of_numbers)[0] else None


def is_one_to_one(equation, variable, real):
    """Whether an equation is solved by one number at most: the variable stands in it once, and each function on the
    way to it is one that is no value twice, as a logarithm or an inverse, or as erf on the real line where `real`."""
    held = [side for side in equation.args if side.has(variable)]
    part = held[0] if len(held) == 1 else None
    while part is not None and part != variable:
        inside = [item for item in part.args if item.has(variable)]
        if len(inside) != 1:
            return False
        if part.is_Mul:
            other = inner.constant(part.func(*(item for item in part.args if item != inside[0])))
            is_once = decide.is_zero(other) is False
        elif part.is_Function:
            is_once = len(part.args) == 1 and (rows.is_ranged(type(part)) or real and isinstance(
                rows.record(type(part)).on_the_line, rows.Rising))
        else:
            is_once = part.is_Add or part.is_Pow and part.exp == -1
        part = inside[0] if is_once else None
    return part is not None


def has_no_value(equation, variable, root):
    """Whether an equation of numbers is shown to have no value, as typed, at a number."""
    if equation.free_symbols != {variable} or root.free_symbols or not equation.atoms(sympy.Function):
        return False
    decide.forget()
    try:
        at = At(variable, root, decide.WORKINGS[0])
        at.value(equation.lhs), at.value(equation.rhs)
        return False
    except NoValue:
        return True
    except (Undecided, rows.Declined, sizes.TooLarge, Failed):
        return False
    finally:
        decide.forget()


def has_more_at_a_point(equation, variable, count, real):
    """Whether an equation with other names is shown to have more solutions than a count at numbers drawn for them."""
    names = sorted(equation.free_symbols - {variable}, key=lambda name: name.name)
    with sympy.evaluate(False):
        there = equation.xreplace(_drawn(names)[0])
    try:
        shown, _ = _asked(lambda real: every(there, variable, real), real)
        return shown is not None and len(shown[0]) > count
    except (WrongRow, Nowhere):
        return False


def _multiplied_out(root):
    """A root as it is read, multiplied out, with each root of 1 in it by its parts, as e^(2πi/3) is
    −1/2 + √3·i/2: two that are the same are then alike more often than not."""
    parted = inner.constant(root).replace(lambda part: isinstance(part, sympy.exp) and part.is_number,
                                          lambda part: part.rewrite(sympy.cos))
    return sympy.expand(parted)


def _are_the_same(ones, others):
    """Whether as many expressions in names are the same numbers whatever the names are, in some order: they are
    where the sums of them are the same, and of their squares, and so on up to as many as there are, as those give
    the polynomial they are the roots of. So the three of b·∛a are the three of ∛(a·b³)."""
    def is_nothing(value):
        numbers = {}
        for term in sympy.Add.make_args(rows.reduced(sympy.expand(value))):
            number, thing = term.as_independent(*term.free_symbols, as_Add=False)
            numbers[thing] = numbers.get(thing, 0) + number
        return all(decide.is_zero(number) for number in numbers.values())
    most = max(len(sympy.Add.make_args(one)) for one in (*ones, *others))
    if sympy.binomial(most + len(ones) - 1, most - 1) > limits.MOST_MATCHED or not all(map(decide.is_short, (*ones, *others))):
        return False
    apart = (sympy.Add(*(one ** power for one in ones), *(-one ** power for one in others))
             for power in range(1, len(ones) + 1))
    return all(is_nothing(value) or is_nothing(sympy.fraction(sympy.together(rows.reduced(sympy.expand(value))))[0])
               for value in apart)


def _by_factors(those):
    """Solutions with each square root of names in them by its factors, as √(a·c²) is c·√a or less that: where they
    are the same ones with the root taken as less itself, they are with either. So sin(±√(a·c²)) are sin(±c·√a)."""
    under = {part for one in those for part in one.atoms(sympy.Pow) if part.free_symbols and part.exp.is_Rational and part.exp.q == 2}
    for part in sorted(filter(decide.is_short, under), key=str):
        if {_multiplied_out(one.xreplace({part: -part})) for one in those} == set(those):
            named = {name: sympy.Dummy(positive=True) for name in part.free_symbols}
            plain = part.func(sympy.factor(part.base).xreplace(named), part.exp).xreplace({name: one for one, name in named.items()})
            those = [_multiplied_out(one.xreplace({part: plain})) for one in those]
    return those


def asked_of(equation, variable, given, real):
    """What the solutions a route of solve's gives of an equation with other names ask of them, where the
    method gives the same ones, written its own way and in its own order, over the same numbers; and otherwise
    None. They are asked of the values at which those given have one, as the method's own may not. With what they
    ask is every statement they are under (`Needs`)."""
    try:
        at = _drawn(sorted(equation.free_symbols - {variable}, key=lambda name: name.name))[0]
        theirs = [(at_point(root, at, True), needs_of(root)) for root in map(inner.constant, given)]
        shown, was_real = _asked(lambda real: every(equation, variable, real, theirs), real)
        if shown is None or was_real != real or len(shown[0]) != len(given):
            return None
        ours, given = (_by_factors([_multiplied_out(root) for root in those]) for those in (shown[0], given))
        left = list(ours)
        for root in given:
            same = next((other for other in left if root == other or decide.is_zero(root - other)), None)
            if same is None:
                return shown[1::2] if _are_the_same(ours, given) else None
            left.remove(same)
        return shown[1::2]
    except (WrongRow, rows.Declined):
        return None
