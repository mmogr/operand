"""The cases of equations with letters in them, one or several: where each holds, and how the others are found from one.

What an equation or a system comes to at a place is asked of who has it (`Cases.at`): systems.py works linear equations
out, and whole.py asks solve again. Each says what it finds there, and what is not to be 0 for that to be so. All else is
the same of both, and is here:

- Where a part is 0 (`Cases.where_0`) a letter of it is given by the others, or by a number: the first in the order of
  their names that is in it once with a number beside it, the real numbers at which a part of one letter is 0, or of
  a·x + b that x is −b/a, of an x with a number for b if there is one, and the places where both a and b are 0. Each is
  a place of its own, and is asked of anew.
- Two cases are one (`Cases.joined`) where a part need not be asked, as the answer where it is 0 is the one there, and
  where the cases with one part 0 are those with another 0: it is then their product that is 0.
- What is decided at a place is not said of it (`Place.factors`, `Place.not_0`), and what is not 0 is said of one letter
  where one is given (`_apart`): a ≠ −b, and not a + b ≠ 0.

No two cases hold at once, as each is under what the parts before it that have cases are not. Where a part is not shown to
be 0 at the places found alone, `is_whole` is false from then on, and the answer says that others are not given.
"""

import sympy

from . import cases, coding, decide, lengths, linear, nested, roots, rows, shared, stands, write
from .sentences import Failed

# How many times equations are worked, once for each case that a letter is put into. Two in two unknowns with six
# letters are worked 24 times, in 0.2 s. Three in three with twelve have more cases than an answer may hold.
MOST_WORKED = 40
# The most marks of what is said of a letter in a case where one is given. One of the cases of ten equations is
# a = (√520944337 − 25055)/2856 with c given by b in 150 marks, which is no answer to read.
MOST_SAID = 60
# The most operations a number is written with that is put in the place of a letter.
MOST_OPERATIONS = 12
# The most terms, times the letters and functions of them, of what is taken apart into factors. The determinant of nine
# letters has 54, and that of four equations with ten functions of two letters in them 240, which took 4 s.
MOST_FACTORED = 150
# The most quotients by letters that are made one: 1/(1 + a) + 1/(2 + a) + ... with 30 has no answer short enough to write,
# and with 100 took 20 s to be found so.
MOST_QUOTIENTS = 30


class Never(Exception):
    """Nothing holds what a place asks."""


