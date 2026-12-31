"""An answer in pieces, as SymPy gives an integral or a sum whose form is another at some
values of the names in it: that of eᵃˣ is eᵃˣ/a where a is not 0 and x where it is. The app
has no writing for one, and gives the piece that holds for all but single values of the names,
with the values left out as the condition the answer holds under (`where`): a ≠ 0.

The pieces stay in the line until its operation has ended (operations.work), so that what
Substitute puts in for a name picks the piece it is for, and a condition is lost nowhere on the
way: whatever the line does with an integral in it, the pieces that are left at the end are all
there is to say.

Each condition is read as one on real numbers (`_clauses`): a list of clauses, each a list of
polynomials in the names of which one at least is not 0. That a is not i·b is said so of a and b,
which a² + b² ≠ 0 says. What no real number makes 0 (`sign`) is not said, as r² + r + 1 ≠ 0, and a
piece for a = i alone is no piece: where no other is left the answer holds everywhere, and has no
condition. A piece whose condition is of any other kind, as a > 0, is of a stretch of values and
not of all but single ones, and then nothing is given.

The answer has no value at any value left out (`_has_none`), or it is not given. So a condition
is never all that stands between a reader and a wrong answer: a curve drawn of the answer
has a gap there, and what is worked out of it by hand divides by 0. It is why
a·∫ eᵃˣ dx, which would be eᵃˣ where a is not 0, is not given.
"""

import sympy

from . import decide, write
from .coding import MAXIMUM_STATEMENTS, Name
from .sentences import Failed

INFINITIES = (sympy.oo, -sympy.oo)
NONE = (sympy.nan, sympy.zoo, *INFINITIES)
# The sides a limit is asked for from.
SIDES = {"+": 1, "-": -1}
# The most operations in a value of which a statement is written out.
MOST_SAID = 12
# At how many places between two numbers a statement that is of no first degree is tried.
PLACES = 64


class _NotSingle(Exception):
    """A condition that is not one that all but single values of the names meet."""


class _Never(_NotSingle):
    """One that no value meets."""


def main(value):
    """`value` with each part of it that is in pieces as the piece that holds for all but single values of the
    names, and the clauses under which it is that; or None where one has no such piece."""
    clauses = []
    try:
        while value.has(sympy.Piecewise):
            inner = [part for part in value.atoms(sympy.Piecewise)
                     if not any(each.has(sympy.Piecewise) for each in part.args)]
            pieces = {}
            for part in inner:
                pieces[part], own = _main_of(part)
                clauses += own
            value = value.xreplace(pieces)
    except _NotSingle:
        return None
    return value, clauses


def where(value, clauses, run_over):
    """The condition an answer that is `value` where the `clauses` hold is given under, as checks.only_where has it,
    which is empty where it holds wherever it has a value, or None where it is not to be given. `run_over` are the
    names that templates in the line run over: what is said of one of those is of no name in the answer. What else the
    answer divides by is said with the rest, where that is a polynomial in the names: that of (ax + b)ⁿ is
    (ax + b)ⁿ⁺¹/(a(n + 1)) where a is not 0 and n is not −1."""
    divided_by = [clause for power in value.atoms(sympy.Pow)
                  if power.exp.is_negative and power.base.free_symbols and not power.base.free_symbols & run_over
                  for clause in _divided_by(power.base)]
    clauses = _least(clauses + divided_by)
    names = {name for clause in clauses for part in clause for name in part.free_symbols}
    # A power of 0, as in that of xᵃ from 0 to 1, has a value on one side of what is left out alone.
    if len(clauses) > MAXIMUM_STATEMENTS or names & run_over or value.has(*NONE, sympy.AccumBounds) \
            or any(power.base.is_zero for power in value.atoms(sympy.Pow)) \
            or not all(clause in divided_by or _has_none(value, clause) for clause in clauses):
        return None
    return [_statement(clause) for clause in clauses]


def left_to_ask(asked, runs):
    """The statements `asked` (decide.Asked) of the names that stand free alone: one of a name that a template runs over,
    of which `runs` tells (areas.runs_in), as what is asked for it to hold all the way that goes. None where that is not
    told."""
    found = []
    for one in asked:
        names = [name for name in one.value.free_symbols if name in runs]
        if not names:
            found.append([one])
        elif len(names) > 1 or runs[names[0]] is None:
            return None
        else:
            kind, first, last = runs[names[0]]
            if issubclass(kind, sympy.Limit):
                found.append(_beside(one, names[0], first, last))
            elif not (issubclass(kind, sympy.Integral) and one.relation == decide.NE):
                # A single number between its ends is nothing to an integral.
                found.append(_all_the_way(one, names[0], first, last, issubclass(kind, sympy.Integral)))
    return None if None in found else decide.both(*found)


