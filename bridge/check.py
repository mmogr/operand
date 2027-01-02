"""The checks a result passes before it is given: a root substituted back
into its equation, an antiderivative differentiated and compared with
the integrand, and an integral from one number to another
held to that integral worked out in numbers (areas.py). A result that fails
says check-failed and is not given.

A number written with roots is shown to be a root by exact arithmetic where
that shows it (surds.py): of a polynomial with rational coefficients, or of any
other equation in which what it comes to is written with roots, with numbers
such as π, or names, among them. Any other difference that should be zero is first
simplified. If SymPy cannot make it 0, it fails when it holds no name, as a
number SymPy cannot show to be zero is not taken for zero however small, and
when SymPy finds it is not zero. Only when SymPy cannot tell is it worked out
at points in its names, drawn from the seeded generator the check is given
(`Points`), to DIGITS significant digits: it fails at a point where SymPy can
tell its value is not zero, or where that value's magnitude is more than
TOLERANCE, and passes once neither holds at AGREEING points. A point where it
has no finite value is passed over, for at most TRIES draws; a difference that
never has one fails. So the same request is checked at the same points
every time. Of a line with a root past the square root in it, the
difference at a point is a number written with roots, which SymPy takes long
to work out and to tell from 0: there the two that are to be equal are each
worked out in decimals by itself, and compared (`same_at_points`), as what
simplify gives of any line is. An
antiderivative, which SymPy may find for a variable above 0 alone, is held to
its line in decimals too, however it passed, on both sides of 0 for the
variable and each other name (`same_on_each_side`). A root given as a decimal
(`decimal_root`) is never exactly a root, and is substituted back alone: it
passes where what is left is within TOLERANCE, or is no more than its own last
digit accounts for. One of a
polynomial with rational coefficients is held to no tolerance: a root of the
polynomial is shown, in fractions, to be within half of one in its last digit.

The result records how it was checked (`Checks.how`): `no` when nothing was, or
an integral in it was held to numbers that did not tell (templates.py) and nothing but its parts was checked,
`numerically` when any check passed only at points or was of a root given as a
decimal, and otherwise `symbolically`. A root that solve's own method gives
(stands.py) is shown to be one by how it was found, each function undone only at a
value it takes: the difference is worked out for it in decimals alone, in two workings
that are not to tell it from 0, and is not simplified. It is recorded as
`symbolically` too, where every root is given exactly (roots.shown).
"""

import sympy

from . import decimals, isolate, searches, surds
from .sentences import Failed

# The seed each request's points are drawn from.
SEED = 0x5EED0F0BE7A1
TOLERANCE = sympy.Rational(1, 10**20)
DIGITS = 50
AGREEING = 4
TRIES = 16
# What the points an antiderivative is tried at are multiplied by, for some near 0 and some further from it,
# and the most names of which every choice of sides is tried.
SCALES = (1, 4, sympy.Rational(1, 4))
MOST_SIDED = 4
# The functions that have one value at each number and no edge where it jumps.
ONE_VALUED = (sympy.exp, sympy.sin, sympy.cos, sympy.tan, sympy.cot, sympy.sinh, sympy.cosh, sympy.tanh, sympy.coth,
              sympy.erf, sympy.erfi)
# The generator's state is 64 bits.
_MASK = (1 << 64) - 1


class Points:
    """Rational points from -2 to 2, each a whole number over another from
    1,001 to 9,999, so not all on one grid, drawn by a xorshift generator
    from its seed."""

    def __init__(self, seed):
        self.state = seed & _MASK or 1

    def draw(self):
        state = self.state
        state ^= (state << 13) & _MASK
        state ^= state >> 7
        state ^= (state << 17) & _MASK
        self.state = state
        under = 1001 + state % 8999
        return sympy.Rational((state >> 16) % (4 * under + 1) - 2 * under, under)


def with_powers_of_e(value):
    """The number `value` with each hyperbolic function and each power of a
    positive number written as powers of e, and each logarithm split into
    those of primes: so SymPy can see that (3/2)^(ln 4/ln(3/2)) is 4."""
    def power(part):
        return isinstance(part, sympy.Pow) and part.base.is_positive and not part.exp.is_Rational
    return sympy.expand_log(value.rewrite(sympy.exp).replace(
        power, lambda part: sympy.exp(sympy.simplify(sympy.expand_log(part.exp * sympy.log(part.base), factor=True)))),
        factor=True)