class Place:
    """Where a case holds: the letters that are given by others or by numbers (`fixed`), what is 0 (`zeros`), what is not
    (`apart`), in the other letters, each as `_plain` has it, and the bounds of them. `path` is each part that is 0 on the
    way to it, with the letter that makes it so where that is all there is to it, and `told` what of `apart` is not said, as
    what is 0 says it."""

    def __init__(self, fixed=(), apart=(), bounds=(), path=(), zeros=(), told=()):
        self.fixed, self.apart, self.bounds = dict(fixed), dict.fromkeys(apart), tuple(bounds)
        self.path, self.zeros, self.told = path, zeros, told

    def _but(self, **changed):
        return Place(**{"fixed": self.fixed, "apart": self.apart, "bounds": self.bounds, "path": self.path, "zeros": self.zeros,
                        "told": self.told, **changed})

    def key(self):
        return frozenset(self.fixed.items()), frozenset(self.apart), frozenset(self.bounds), self.zeros

    def __eq__(self, other):
        return self.key() == other.key()

    __hash__ = None

    def put(self, value):
        """A value with what is given put in it."""
        found = value.xreplace(self.fixed)
        return found.replace(rows.OddRoot, rows.odd_root, simultaneous=False) if found.has(rows.OddRoot) else found

    def but(self, *factors):
        """The same place where each of some factors is not 0 as well."""
        return self._but(apart=[*self.apart, *factors])

    def under(self, bounds):
        """The same under some bounds as well."""
        return self._but(bounds=dict.fromkeys([*self.bounds, *bounds]))

    def past(self, part, letter, before):
        """The same with one more part that is 0 on the way to it, from where what is `before` is not."""
        return self._but(path=(*self.path, (part, letter, (*before,), (*self.apart,))))

    def without(self, step, parts):
        """The same with nothing said of a step on the way to it, or of some parts: what is not 0 is as it was before it."""
        _, letter, before, after = step
        apart = [*self.apart] if {*after} - {*self.apart} else [*before, *(one for one in self.apart if one not in after)]
        return self._but(fixed={one: value for one, value in self.fixed.items() if one != letter}, apart=[
            one for one in apart if one not in parts])

    def where_product(self, parts, places):
        """The same where the product of some parts is 0, each of which is at one of some places."""
        left = [value for value in map(self.put, parts) if value.free_symbols]
        told = [one for one in self.apart if all(one in there.told or Place(there.fixed).is_told(one) for there in places)]
        return self._but(zeros=(*self.zeros, sympy.Mul(*left)), told=told)

    def is_told(self, value):
        """Whether a value is shown never to be 0 here."""
        try:
            return not self.factors(value)
        except (Never, Failed):
            return False

    def giving(self, letter, value):
        """The same where a letter is `value`; Never where that is not real, or something not to be 0 is, or a bound fails."""
        if _is_never_real(value, self):
            raise Never
        if decide.is_unsaid(self.bounds):
            raise Failed("could-not-do-this")
        found = Place({letter: value})
        fixed = {one: cancelled(found.put(other)) for one, other in self.fixed.items()}
        # One that is a number now is written as one: −6, and not (−2250 − 600√14)/(375 + 100√14).
        fixed = {one: other if other.free_symbols else short(other) for one, other in fixed.items()}
        if any(cancelled(found.put(need)) == 0 for other in self.fixed.values() for need in stands.needs_of(other)):
            # q is 1/ln p nowhere at p = 0, where that has no value.
            raise Never
        bounds = decide.both(*(decide.asks(found.put(one.value), *one[1:]) for one in self.bounds))
        if bounds is None:
            raise Never
        # What has no value there, as c + ln x has none where x is 0, is not 0.
        apart = [one for one in self.apart if not found.put(one).has(*decide.NO_VALUE)]
        return self._but(fixed={**fixed, letter: value}, apart=[part for one in apart for part in found.factors(one)], bounds=bounds)

    def factors(self, value):
        """The factors of a value that are not shown never to be 0 here: with each not 0, neither is it. Never where it
        is 0, and Failed where that is not shown of a number."""
        over = _over(self.put(value))
        if over.has(*decide.NO_VALUE):
            raise Failed("could-not-do-this")
        over = _told(over)
        if not over.free_symbols:
            is_zero = decide.is_zero(over)
            if is_zero is None:
                raise Failed("could-not-do-this")
            if is_zero:
                raise Never
            return []
        found = [one for factor in _multiplied(over) if factor.free_symbols for one in _undone(factor)]
        return [one for one in dict.fromkeys(map(_plain, found)) if one not in self.apart and not _is_never_0(one)]

    def not_0(self):
        """What is said not to be 0: not d where x is −1/d, nor what is no real number here, as q + ln p is none where p ≤ 0."""
        divided = [need for value in self.fixed.values() for need in stands.needs_of(value)]
        return [factor for factor in self.apart if factor not in self.told and not stands.is_none_at(divided, factor)
                and not _is_never_real(factor, self)]

    def where(self):
        """What the place asks, as cases.py takes it, or None where that is not written: the letters given, what is 0, the
        bounds, and what is not 0."""
        given = [["eq", coding.Name(letter.name), write.write(value, True)] for letter, value in self.fixed.items()]
        given += [["eq", write.write(min(sympy.expand(value), value, key=sympy.count_ops), True), 0] for value in self.zeros]
        apart = _few(self.not_0(), cases.MOST_STATEMENTS - len(given) - len(self.bounds))
        asked = [*self.bounds, *(one for factor in apart for one in _apart(factor))]
        said = [*stands.sentence(asked, cases.MOST_STATEMENTS)]
        if any(isinstance(one, coding.Name) for one in said):
            said = [["some", *sorted(said)]] if self.bounds else [
                [relation, write.write(value, True), write.write(bound, True)] for value, relation, bound in asked]
        said = [[one[0], begun_with_more(one[1]), one[2]] if one[0] == decide.NE else one for one in said]
        is_long = self.fixed and not all(map(_is_read, apart))
        return None if is_long or len(given + said) > cases.MOST_STATEMENTS or given and self.bounds and said[0][0] == "some" else given + said