def _beside(one, name, target, side):
    """What is asked for a statement to hold as `name` goes to a target from a side, or from one of them where that is not
    said, as what holds on neither has no limit there; or None where that is not told."""
    if one.relation == decide.NE:
        # It is false at single numbers alone.
        return []
    over = decide.bounded(one)[0]
    slope = sympy.diff(over, name)
    if name in slope.free_symbols and target in INFINITIES:
        return None
    at = _at(over, slope, name, target)
    if at == 0 and name not in slope.free_symbols:
        return decide.asks(slope * SIDES[str(side)], decide.GT) if str(side) in SIDES else []
    return decide.asks(at, decide.GT)


def _all_the_way(one, name, first, last, is_open):
    """What is asked for a statement to hold wherever `name` goes from `first` to `last`, which it comes as near as may be
    and not to where that `is_open`, as an integral does and a sum does not; or None where that is not told."""
    if one.relation == decide.NE:
        return None
    over, relation = decide.bounded(one)[0], decide.GE if is_open else decide.GT
    slope = sympy.diff(over, name)
    if name not in slope.free_symbols:
        return decide.both(*(decide.asks(_at(over, slope, name, end), relation) for end in (first, last)))
    times, factors = sympy.factor_list(over, name) if over.is_polynomial(name) else (over, ())
    if factors and all(sympy.degree(factor, name) == 1 for factor, _ in factors):
        # Each factor is on one side of 0 all the way, and their product above it halfway.
        asks, halfway = [], times
        for factor in (factor for factor, count in factors if count % 2 or not is_open):
            ends = [_at(factor, sympy.diff(factor, name), name, end) for end in (first, last)]
            asks.append(decide.asks(sympy.Mul(*ends), relation))
            halfway *= sum(ends)
        return decide.both(*asks, decide.asks(halfway, decide.GT))
    if not is_open or one.value.free_symbols != {name} or not all(end.is_number and end.is_finite for end in (first, last)):
        return None
    points = (first + (last - first) * sympy.Rational(2 * place + 1, 2 * PLACES) for place in range(PLACES))
    return [] if all(decide.asks(one.value.subs(name, point), *one[1:]) == [] for point in points) else None


def _at(over, slope, name, end):
    """What a value of the first degree in a name is at an end, or what is on the side of 0 it is at one that is ∞."""
    return slope * sympy.sign(end) if end in INFINITIES else sympy.expand(over.subs(name, end))


def said(asked):
    """Statements (decide.Asked) as checks.only_where has them: each written; or, where they are more than are said of
    one result, or long, or nothing writes them, the names they are of."""
    try:
        written = [_written(one) for one in decide.joined(asked) or ()]
        if 0 < len(written) <= MAXIMUM_STATEMENTS and all(sympy.count_ops(one.value) <= MOST_SAID for one in asked):
            return written
    except Failed:
        pass
    return [Name(name) for name in sorted({name.name for one in asked for name in one.value.free_symbols})]


def _written(one):
    """A statement as the encoded form has it, with the first of the two of a chain in the place of its left side."""
    left = _written(one.value) if isinstance(one.value, decide.Asked) else write.write(one.value)
    return [one.relation, left, write.write(one.bound)]


def _main_of(pieces):
    """The piece of a Piecewise that holds for all but single values, and its clauses. Each is where its own
    condition holds and none before it does."""
    before = []
    for piece, condition in pieces.args:
        try:
            return piece, before + _clauses(condition)
        except _NotSingle:
            before += _clauses(condition, False)
    raise _NotSingle


def _clauses(condition, holds=True):
    """The clauses that say that `condition` holds, or that it does not."""
    if condition in (sympy.true, sympy.false) or _is_of_any_real(condition):
        if (condition is not sympy.false) != holds:
            raise _Never
        return []
    if isinstance(condition, sympy.Not):
        return _clauses(condition.args[0], not holds)
    if isinstance(condition, (sympy.And, sympy.Or)):
        if isinstance(condition, sympy.And) == holds:
            return [clause for part in condition.args for clause in _clauses(part, holds)]
        return _one_of(condition.args, holds)
    if not isinstance(condition, (sympy.Ne, sympy.Eq)):
        raise _NotSingle
    parts = _parts(condition.lhs - condition.rhs)
    factors = [_factors(part) for part in parts]
    is_apart = isinstance(condition, sympy.Ne) == holds
    if not all(factors) or not parts:
        # One part is 0 at no real number, or each is 0 at every one.
        if bool(parts) != is_apart:
            raise _Never
        return []
    if not is_apart:
        raise _NotSingle
    # A product is not 0 where no factor of it is.
    return [[factor] for factor in factors[0]] if len(parts) == 1 else [[sympy.Mul(*each) for each in factors]]


def _one_of(conditions, holds):
    """The one clause that says that one at least of `conditions` holds, or does not."""
    either = []
    for condition in conditions:
        try:
            own = _clauses(condition, holds)
        except _Never:
            continue
        if not own:
            return []
        if len(own) > 1:
            raise _NotSingle
        either += own[0]
    if not either:
        raise _Never
    return [either]


