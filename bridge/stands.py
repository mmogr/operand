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
is a root. With other names in the equation it says NONE where the method ends with no candidate at all,
and ROOT where one is a root at a point drawn for the names: the equation of numbers there has a solution.
`solutions` gives every solution, and of an equation with other names what they ask of the names too
(`_with_names`).
"""

import sympy

from . import check, decide, decimals, inner, limits, parameters, roots, rows, sizes, state
from .remarks import NOT_WHERE_IT_DIVIDES_BY_ZERO, REAL_ONLY
from .sentences import Failed

# What the method raised that it was not written for, by the name of each: nothing, unless there is a
# fault to mend. The last twenty are kept.
UNFORESEEN = []

# Where a power to a fraction is cut, which is where the logarithm is: the real numbers up to 0.
BELOW_0 = rows.RECORDS[sympy.log].cut

NONE, ROOT = "none", "root"
NO_SENTENCE = "what a solution asks of another name has no sentence yet"


class WrongRow(Exception):
    """The equation as typed does not bear out what the rows say of a candidate."""


class Undecided(Exception):
    """What the equation comes to at a candidate is not shown."""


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

    def _is_tiny(self, part, beside=1):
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
        if not self._is_tiny(found, self.size(part)):
            return False
        if not self._is(part, sympy.S.Zero):
            raise Undecided("a part is not told from 0")
        return True

    def _is(self, part, number):
        """Whether a part whose decimals are not told from those of a number is shown to be it."""
        return decide.is_zero(self.exact(part) - number)

    def _beside(self, _, __):
        """What a part less an end of its cut is told from 0 beside, for the part to be at that end."""
        return 1

    def _off(self, inside, cut):
        """Refuses a number that is not shown to be real and is on a cut, or not told from it."""
        if decide.is_on(inside, self.digits, *cut):
            raise Undecided("on a cut, and not shown to be off it")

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
        return self._made(part)

    def _made(self, part):
        """The same of a part with something in it that is not known until it is worked out."""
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
            if real and base < 0 and exponent.q % 2 and not self.is_principal:
                # The real root, as build.py makes it.
                return self.number((-((-base) ** sympy.Rational(1, exponent.q))) ** exponent.p, True), True
            if not real:
                self._off(base, BELOW_0)
            return self.number(base ** exponent, real and base > 0), bool(real and base > 0)
        power, shown = self.value(part.exp)
        if self._is_zero(part.base, base):
            raise Undecided("0 to a power")
        if not real:
            self._off(base, BELOW_0)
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
        only where that is shown to be on the axis, which is so of the real axis alone."""
        axis, low, high = record.cut
        along, across = inside.as_real_imag()[::-1 if axis else 1]
        for end in (low, high):
            if end.is_finite and all(self._is_tiny(part, self._beside(typed, end)) for part in (along - end, across)):
                if axis or not self._is(typed, end):
                    raise Undecided("not told from the end of a cut")
                found = kind(end)
                if found.has(*decide.NO_VALUE):
                    raise NoValue()
                return self.number(found, True), True
        if not (real and not axis):
            self._off(inside, record.cut)
        shown = bool(real and (record.real if axis else low < inside < high))
        return self.number(kind(inside), shown), shown