def _with_fewest(value):
    """What a letter is, in the fewest operations: (b + 1)⁷ and not its eight terms."""
    if not value.free_symbols or not decide.is_short(value):
        return short(value)
    return min(value, sympy.powsimp(value), sympy.factor(value), key=sympy.count_ops)


def _is_read(value):
    """Whether what is said of a letter is short enough that anybody reads it."""
    # What has that many operations has more marks, and to write one of thousands took 10 s.
    return sympy.count_ops(value) <= 4 * MOST_SAID and (lengths.of(value) or (0, MOST_SAID + 1))[1] <= MOST_SAID


def _few(factors, most):
    """What is not to be 0, no more than `most`: past that the letters that are each not 0 are said to be so in one, as
    a·b·c ≠ 0, and where that is not enough all of them are."""
    for those in ([], [factor for factor in factors if factor.is_Symbol], factors):
        found = [factor for factor in factors if factor not in those] + [sympy.Mul(*those, evaluate=False)] * bool(those)
        if len(found) <= most:
            break
    return found


def _apart(factor):
    """What says that a factor is not 0."""
    if factor.is_Mul and all(one.free_symbols for one in factor.args):
        return [decide.Asked(factor, decide.NE)]
    whole = _over(factor)
    number, rest = whole.as_independent(*factor.free_symbols, as_Add=True)
    if not rest.is_Add and rest.could_extract_minus_sign():
        number, rest = -number, -rest
    # a² is not 2, and a² − 3a + 1 is not 0.
    said = decide.Asked(whole, decide.NE) if rest.is_Add else decide.Asked(rest, decide.NE, -number)
    given = [decide.Asked(letter, decide.NE, _with_fewest(value)) for letter, value in (decide.where_0(whole) or {}).items()]
    # That of one letter is said as it stands where that alone is narrow enough to be.
    return given if given and (stands.is_narrow(given[0]) or not stands.is_narrow(said)) else [said]