def simplified_to_zero(value):
    """Whether SymPy simplifies `value` to 0, and its decimals do not show
    that it is not 0. It is worked out as it stands first: SymPy takes
    minutes to simplify 2^(1/100) - 2^(1/100). The decimals are those of
    `value` as it stands, at the first of the seeded points in its names,
    each made a number of the kind its name is:
    what SymPy makes 0 because it takes a number in it for 0, as it took
    acos(0.9999999999), is not 0, and a check that asks SymPy alone would
    pass by the mistake that made the answer."""
    if not (value.doit() == 0 or sympy.simplify(value) == 0):
        return False
    points = Points(SEED)
    at = value.subs({name: _of_its_kind(name, points.draw())
                     for name in sorted(value.free_symbols, key=lambda name: name.name)})
    return not (at.is_number and decimals.is_shown_not_zero(at))


def _of_its_kind(name, point):
    """`point` made a number of the kind SymPy takes `name` to be: a whole
    one for any whole number, as the k of a family of solutions is, and one
    above 0 or below it for a name that is so."""
    if name.is_integer:
        point = sympy.Integer(point.p)
    if name.is_positive or name.is_negative:
        point = (abs(point) or sympy.Integer(1)) * (1 if name.is_positive else -1)
    return point


def numerically_zero(value, points):
    """Whether `value` is zero, to TOLERANCE, at the points it is worked out
    at, as the docstring above says."""
    names = sorted(value.free_symbols, key=lambda name: name.name)
    agreed = 0
    for _ in range(TRIES):
        at = value.subs({name: points.draw() for name in names})
        found = sympy.N(at, DIGITS)
        if not found.is_number or found.has(sympy.nan, sympy.zoo, sympy.oo, -sympy.oo):
            continue
        # A value SymPy can tell is not zero at the point fails, however
        # small; only one it cannot tell is held to the tolerance.
        if (at.is_Rational and at != 0) or at.is_zero is False or abs(found) > TOLERANCE:
            return False
        agreed += 1
        if agreed == AGREEING or not names:
            return True
    return False


def same_at_points(one, other, points, is_by_size=False):
    """Whether two expressions are one number at the points drawn for their names, each worked out by
    itself in decimals of DIGITS significant digits, the point's among them: within TOLERANCE of each
    other, by the size of the first where that is past 1, at AGREEING points. A point where either has no
    finite value is passed over, for at most TRIES draws, and two that never have one are not the same.
    `is_by_size`, the two are held by the size of the larger however small it is, as 10⁻³⁰·cosh π is, and by
    what SymPy says it knows of each decimal, which of one that comes to 0 is nothing.
    Neither is made an exact number at a point, nor their difference worked out as one, as
    `numerically_zero` does: of lines with a root past the square root in them that is a number written
    with roots, of which SymPy takes seconds to say whether it is real, and searches for the polynomial it
    is a root of when it is asked whether it is 0, for minutes where a root is under a root. That search is
    refused meanwhile (searches.py), for where SymPy has no decimals of a part but by the exact number.
    What says how many factors a rising factorial has, as the name a product goes up to does in what SymPy
    works it out to, is a whole number: of any other the two need not be one."""
    names = sorted(one.free_symbols | other.free_symbols, key=lambda name: name.name)
    whole = {name for each in (one, other) for part in each.atoms(sympy.RisingFactorial)
             for name in part.args[1].free_symbols}
    agreed = 0
    searches.refuse()
    try:
        for _ in range(TRIES):
            # The point in decimals too: SymPy puts a fraction as it is into a part it has no decimals of.
            drawn = {name: points.draw() for name in names}
            at = {name: sympy.N(point, DIGITS) for name, point in drawn.items() if name not in whole}
            counts = {name: sympy.Integer(round(point)) for name, point in drawn.items() if name in whole}
            first, second = (sympy.N(each.xreplace(counts), DIGITS, subs=at) for each in (one, other))
            if all(found.is_number and not found.has(sympy.nan, sympy.zoo, sympy.oo, -sympy.oo)
                   for found in (first, second)):
                within = TOLERANCE * max(abs(second) if is_by_size else 1, abs(first))
                if is_by_size:
                    within += sum(abs(part) * sympy.Float(2) ** (1 - part._prec)
                                  for found in (first, second) for part in found.atoms(sympy.Float))
                if abs(first - second) > within:
                    return False
                agreed += 1
                if agreed == AGREEING or not names:
                    return True
        return False
    finally:
        searches.allow()