class AtPoint(At):
    """What parts of an equation with names come to at a point drawn for them (`at`, a number for each).
    Nothing is worked with but decimals of `digits`, from the first step, and what is not told from 0, from
    a real number or from an end of a cut is that. SymPy, given a solution there as an exact number, looks
    for its sign, and took over 20 s for one of (tanh(−3/x))⁵ + b = −1. A power to a fraction is read as the
    app reads it, or as the method's own working has it where `is_principal` (rows.OddRoot)."""

    def __init__(self, digits, at, is_principal=False):
        self.digits, self.is_principal = digits, is_principal
        self._kept = {name: (near, True, abs(near)) for name, near in zip(at, (sympy.N(at[name], digits) for name in at))}

    def put(self, variable, root):
        """Has the variable be a solution, which is worked out from the inside as the equation is."""
        try:
            self._kept[variable] = self._worked(root)
        except NoValue as none:
            raise Undecided("a candidate with no value") from none

    def _is(self, *_):
        return True

    def _beside(self, typed, end):
        return self.size(typed) + abs(end)

    def _value(self, part):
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
        if part.is_Pow:
            size = self._spread(found, part.base, self.value(part.exp)[0])
        elif part.is_Function and len(part.args) == 1:
            step = sympy.Float(10, self.digits) ** -(self.digits // 2)
            beside = self.number(part.func(self.value(part.args[0])[0] + step * self.size(part.args[0])))
            size += abs(self.number(beside - found)) / step
        if self._is_tiny(found, size):
            return sympy.S.Zero, True, size
        if not real and self._is_tiny(found.as_real_imag()[1], size):
            found, real = sympy.re(found), True
        return found, real, size

    def _spread(self, found, base, exponent):
        """The size of a power: as far off it as what is raised may be is counted in, as that of a function
        is, or ln 1 and (ln 1)⁵ would be told from 0 by the rounding of what they are of."""
        under, _, size = self._worked(base)
        return abs(found) * (1 + abs(exponent) * size / abs(under)) if under != 0 else size ** sympy.re(exponent)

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


def comes_to_zero(equation, variable, root, first=None, names=None):
    """Whether the sides of an equation as typed are equal at a candidate: True where neither of two
    workings tells their difference from 0, beside the sizes of their terms, False where both do. `names`
    is a point drawn for the names of the equation and of the candidate, where they have any, and there
    the equation has no value only by both workings: 1/2 + e^(−77) is told from 1/2 by the second alone."""
    found = []
    for digits in decide.WORKINGS:
        if names is not None:
            at = AtPoint(digits, names)
            at.put(variable, root)
        else:
            at = first if first is not None and first.digits == digits else At(variable, root, digits)
        try:
            difference = at.number(at.value(equation.lhs)[0] - at.value(equation.rhs)[0])
            found.append(decide.is_nothing(difference, digits, at.size(equation.lhs) + at.size(equation.rhs)))
        except NoValue:
            if names is None or found == [None]:
                raise
            found.append(None)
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
        at = At(variable, root, decide.WORKINGS[0])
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


def _of_numbers(equation, variable, real, every=False):
    """The roots the method shows of an equation of numbers, over the real numbers where `real`: the
    first it comes to, or with `every` each of them, and so none where it shows that there is none. None
    where a candidate is not decided and no root is given; NeedsReal where it is to be asked over the
    real numbers."""
    # Whether there is a root at all is asked with no bound on the numbers: "no solution" is said on a decline.
    method = inner.Method(variable, real, limits.MOST_WORK if every else sympy.oo)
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


def _plainly(found):
    """The roots each written plainly, where every one is then short enough to be given exactly. Where one
    is not, each is given as a decimal (roots.shown), and only one that may be a fraction, which is given
    as that, is written: of the 54 s of ln(x³ + 1)⁵ = 2 SymPy took 41 to shorten roots given as decimals."""
    written = {}
    for root in sorted(found, key=sympy.count_ops, reverse=True):
        written[root] = root if _is_long(root) else plain(root)
        if not roots.is_short(written[root]):
            return [written.get(root) or (
                plain(root) if _may_be_a_fraction(root) and not _is_long(root) else root) for root in found]
    return [written[root] for root in found]


def _is_long(root):
    """Whether a root is not written another way: no way is shown to be the same number (decide.py)."""
    return root.has(decimals.Isolated) or sympy.count_ops(root) > limits.MOST_OPERATIONS


def _may_be_a_fraction(root):
    """Whether the decimals of each part of a root are those of a fraction with at most three digits below."""
    return all(decide.is_small(part - sympy.Rational(part).limit_denominator(999), part)
               for part in decide.near(root).as_real_imag())


def _drawn(names, rounds=1):
    """Each point drawn for the names: decide.POINTS of them from −2 to 2, and in each round after the
    first as many that are eight times as far out."""
    points = check.Points(check.SEED)
    return [{name: points.draw() * 8 ** place for name in names} for place in range(rounds) for _ in range(decide.POINTS)]


def _of_names(equation, variable, real, names):
    """The same of an equation with other names in it."""
    method = inner.Method(variable, real, sympy.oo)
    try:
        if next(method.solutions(equation), None) is None:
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


def _written(root):
    """A root with names in it, written the shorter way where that is the same number whatever the names
    are: with what its terms share taken out, as √(4a² + 4)/2 is √(a² + 1), and with the logarithms of
    numbers made one, as ln 3 − ln 2 is ln(3/2). A logarithm of a root is left as it is, as ln ∛a is a
    third of ln a only where a is not below 0. One that is not worked on (`_is_short`) is not written
    another way, and what is written is what is held to the equation (`_held`)."""
    for way in (sympy.factor_terms, sympy.logcombine) if _is_short(root) else ():
        other = way(root)
        root = other if sympy.count_ops(other) < sympy.count_ops(root) else root
    return root


def _is_short(part):
    """Whether an expression in names is one that is factored, divided or written another way: within
    limits.MOST_OPERATIONS, and within limits.MOST_MULTIPLIED in its degree multiplied out."""
    return sympy.count_ops(part) <= limits.MOST_OPERATIONS and _degree(part) <= limits.MOST_MULTIPLIED


def _degree(part):
    """The degree of an expression multiplied out, or of what is inside a function or a root in it."""
    if part.is_Pow and part.exp.is_Integer:
        return abs(int(part.exp)) * _degree(part.base)
    inside = [_degree(item) for item in part.args]
    return sum(inside) if part.is_Mul else max(inside, default=int(part.is_Symbol))


def _needs(root):
    """What is 0 only where a root, as it is written, has no value: what it divides by (parameters.py),
    and the upper part of what a logarithm in it is of."""
    return parameters.divisors(root) + [part.args[0].as_numer_denom()[0] for part in root.atoms(sympy.log)]


def _is_none_at(needs, part):
    """Whether one of `needs` is 0 wherever `part` is, which is shown where each factor of its upper part
    that has a name in it divides one. Only what is short is factored or divided (`_is_short`)."""
    needs = [need for need in needs if _is_short(need)]
    if not _is_short(part):
        return False
    try:
        factors = sympy.factor_list(sympy.fraction(sympy.together(part))[0])[1]
        return all(any(sympy.rem(need, factor) == 0 for need in needs) for factor, _ in factors if factor.free_symbols)
    except sympy.polys.polyerrors.BasePolynomialError:
        return False


def _as_undone(part):
    """A function of what undoes it, as ln(e^w) is: w, where that is in the function's range."""
    row, inside = rows.RECORDS[type(part)].row, part.args[0]
    return inside.args[0] if isinstance(inside, row.back) and row.fits(inside.args[0]) is True else part


def _asked_as_typed(equation, variable, root):
    """What the equation as typed asks of the names to have a value at a root: that what it divides by
    there is not 0, which a remark says, and that what a function is of is no end of its cut at which it
    has no value, as ln 0 has none, which no remark says yet. A statement is left out where it is shown,
    and where the root has no value itself wherever it fails. None where the equation is shown to have
    no value at the root whatever the names are."""
    asks, needs, is_built = [], _needs(root), _is_short(root) and sympy.count_ops(root) <= limits.MOST_BUILT
    for part in sympy.preorder_traversal(equation):
        cut = rows.RECORDS[type(part)].cut if type(part) in rows.RECORDS else None
        # The ends of a cut along the imaginary axis are i times what the record gives: tan⁻¹ has none at ±i.
        ends = [end * sympy.I ** cut[0] for end in cut[1:] if end.is_finite] if cut else []
        wanted = [(part.args[0] - end, None) for end in ends if type(part)(end).has(*decide.NO_VALUE)]
        if part.is_Pow:
            with sympy.evaluate(True):
                below = part.exp.doit().as_coeff_Mul()[0].is_negative
            wanted = [(part.base, NOT_WHERE_IT_DIVIDES_BY_ZERO)] * bool(below)
        for inside, said in wanted:
            # SymPy works on a function of a long root as it builds it, so of one it is built as it stands.
            with sympy.evaluate(is_built):
                there = inside.xreplace({variable: root})
            if is_built:
                there = inner.constant(there).replace(lambda part: rows.is_ranged(type(part)), _as_undone)
            if decide.is_zero(there):
                if decide.is_zero(inner.constant(inside)):
                    raise rows.Declined(inner.BY_ZERO)
                return None
            # (∛u)³ is u, of which more may be shown, and of 1/∛u less is as (∛u)²/u.
            forms = {form: sympy.Ne(form, 0, evaluate=False) for form in (there, rows.reduced(there))}
            if not any(decide.holds(statement) or _is_none_at(needs, form) for form, statement in forms.items()):
                asks.append(rows.Asked(forms[there], said))
    return asks


def _with_names(equation, variable, real, names):
    """Every solution of an equation with other names in it, each once and written plainly, and the
    remarks that say what they ask of the names. At each real value of the names at which every one of
    them has a value they are all the solutions there are, and each is one, but where a remark says.

    - What the method took not to be 0 as it divided (`Method.taken`) is shown never to be 0, or a
      solution has no value wherever it is 0. Otherwise the equation is another there, and the method
      declines: e^(bx) = 1 gives 0, which has a value where b is 0, and there every number solves it.
    - What a row asks (`Candidate.asks`) and what the equation as typed asks (`_asked_as_typed`) is
      said by a remark, or the method declines. A rewrite that can add settles a candidate by its
      decimals, which one with names has none of, so it declines there too.
    - A solution is given only where what is written is read as it was found, an odd root of what has a
      name in it as the real one (inner.as_given), which is asked of each before anything else is.
    - A statement is dropped, or a candidate with it, only by a proof (decide.holds) and never for
      values tried. The points drawn for the names serve two ends alone: a solution of which a remark
      says that it is none at some values is to be one at a point, and one of which nothing is said is
      to be one at the first point and at its mirror, or a row is wrong (`WrongRow`)."""
    method, candidates, found, given = inner.Method(variable, real), [], {}, {}
    for candidate in method.solutions(equation):
        candidates.append(candidate)
        if len(candidates) > limits.MOST_NAMED or sympy.count_ops(candidate.value) > limits.MOST_OPERATIONS:
            raise rows.Declined("candidates with names that are too many, or too long, to hold")
    for candidate in candidates:
        if inner.LEFT_OUT in candidate.path or candidate.value.has(*decide.NO_VALUE):
            continue
        if any(hasattr(step, "keeps") for step in candidate.path):
            raise rows.Declined("what a rewrite adds is not told with other names in the equation")
        written = inner.as_given(_written(candidate.value))
        # As it is read again: a/∛a, which has no value where a is 0, is written a^(2/3), which has one.
        root = inner.constant(written)
        given[root] = written
        typed = _asked_as_typed(equation, variable, root)
        if typed is not None:
            found.setdefault(root, []).append(candidate.asks + typed)
    # A solution found in two ways is one wherever either finds it, and asks nothing where one asks nothing.
    found = {root: [asked for way in ways for asked in way] * all(ways) for root, ways in found.items()}
    asks = [asked for those in found.values() for asked in those]
    if any(asked.said is None for asked in asks):
        raise rows.Declined(NO_SENTENCE)
    near, kept = {root: (at_point(root, _drawn(names)[0], True) or (None,))[0] for root in found}, []
    for root in found:
        # One not told from another at a point is to be shown to be that one, written otherwise, or not.
        same = [decide.is_zero(root - other) for other in kept
                if None in (near[root], near[other]) or decide.is_small(near[root] - near[other], near[other])]
        if None in same:
            raise rows.Declined("two solutions that are not told apart")
        kept += [root] * (True not in same)
    needs = [need for root in kept for need in _needs(root)]
    for part in method.taken:
        if not decide.holds(sympy.Ne(part, 0, evaluate=False)) and not _is_none_at(needs, part):
            raise rows.Declined("a name that is divided by may be 0 where the solutions have values")
    _held(equation, variable, names, {given[root]: any(asked.said != REAL_ONLY for asked in found[root]) for root in kept})
    return [given[root] for root in kept], {asked.said for asked in asks}


def _held(equation, variable, names, found):
    """Holds each solution of an equation with names to the equation at points drawn for them. `found`
    says of each whether a remark says that it is none at some values of the names: such a one is to be
    a solution at a point, of those of limits.MOST_ROUNDS rounds, and any other is to be one at the
    first point and at that with each name the other way, or a row is wrong. A name is then both above
    0 and below it, where the app reads an odd root as the real one and SymPy as the principal one."""
    held, drawn = {root: not said for root, said in found.items()}, _drawn(names, limits.MOST_ROUNDS)
    drawn.insert(1, {name: -value for name, value in drawn[0].items()})
    for place, at in enumerate(drawn):
        for root in [root for root in found if place < 2 or not held[root]]:
            try:
                solves = comes_to_zero(equation, variable, root, names=at)
            except NoValue:
                solves = False
            except (Undecided, rows.Declined):
                continue
            if not solves and not found[root]:
                raise WrongRow("a solution by the rows does not solve the equation at values of the names")
            held[root] = held[root] or solves
    if not all(held.values()):
        raise rows.Declined("a solution that is none at some values of the names is one at none tried")


def _asked(ask, over_reals=False):
    """What `ask` gives, asked over the complex numbers first, unless `over_reals`, and over the real
    numbers where a row has no end over the complex ones; None where the method declines. WrongRow where
    a row is shown to be wrong, and nothing else is raised but what is no Exception, as a cancel is: what
    the method was not written for is a decline too, and is counted apart (UNFORESEEN), as it is a fault
    to mend."""
    decide.forget()
    try:
        for real in ((True,) if over_reals else (False, True)):
            try:
                return ask(real), real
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


def verdict(equation, variable, over_reals):
    """What the method shows of an equation as typed: (ROOT, _) where a number solves it, (NONE, real)
    where none does, over the real numbers where `real`, and (None, _) where it shows neither."""
    names = sorted(equation.free_symbols - {variable}, key=lambda name: name.name)

    def ask(real):
        if names:
            return _of_names(equation, variable, real, names)
        found = _of_numbers(equation, variable, real)
        return None if found is None else ROOT if found else NONE
    return _asked(ask, over_reals)


def every(equation, variable, real):
    """Every solution of an equation as typed, each once and written plainly, over the real numbers
    where `real`, and the remarks that say what they ask of other names; or None where a candidate is
    not decided. Declined where the method does not have them all, NeedsReal where it is to be asked
    over the real numbers."""
    names = sorted(equation.free_symbols - {variable}, key=lambda name: name.name)
    if names:
        return _with_names(equation, variable, real, names)
    roots = _of_numbers(equation, variable, real, every=True)
    return None if roots is None else (_plainly(_each_once(roots)), set())


def solutions(equation, variable):
    """Every solution of an equation as typed and what is said beside them (remarks.py), REAL_ONLY where
    they are the real ones alone; or (None, None) where the method does not show that it has them all."""
    shown, real = _asked(lambda real: every(equation, variable, real))
    return (None, None) if shown is None else (shown[0], shown[1] | ({REAL_ONLY} if real else set()))