class Cases:
    """The cases of equations as they are found: `said` is each place with its answer, and `is_whole` whether they are all.
    Who has the equations says what they come to (`at`), and when two answers are one (`is_the_same`)."""

    def __init__(self, open=(), is_plain=False):
        self.is_whole, self.is_past, self.said, self.count = True, False, [], 0
        # The letters that nothing is said of at one number, and whether only a letter that is given by one is put in.
        self.open, self.is_plain, self.places = {*open}, is_plain, {}

    def work(self, place):
        """Works the equations out at a place, and at each where a part that is not to be 0 is. What fails in one that is
        not the whole is left out."""
        self.count += 1
        if self.count > MOST_WORKED or len(self.said) >= cases.MOST_CASES:
            self.is_whole, self.is_past = False, True
            return
        try:
            place, factors = self.at(place)
        except Failed:
            if not place.fixed:
                raise
            self.is_whole = False
            return
        # Those that are 0 at places not all found come last, as what is 0 there is left out of what comes after.
        for factor in sorted(factors, key=lambda one: not self.where_0(one, place)[1]):
            count = len(self.said)
            for one in self.past_0(factor, place):
                self.work(one)
            # Where nothing is said of where it is 0, that is still to be found of what comes after.
            place = place.but(factor) if len(self.said) > count else place

    def past_0(self, factor, place):
        """The places in one at which a factor is 0, each with that on the way to it."""
        there = self.found_where_0(factor, place)
        is_one = len(there) == 1 and self.where_0(factor, place)[1]
        return [one.past(factor, *(one.fixed.keys() - place.fixed) if is_one else (None,), place.apart) for one in there]

    def where_0(self, value, place):
        """The places in one at which a value is 0, no two of which hold at once, and whether they are all."""
        key = value, place.key()
        if key not in self.places:
            whole, self.is_whole = self.is_whole, True
            self.places[key] = self._where_0(value, place), self.is_whole
            self.is_whole = whole
        return self.places[key]

    def found_where_0(self, value, place):
        """The places alone. `is_whole` is false from then on where some are left out."""
        found, is_all = self.where_0(value, place)
        self.is_whole = self.is_whole and is_all
        return found

    def _where_0(self, value, place):
        found = []
        try:
            for factor in place.factors(value):
                found += self._fixed(factor, place)
                place = place.but(factor)
        except Never:
            return [place]
        except Failed:
            self.is_whole = False
        return found

    def _fixed(self, factor, place):
        """The same of one factor: a letter that is in it is given by the others."""
        letters = _letters(factor)
        if not self.open.isdisjoint(letters):
            # What a template comes to is not shown at one number for a letter in it.
            self.is_whole = False
            return []
        given = decide.where_0(factor)
        if given:
            return self._giving(place, [(letter, _with_fewest(value)) for letter, value in given.items()])
        if len(letters) == 1:
            found = _real_roots(factor, letters[0])
            if found is not None:
                return self._giving(place, [(letters[0], root) for root in found])
        found = [(bool(one.nth(0).free_symbols), sympy.count_ops(one.LC()), str(letter), letter, one)
                 for letter in letters for one in [_polynomial(factor, letter)] if one is not None and one.degree() == 1]
        if not found or self.is_plain:
            self.is_whole = False
            return []
        # a·x + b is 0 where a is not 0 and x is −b/a, and where both a and b are 0.
        *_, letter, polynomial = min(found)
        times, rest = polynomial.LC(), polynomial.nth(0)
        return self._giving(place.but(*place.factors(times)), [(letter, cancelled(-rest / times))]) + [
            there for one in self.found_where_0(times, place) for there in self.found_where_0(rest, one)]

    def _giving(self, place, those):
        found = []
        for letter, value in those:
            try:
                there = place.giving(letter, value)
                if not all(map(_is_read, there.fixed.values())):
                    raise Failed("too-large")
                found.append(there)
            except Never:
                pass
            except (Failed, rows.Declined):
                self.is_whole = False
        return found

    def joined(self):
        """The cases found, each two that are one as one."""
        said, is_changed = self.said, True
        while is_changed:
            is_changed = False
            for place, answer in said:
                gone = next(filter(None, (self._others(place, answer, factor, said) for factor in place.apart)), None)
                if gone:
                    wider, keys = gone
                    said = [(wider, answer) if one is place else (one, its) for one, its in said if one is place or one.key() not in keys]
                    is_changed = True
                    break
        said = _with_products(said)
        # A case that says q ≠ −ln p says nothing of p = 0, where that has no value.
        self.is_whole = self.is_whole and not any(self.where_0(need, place) != ([], True) for place, _ in said
                                                  for one in place.not_0() for need in stands.needs_of(one) if need.free_symbols)
        return said

    def _others(self, place, answer, factor, said):
        """A place with a factor that need not be asked not to be 0 left out, and the places that are in it then, where the
        answer at each of those at which the factor is 0 is the same; or None."""
        wider = place._but(apart=[one for one in place.apart if one != factor])
        there, is_all = self.where_0(factor, wider)
        keys = {one.key() for one in there}
        others = [(other, its) for other, its in said if other.key() in keys]
        if there and is_all and len(others) == len(there) and all(self.is_the_same(answer, other, its) for other, its in others):
            return wider, keys
        return None