def _divided_by(value):
    """The clauses that say that `value` is not 0, or none where it is no polynomial."""
    try:
        return _clauses(sympy.Ne(value, 0))
    except _NotSingle:
        return []


def _is_of_any_real(condition):
    """Whether a condition is that a polynomial in names, or the logarithm of one, is above −∞ or below ∞, as SymPy
    says of a name: where a logarithm is real it is so, and where it is not a line with it is not."""
    if not isinstance(condition, (sympy.StrictLessThan, sympy.StrictGreaterThan)):
        return False
    value = condition.lts if condition.gts is sympy.oo else condition.gts if condition.lts is -sympy.oo else None
    return value is not None and (value.args[0] if isinstance(value, sympy.log) else value).is_polynomial()


def _parts(value):
    """The real and the imaginary part of a polynomial in names that are real, each that is not 0; of a logarithm,
    which is 0 where what it is of is 1, of that less 1."""
    if isinstance(value, sympy.log):
        value = value.args[0] - 1
    if not value.is_polynomial(*value.free_symbols):
        raise _NotSingle
    real = {name: sympy.Dummy(name.name, real=True) for name in value.free_symbols}
    parts = sympy.expand(value.xreplace(real)).as_real_imag()
    if any(part.has(sympy.re, sympy.im) for part in parts):
        raise _NotSingle
    back = {dummy: name for name, dummy in real.items()}
    return [part for part in (sympy.expand(part).xreplace(back) for part in parts) if part != 0]


def _factors(value):
    """The factors of a polynomial, each once, but those shown to be 0 at no real numbers."""
    return [factor for factor, _ in sympy.factor_list(value)[1] if sign(factor) is None]


def sign(value):
    """1 where `value` is shown to be above 0 whatever real numbers its names are, −1 where it is shown to be below 0,
    and None where neither is, as of one that is 0 at some. By what decide.py shows of it; and of a polynomial, by its
    having no real root, or, where it is of the second degree in one of several names, by its discriminant's being
    below 0: it is then 0 nowhere, and so on the one side of 0 that it is on with 0 for each name."""
    if value.is_number:
        return {decide.ABOVE: 1, decide.BELOW: -1}.get(decide.side(value))
    for relation, way in ((decide.GT, 1), (decide.LT, -1)):
        if decide.asks(value, relation) == []:
            return way
    names = sorted(value.free_symbols, key=lambda name: name.name)
    if not value.is_polynomial(*names) or not all(times.is_Rational for times in sympy.Poly(value, *names).coeffs()):
        return None
    if len(names) == 1:
        is_never_0 = sympy.Poly(value, *names).count_roots() == 0
    else:
        is_never_0 = any(sympy.degree(value, name) == 2 and sign(sympy.expand(sympy.discriminant(value, name))) == -1
                         for name in names)
    return sign(value.subs(dict.fromkeys(names, 0))) if is_never_0 else None


def _least(clauses):
    """The clauses, each once and in one order, without one that another says already, as a and b are not both 0
    where a + b is not, and without one of parts that are never 0 together."""
    clauses = [clause for clause in clauses if len(clause) == 1 or sign(_squares(clause)) is None]
    single = {frozenset(clause) for clause in clauses if len(clause) == 1}
    kept = single | {frozenset(clause) for clause in clauses if len(clause) > 1 and not any(
        sympy.groebner(clause, *sorted(set().union(*(part.free_symbols for part in clause)), key=str)).contains(part)
        for (part,) in single if part.free_symbols <= set().union(*(each.free_symbols for each in clause)))}
    return sorted((sorted(clause, key=sympy.default_sort_key) for clause in kept),
                  key=lambda clause: [sympy.default_sort_key(part) for part in clause])


def _has_none(value, clause):
    """Whether `value` is shown to have no value where each of a clause is 0."""
    while clause:
        first, *clause = clause
        solved = _solved(first)
        if solved is None:
            return False
        value, clause = value.subs(*solved), [part for part in (each.subs(*solved) for each in clause) if part != 0]
    return value.has(*NONE)


def _solved(part):
    """The first name a polynomial is of the first degree in, with a number before it, and what that is where the
    polynomial is 0; or None."""
    for name in sorted(part.free_symbols, key=lambda name: name.name):
        polynomial = sympy.Poly(part, name)
        if polynomial.degree() == 1 and polynomial.LC().is_number:
            return name, sympy.expand(-polynomial.nth(0) / polynomial.LC())
    return None


def _statement(clause):
    """What says that one at least of a clause is not 0: a name and what it is not, or that the sum of their squares
    is not 0."""
    if len(clause) == 1:
        solved = _solved(clause[0])
        if solved is not None:
            return ["ne", *map(write.write, solved)]
        return ["ne", write.write(clause[0]), 0]
    return ["ne", write.write(sympy.Add(*(part ** 2 for part in clause))), 0]


def _squares(clause):
    """The sum of the squares of the parts of a clause, multiplied out."""
    return sympy.expand(sympy.Add(*(part ** 2 for part in clause)))