def same_on_each_side(slope, line, variable, points):
    """Whether `slope` is `line` wherever that is real: compared as `same_at_points` compares two, at points
    drawn on both sides of 0 for the variable and each other name, for each choice of sides (`sides`), with
    each name near 0 and further from it in turn (SCALES), at AGREEING points or for TRIES draws. SymPy joins
    and splits roots by rules that hold of what is above 0, so what it finds can have the line for its slope
    on one side alone: for √(x + a)/x² it finds −√(a/x + 1)/√x − sinh⁻¹(√a/√x)/√a, whose slope is minus the
    line where x is below 0. A point where the line is not real, or where either has no finite value, is
    passed over. Two with one value at each number and no edge (`is_one_valued`) are not asked: such are the
    same everywhere where they are on one side."""
    if is_one_valued(slope) and is_one_valued(line):
        return True
    names = sorted(slope.free_symbols | line.free_symbols | {variable}, key=lambda name: (name != variable, name.name))
    searches.refuse()
    try:
        for chosen in sides(len(names)):
            agreed = 0
            for number in range(TRIES):
                at = {name: sympy.N(side * abs(points.draw()) * SCALES[number // len(SCALES) ** place % len(SCALES)], DIGITS)
                      for place, (name, side) in enumerate(zip(names, chosen))}
                wanted = sympy.N(line, DIGITS, subs=at)
                if not wanted.is_number or not wanted.is_finite or abs(sympy.im(wanted)) > TOLERANCE:
                    continue
                found = sympy.N(slope, DIGITS, subs=at)
                if not found.is_number or not found.is_finite:
                    continue
                if abs(wanted - found) > TOLERANCE * max(1, abs(wanted)):
                    return False
                agreed += 1
                if agreed == AGREEING:
                    break
        return True
    finally:
        searches.allow()


def sides(count):
    """The sides of 0 that `count` names are put on together: every choice up to MOST_SIDED names, and past
    that all on one side, and each alone on the other."""
    if count <= MOST_SIDED:
        return [tuple(-1 if choice >> place & 1 else 1 for place in range(count)) for choice in range(2 ** count)]
    return [tuple(side if index == alone else -side for index in range(count))
            for side in (1, -1) for alone in range(-1, count)]


def is_one_valued(value):
    """Whether `value` is made of its names by sums, products, whole powers, powers of e and ONE_VALUED alone:
    nothing in it has another value past an edge, as a root, a logarithm and an absolute value have."""
    return all(part.is_Atom or part.is_Add or part.is_Mul or isinstance(part, ONE_VALUED)
               or part.is_Pow and part.exp.is_Integer for part in sympy.preorder_traversal(value))


def is_zero(value):
    """Whether `value` is zero, as a matrix's determinant or a pivot must not
    be taken for something it is not: True or False once it is shown, and
    None when it is not. It is False once its magnitude, to DIGITS
    significant digits, is more than TOLERANCE, at a point in its names if it
    has any: a value with names in it is read as they are in general, and may
    be zero at some value of theirs. A value within TOLERANCE is True only if
    SymPy simplifies it to 0, and None if SymPy does not. The points are the
    same every time."""
    if value.is_zero is not None:
        return value.is_zero
    names = sorted(value.free_symbols, key=lambda name: name.name)
    points, finite = Points(SEED), False
    for _ in range(AGREEING if names else 1):
        found = sympy.N(value.subs({name: points.draw() for name in names}), DIGITS)
        if not found.is_number or found.has(sympy.nan, sympy.zoo, sympy.oo, -sympy.oo):
            continue
        if abs(found) > TOLERANCE:
            return False
        finite = True
    if simplified_to_zero(value):
        return True
    # A value in names SymPy cannot work out at a point, as f(a) is, is read
    # as they are in general.
    return False if names and not finite else None


def is_zero_throughout(value):
    """True where `value` is 0 whatever real numbers its names are, False where it is 0 at single values of them alone,
    and None where neither is shown, as of √(a²) − a, which is 0 at each a above 0 and at none below it. That it is
    not 0 as it is written shows neither: it is asked on each side of 0 of each name, where √(a²) is a or −a, but on none
    where it has a logarithm or an even root of what is below 0. A value with no break there (`_has_no_break`) that is
    not 0 at one point is 0 at single ones alone."""
    names, told = sorted(value.free_symbols, key=lambda name: name.name), set()
    for chosen in [()] if is_one_valued(value) else sides(len(names)):
        there = value.subs({name: side * sympy.Dummy(positive=True) for name, side in zip(names, chosen)})
        if not there.has(sympy.I) and not any(
                part.args[0].is_negative and (not part.is_Pow or part.exp.is_Rational and part.exp.q % 2 == 0)
                for part in there.atoms(sympy.Pow, sympy.log)):
            told.add(_is_zero_on_a_side(there))
    return told.pop() if len(told) == 1 else None


def _is_zero_on_a_side(value):
    """The same, of a value whose names are each above 0, or have any real value where it is one valued."""
    if value.is_Mul:
        told = {_is_zero_on_a_side(part) for part in value.args}
        return True if True in told else None if None in told else False
    if value.is_Pow and value.exp.is_Rational:
        told = _is_zero_on_a_side(value.base)
        return None if told and value.exp.is_negative else told
    if value.is_zero is not None:
        return value.is_zero
    points = Points(SEED)
    for _ in range(AGREEING):
        found = sympy.N(value.subs({name: _of_its_kind(name, points.draw()) for name in value.free_symbols}), DIGITS)
        if found.is_number and found.is_finite and abs(found) > TOLERANCE:
            return False if _has_no_break(value) else None
    return True if simplified_to_zero(value) else None


def _has_no_break(value):
    """Whether nothing in `value` has a break or an end at any real values of its names. A function of more than one value,
    as a root, a logarithm and an inverted tangent are, is to be of what its record (rows.needed) shows to be past each end
    of where it is real, at no corner of it, and divided by nothing that may be 0."""
    # Asked for here, as that module reads this one as it is loaded.
    from . import decide, rows
    if is_one_valued(value):
        return True
    if value.is_Add or value.is_Mul or isinstance(value, ONE_VALUED) or value.is_Pow and value.exp.is_Integer:
        return all(map(_has_no_break, value.args))
    parts = [rows.needed(part) for part in sympy.preorder_traversal(value) if part.is_Pow or part.is_Function]
    if None in parts or not all(map(_has_no_break, value.args)):
        return False
    return all((one.value - one.bound).is_positive if one.relation in (decide.GE, decide.GT) else
               (one.value - one.bound).is_negative for one in parts[0].bounds) \
        and all(each.is_extended_nonzero for each in (*parts[0].corners, *(each for part in parts for each in part.apart)))


def _is_exactly_0(value):
    """Whether surds.py shows `value`, a number, to be 0 once SymPy has worked out
    what is written in it, and its decimals do not show that SymPy's working made
    0 of what is not, as `simplified_to_zero` asks."""
    return surds.is_zero(value.doit()) and not decimals.is_shown_not_zero(value)


def is_small_and_zero(value):
    """What `is_zero` says of `value`, a number. SymPy is asked, for which it may
    search for the polynomial it is a root of, only of one whose magnitude is
    within TOLERANCE and that surds.py does not show to be 0."""
    if value.is_Rational:
        return value == 0
    if is_past_tolerance(value):
        return False
    return surds.is_zero(value) or is_zero(value)


def is_past_tolerance(value):
    """Whether `value`, worked out to DIGITS significant digits, is a number whose
    magnitude is more than TOLERANCE."""
    found = sympy.N(value, DIGITS)
    return bool(found.is_number and found.is_finite and abs(found) > TOLERANCE)


def divides_by_zero(difference, variable, root):
    """Whether `difference`, as it was typed, divides by 0 where `variable` is
    `root`, a number: whether anything in it that is raised to a power below 0 is 0
    there. check-failed where nothing is shown to be, and something is not told
    from 0. SymPy drops a quotient's lower part where the upper one is 0, so what
    the whole comes to does not say it: (x − √2)/(∛(2 + √5) − (1 + √5)/2) = 0 divides
    by 0 at every x."""
    known = True
    for power in difference.atoms(sympy.Pow):
        with sympy.evaluate(True):
            under, exponent = power.base.subs(variable, root).doit(), power.exp.doit()
        if exponent.is_negative and under.is_number:
            found = is_small_and_zero(under)
            if found:
                return True
            known = known and found is not None
    if not known:
        raise Failed("check-failed")
    return False


# How an integral in pieces is checked: numerically, of the piece that holds for all but single values of the names.
OF_A_PIECE = "of a piece"


class Checks:
    """The checks one request's result passes, and the points a check that
    falls back on numbers draws from."""

    def __init__(self, points, over_reals=False):
        self.points = points
        self.over_reals = over_reals
        self.passed = []
        # What is said beside the result, a set of the kinds of remarks.py.
        self.remark = frozenset()
        # The condition the result holds under, as cases.of_one takes it: none
        # for one that holds wherever it has a value.
        self.only_where = ()
        # Every statement of the letters that the solutions of an equation are under (stands.Needs), or None where
        # they are not told.
        self.needs = None
        # What each template worked out so far came to (templates.py), and
        # the checks their working passed.
        self.worked = {}
        self.of_templates = []
        # Whether every integral in pieces is held to numbers, and is of a line with no pole at any value of its
        # names (templates._held): the condition of one that is not, as that of 1/xⁿ from 0 to 1, which has a value
        # where n is below 1 alone, is not all there is.
        self.is_told_in_pieces = True
        # Whether what was held of those, the piece for all but single values, is what the result is made of.
        self.is_of_the_piece = False
        # What each name an outer template runs over is between (areas.ranges_in), and what it runs over as it stands.
        self.ranges, self.runs = {}, {}
        # What each integral worked out so far asks of the other names to be what it came to (templates.py), and what
        # the one being worked out does.
        self.asked, self.asks = [], []
        # The antiderivatives of the one being worked out (templates._Whole).
        self.whole = None
        # Whether what is asked holds of what Substitute puts in for a name.
        self.is_met = True

    def whole_of(self, template, made):
        """What `made` makes of `template`, once for as long as that is the one being worked out."""
        if self.whole is None or self.whole.template != template:
            self.whole = made(template)
        return self.whole

    def over_reals_again(self):
        """New checks for the same request asked again over the real
        numbers. They keep what each template came to and how it was
        checked: both are the same there, and none is worked out twice."""
        again = Checks(Points(SEED), over_reals=True)
        again.worked, again.of_templates = self.worked, self.of_templates
        again.passed, again.asked = list(self.of_templates), self.asked
        return again

    def zero(self, value):
        """Whether `value` is zero, simplified or at points, as it records."""
        if simplified_to_zero(value):
            self.passed.append("symbolically")
            return True
        if not value.free_symbols or value.is_zero is False:
            return False
        if numerically_zero(value, self.points):
            self.passed.append("numerically")
            return True
        return False

    def root(self, difference, variable, root):
        """`root`, once substituted into `difference`, the two sides of its
        equation taken one from the other, it gives zero. It is first
        put into it by exact arithmetic (surds.py), which shows a root written with
        roots to be one of a polynomial with rational coefficients in
        thousandths of a second, each of x⁷ = π in tenths, and each of x¹¹ = a,
        which took SymPy over 40 s, in hundredths. What that does
        not show, SymPy is to simplify to 0. A number put into a polynomial is
        multiplied out first: SymPy can take minutes to simplify the powers of
        a cubic's complex root as they stand, and hundredths of a second once
        they are. A root found over the real numbers, which is a number, is
        tried as powers of e too. What is past TOLERANCE is
        not simplified."""
        polynomial = isolate.polynomial(difference, variable) if root.is_number else None
        value = difference.subs(variable, root)
        if surds.is_root(polynomial, root) if polynomial is not None \
                else _is_exactly_0(value) if root.is_number else surds.is_zero(value):
            self.passed.append("symbolically")
            return root
        if root.is_number and is_past_tolerance(value):
            raise Failed("check-failed")
        if root.is_number and difference.is_polynomial(variable):
            multiplied = sympy.expand(value)
            value = multiplied if simplified_to_zero(multiplied) else value
        elif self.over_reals and not simplified_to_zero(value):
            value = with_powers_of_e(value)
        if not self.zero(value):
            raise Failed("check-failed")
        return root

    def decimal_of_a_root(self, whole, shown, decimal):
        """`decimal`, once it is shown to be the decimal of a root of `whole`, a
        Poly over the rationals. `shown` is a factor and the parts of a number
        near the root, as isolate.py gives them, and neither is taken on its
        word: the factor is to divide `whole` with nothing left, and to have a
        root within half of one in the last digit of each part of the decimal,
        which is shown in fractions (isolate.is_root_to_last_place). So no
        decimal that is not a root's, rounded, is given.

        The value of `whole` at the decimal does not say that. It is as large
        as its slope there times what the decimal is off by, which for a steep
        polynomial is past TOLERANCE: (x − 100)(x − 200)…(x − 500) − 1 is 10⁻¹⁸
        at the 30 right digits of its largest root."""
        factor, near = shown
        if not whole.rem(factor).is_zero or not isolate.is_root_to_last_place(factor, near, decimal):
            raise Failed("check-failed")
        self.passed.append("numerically")
        return decimal

    def decimal_root(self, difference, variable, decimal):
        """`decimal`, a root's decimal, once substituted into `difference` it
        is zero to TOLERANCE, or as near zero as its last digit lets it be:
        no further from it than the difference moves when each part of the
        decimal moves by one in that digit, up and down. A decimal is never
        exactly a root, and where the difference is steep the digits given
        leave more than TOLERANCE: of the root 125.99… of
        x⁵ − 2(1000x − 1)² = 0, 30 digits leave 3·10⁻¹⁹. Both ways, as a
        decimal beside a pole moves the difference by more than it is on
        the pole's side, and by less on the other; and the difference is
        to have a finite value at all three. The difference holds no
        name, as a decimal root is only given of an equation in its
        variable alone."""
        found = self._at(difference, variable, decimal)
        if abs(found) > TOLERANCE:
            last = sum(decimals.last_place(part) * unit for part, unit in zip(decimal.as_real_imag(), (1, sympy.I)))
            if any(abs(found) > abs(self._at(difference, variable, decimal + way * last) - found) for way in (1, -1)):
                raise Failed("check-failed")
        self.passed.append("numerically")
        return decimal

    @staticmethod
    def _at(difference, variable, decimal):
        """`difference` at `decimal`, to DIGITS; check-failed where it has
        no finite value there."""
        found = sympy.N(difference.subs(variable, decimal), DIGITS)
        if not found.is_number or found.has(sympy.nan, sympy.zoo, sympy.oo, -sympy.oo):
            raise Failed("check-failed")
        return found

    def antiderivative(self, found, integrand, variable, over=None):
        """`found`, once its derivative by `variable` is found to be
        `integrand`, and to be so on both sides of 0 for each name wherever
        that is real (`same_on_each_side`). One SymPy hands back undone says
        no-antiderivative. `over`, where there is one, as of a line with an
        odd root in it, gives of their difference what is 0 exactly where it
        is: SymPy, to which an odd root is a function it knows nothing of, is
        not asked to simplify that difference, which took it a minute of
        (2x − 3)^(4/9) − √(1 − x)·√x. Where `over` does not show it, the
        derivative and the integrand are each worked out at points by
        itself (`same_at_points`)."""
        if found.has(sympy.Integral):
            raise Failed("no-antiderivative")
        slope, before = sympy.diff(found, variable), len(self.passed)
        if over is None:
            is_one = self.zero(slope - integrand)
        else:
            is_exact = over(slope - integrand) == 0
            is_one = is_exact or same_at_points(slope, integrand, self.points)
            self.passed.append("symbolically" if is_exact else "numerically")
        if not is_one or not same_on_each_side(slope, integrand, variable, self.points):
            del self.passed[before:]
            raise Failed("check-failed")
        return found

    def how(self):
        """How the result was checked: no further than each integral in it that was held to numbers which told
        nothing at some point, where the operation has no check of its own of what it gives, as a solution put
        back into its equation is."""
        has_own = any(self.passed.count(way) > self.of_templates.count(way) for way in self.passed)
        not_told = {"no"} if self.is_of_the_piece else {"no", OF_A_PIECE}
        if not self.passed or not_told & set(self.passed) and not has_own:
            return "no"
        return "numerically" if {"numerically", OF_A_PIECE} & set(self.passed) else "symbolically"