def _is_never_real(value, place):
    """Whether a value is shown to be a real number nowhere in a place, as 1/(2b + i) is none, and ln p where p ≤ 0."""
    if not value.free_symbols:
        return decide.side(value) == decide.NOT_REAL
    asked = decide.real_where(value, known=place.bounds) if place.bounds else []
    asked = asked and decide.both(*(decide.asks(cancelled(one.value), *one[1:]) for one in asked))
    if asked is None or decide.is_never([*place.bounds, *asked]):
        return True
    if not value.has(sympy.I) or not decide.is_short(value):
        return False
    real = {name: sympy.Dummy(real=True) for name in value.free_symbols}
    past = sympy.factor(sympy.im(sympy.expand_complex(value.xreplace(real)))).xreplace({one: name for name, one in real.items()})
    try:
        return not place.factors(past)
    except Never:
        return False


def _with_products(said, depth=0):
    """The cases, with those of parts beside one another that are the same but for which part is 0 as those where their
    product is. x·ln x is not 0 where x is 0, as it has no value, so of such parts none is made."""
    ways, given, groups = {}, [], []
    for place, answer in said:
        if len(place.path) > depth:
            ways.setdefault(place.path[depth], []).append((place, answer))
        else:
            given.append((place, answer))
    for step, its in ways.items():
        its = _with_products(its, depth + 1)
        if step[1] is None or stands.needs_of(step[0]):
            groups.append(([step[0]], None, [its]))
        elif groups and groups[-1][1] == _bare(its, step, groups[-1][0]):
            groups[-1][0].append(step[0])
            groups[-1][2].append(its)
        else:
            groups.append(([step[0]], _bare(its, step, ()), [its]))
    for parts, bare, those in groups:
        given += those[0] if len(parts) == 1 else [
            (place.where_product(parts, [there for there, _ in ways]), answer) for (place, answer), ways in zip(bare, zip(*those))]
    return given


def _bare(its, step, parts):
    return [(place.without(step, parts), answer) for place, answer in its]


def _told(value):
    """A value, multiplied out, with each number that a letter in it is times told from 0, and left out where it is 0: at
    a = 1 it is a − 1 that is 0 of (sin 2 − 2·sin 1·cos 1)a² + a − 1."""
    letters = _letters(value)
    polynomial = _polynomial(value, *letters) if letters else None
    if not letters or polynomial is not None and all(times.is_Rational for times in polynomial.coeffs()):
        return value
    kinds = linear.Kinds([value], letters)
    told = shared.at_its_least(kinds.value(kinds.told(kinds.quotient(value)[0])))
    # ln 4 stays as it was typed where all of them are told.
    return value if sympy.expand(told - value) == 0 else told


def _multiplied(value):
    """What is multiplied together in a value, as far as that is worked out: where it is not, that the whole is not 0 says
    the same."""
    pieces = {part for part in sympy.preorder_traversal(value) if part.is_Symbol or part.is_Function}
    if len(sympy.Add.make_args(value)) * len(pieces) > MOST_FACTORED or decide.degree(value) > decide.limits.MOST_MULTIPLIED:
        return [value]
    # SymPy makes ln 4 2·ln 2 as it does this, and where that is the one logarithm of a number it stays as it was typed.
    those = [part for part in value.atoms(sympy.log) if not part.free_symbols]
    named = {part: sympy.Dummy() for part in those if len(those) == 1}
    back = {one: part for part, one in named.items()}
    try:
        if not shared.is_small(value):
            return [value]
        found = [(factor.xreplace(back), count) for factor, count in shared.factor_list(value.xreplace(named))[1]]
    except sympy.PolynomialError:
        # SymPy has no factors of 2^a, which it reads as a power of 2 to no whole number.
        parts = sympy.Mul.make_args(sympy.factor_terms(value))
        return [part.base if part.is_Pow and part.exp.is_Integer else part for part in parts]
    # That √(R² − Z²) is not 0 says that R² − Z² is not, which has factors.
    return [one for factor, count in found for one in (
        _multiplied(factor) if isinstance(count, sympy.Rational) and count.q > 1 else [factor])]


def _undone(factor):
    """A factor, or what are each not 0 where a function of the letters is not something: ln a + 1 is not 0 where a is not
    1/e."""
    if _polynomial(factor, *_letters(factor)) is not None:
        return [factor]
    try:
        shown = decide.asks(factor, decide.NE)
    except rows.Declined:
        return [factor]
    if shown is None:
        raise Never
    return [one.value - one.bound for one in shown] if all(one.relation == decide.NE for one in shown) else [factor]


def _over(value):
    """The upper part of a value as one quotient, multiplied out, but for a number that is not 0. too-large where it is of
    more quotients than an answer has room for."""
    if sum(1 for part in value.atoms(sympy.Pow) if part.free_symbols and part.exp.is_negative) > MOST_QUOTIENTS:
        raise Failed("too-large")
    return shared.at_its_least(shared.by_symbols(lambda whole: sympy.expand(sympy.fraction(sympy.together(whole))[0], log=False), value)) \
        if value.free_symbols else value


def with_no_root_below(value):
    """A number with no root divided by, where it is short and its roots are square ones: what that takes doubles with each
    root, and radsimp does not end for 1/(1 + √2 + ∛2)."""
    return sympy.radsimp(value) if decide.is_short(value) and has_square_roots_alone(value) else value


def has_square_roots_alone(value):
    # e^(1/3) is a root of e, and is no Pow of SymPy's.
    return all(power.exp.q <= 2 for power in value.atoms(sympy.Pow, sympy.exp) if power.exp.is_Rational)


def cancelled(value):
    if value.free_symbols:
        return shared.by_symbols(sympy.cancel, value)
    # A long number with e^(−0.5) in it is not multiplied out, which took 10 s: nobody would read it.
    return value if sympy.count_ops(value) > 4 * MOST_SAID and shared.Shared([value]) else sympy.expand(value)


def _letters(value):
    return sorted(value.free_symbols, key=str)


def _polynomial(value, *letters):
    """A value as a polynomial in some letters, or None where it is none."""
    powers, below = shared.Shared([value]), {}
    if powers:
        # One symbol for each sum of such powers that is divided by, or each step is a quotient cancelled.
        value = powers.put(value)
        below = {part: sympy.Dummy() for part in sorted(value.atoms(sympy.Pow), key=str)
                 if part.exp.is_negative and part.base.is_Add and all(one in powers for one in part.free_symbols)}
        value = value.xreplace(below)
    try:
        found = sympy.Poly(value, *letters)
    except sympy.PolynomialError:
        return None
    found = _WithPowers(found, powers, below) if powers else found
    return None if any(times.has(*letters) for times in found.coeffs()) else found


class _WithPowers:
    """A polynomial whose coefficients have symbols for powers to decimals in them, read with the powers in their places.
    SymPy's own with those for coefficients cancels each again, with e^(−0.693) as a 693rd power."""

    def __init__(self, polynomial, powers, below):
        self._of, self.gens = polynomial, polynomial.gens
        self._powers, self._below = powers, {symbol: powers.back(part) for part, symbol in below.items()}

    def _back(self, times):
        return sympy.expand(self._powers.back(times)).xreplace(self._below)

    def degree(self):
        return self._of.degree()

    def terms(self):
        return [(counts, self._back(times)) for counts, times in self._of.terms()]

    def coeffs(self):
        return list(map(self._back, self._of.coeffs()))

    def all_coeffs(self):
        return list(map(self._back, self._of.all_coeffs()))

    def nth(self, *counts):
        return self._back(self._of.nth(*counts))

    def LC(self):
        return self._back(self._of.LC())


def _plain(factor):
    """A factor times the number that makes its first term have none, so that one thing is said one way."""
    found = _polynomial(factor, *_letters(factor))
    if found is None:
        return -factor if factor.could_extract_minus_sign() else factor
    first = found.LC()
    if first.is_Rational:
        return sympy.expand(factor / first, log=False)
    return sympy.Add(*(with_no_root_below(times / first) * sympy.Mul(*(one ** count for one, count in zip(found.gens, counts)))
                       for counts, times in found.terms()))


def _real_roots(factor, letter):
    """The real numbers at which a polynomial in one letter is 0, or None where not all of them are written."""
    found = _polynomial(factor, letter)
    if found is None or found.degree() > decide.limits.MOST_MULTIPLIED:
        return None
    if found.degree() == 2:
        first, second, third = found.all_coeffs()
        under = sympy.expand(second ** 2 - 4 * first * third)
        ways = {decide.ABOVE: (1, -1), decide.BELOW: (), decide.ZERO: (0,)}.get(decide.side(under))
        return None if ways is None else [short(sympy.expand((way * sympy.sqrt(under) - second) / (2 * first))) for way in ways]
    if all(times.is_Rational for times in found.all_coeffs()):
        if found.count_roots() == 0:
            return []
    elif len(found.terms()) > 2 and found.degree() > 2 and not roots.is_a_moved_power(factor, letter):
        # The formula for a cubic with 2^0.9 in it takes 2 s, and with e^(−0.693) minutes, and gives no number to read.
        return None
    if shared.Shared([factor]) and len(found.terms()) <= 2:
        listed = _of_a_power(short(sympy.expand(-found.nth(0) / found.LC())), found.degree())
    else:
        listed = roots.written_in_full(factor, letter, real=True)
    listed = listed and [root for root in listed if decide.side(root) != decide.NOT_REAL]
    return listed if listed and all(sympy.count_ops(root) <= MOST_OPERATIONS for root in listed) else None


def _of_a_power(number, count):
    """The real numbers whose power to a whole count is a number, or None where its sign is not told."""
    if count == 1:
        return [number]
    way = {decide.ABOVE: 1, decide.BELOW: -1}.get(decide.side(number))
    root = way and way * sympy.root(way * number, count)
    return root and ([root] if count % 2 else [root, -root] if way > 0 else [])


def _is_never_0(factor):
    """Whether a factor is shown to be 0 at no real values of its letters."""
    if decide.holds(decide.Asked(factor, decide.NE)):
        return True
    letters = _letters(factor)
    return len(letters) == 1 and _polynomial(factor, *letters) is not None and _real_roots(factor, letters[0]) == []


def short(value):
    """An expression the shortest of a few ways it is written."""
    if value.is_Rational or not decide.is_short(value):
        return value
    ways = [value, sympy.powsimp(value), *([nested.plain(value)] if has_square_roots_alone(value) else [])]
    if value.free_symbols:
        ways.append(shared.by_symbols(sympy.factor, value))
    else:
        ways += [_with_one_logarithm(value), shared.by_symbols(sympy.together, value), with_no_root_below(value)]
    return lengths.shortest(ways) or value


def _with_one_logarithm(value):
    """A number with the logarithms of fractions in it as one: ln 2 + ln(3)/2 is ln(12)/2."""
    counts = {}
    for term in sympy.Add.make_args(value):
        times, rest = term.as_coeff_Mul()
        if isinstance(rest, sympy.log) and rest.args[0].is_Rational:
            counts[rest.args[0]] = times
    if len(counts) < 2:
        return value
    under = sympy.ilcm(*(times.q for times in counts.values()))
    if any(abs(times * under) > MOST_OPERATIONS for times in counts.values()):
        return value
    others = value - sympy.Add(*(times * sympy.log(of) for of, times in counts.items()))
    return others + sympy.log(sympy.Mul(*(of ** (times * under) for of, times in counts.items()))) / under


def begun_with_more(part):
    """A structure with what is taken away in each sum in it after the first term that is not: 4 − t/2."""
    if not isinstance(part, list) or part[0] == "constant":
        return part
    head, *parts = part
    parts = [begun_with_more(item) for item in parts]
    first = next((place for place, term in enumerate(parts) if not _is_less(term)), 0) if head == "add" else 0
    return [head, parts[first], *parts[:first], *parts[first + 1:]]


def _is_less(term):
    return isinstance(term, int) and term < 0 or isinstance(term, list) and term[0] in ("mul", "div") and _is_less(term[1])
