"""What solve's method (inner.py) asks of a number, or of an expression in names, in one place. Each
question has three answers: shown to be so, shown not to be, and None where neither is shown.

- Is this number 0 (`is_zero`)? Not, once its decimals are past NEAR. Otherwise it is 0 only where an exact
  test shows it (check.py, surds.py), and the test is asked only of a number within limits.MOST_OPERATIONS
  that holds no root of a polynomial that is only isolated and no root of a number that is not real. An
  expression in names is 0 where it is 0 whatever they are.
- Is it real, and on which side of 0 (`side`)? By its decimals where they are past NEAR. It is real
  where they have no imaginary part at all, and where that part is not told from 0, by what SymPy knows of
  the number or by the exact test.
- Is this expression real at every real value of its names (`is_real_valued`), and otherwise where
  (`real_where`)? By what it is made of alone, and never by trying values. What a function or a power asks to
  be real is in its record (`rows.needed`), which this module and that one each read of the other only when
  asked.
- Is an expression in names ever below 0 (`always`, `is_never_below_0`)? No other module has a rule of its own
  for that. What SymPy says of one part by itself, as that a name is above 0, is asked of SymPy.
- Does a statement of an expression in names hold at every real value of them (`holds`)? By what SymPy
  knows of the expression where its names are real numbers, and never by trying values. And what does it
  come to, written the shortest (`asks`)? To statements that hold at the same real values and no other, by
  what is so at every one: a root is real where what is under it is not below 0, a logarithm where it is
  above, what rises throughout is undone, and a square is never below 0. A rule that is not there leaves
  the statement as it is.
- What do several come to together (`joined`)? One that follows from another is left out, and two bounds of
  one thing are one chain. That they never hold together (`is_never`) and that one of two lists always does
  (`is_one_shown`) are shown by the same rules.
- Is a decimal of a working told from 0 (`is_nothing`)? Beside the sizes of the terms it is the sum of,
  so that nothing turns on how large or small the numbers of an equation are. And is it on a cut
  (`is_on`)? Every figure for how near is near is here.
"""

import sympy

from . import check, decimals, limits, rows, shared

# How near 0 a part of a number is not to be told from it by its decimals, beside the number where that
# is past 1; and the digits they are worked out to.
NEAR = sympy.Rational(1, 10**25)
DIGITS = 45
ABOVE, BELOW, ZERO, NOT_REAL = "above", "below", "zero", "not real"
NO_VALUE = (sympy.nan, sympy.zoo, sympy.oo, -sympy.oo)
# The points drawn for the names: an expression in them is tried at as many, to show that it is not 0 at
# every one, and so is an equation, for a root (stands.py).
POINTS = 3
# The digits a root that is only isolated is worked out to, which are more than any working asks for.
ISOLATED = 150
# The digits of the two workings of what an equation comes to at a candidate (stands.py), and how near
# a whole number a count of turns that a working gives is one (rewrites.py).
WORKINGS = (60, 120)
APART = sympy.Rational(1, 10**20)
# The decimals worked out in one asking, by the number and the digits, or by the isolated root; and what
# each statement asked in it came to, and was shown to be.
_NEAR, _ASKED, _SHOWN = {}, {}, {}


def near(number, digits=DIGITS):
    """The decimals of a number, or None where it has no value, or holds e to a power too large to work
    out. They are kept for the asking they are worked out in (`forget`), and those of a root that is isolated
    are worked out once, to more digits than any working asks for."""
    key = (number, digits)
    if key not in _NEAR and any(_is_past(power.args[0]) for power in number.atoms(sympy.exp)):
        _NEAR[key] = None
    if key not in _NEAR:
        roots = number.atoms(decimals.Isolated)
        for root in roots:
            if root not in _NEAR:
                _NEAR[root] = decimals.worked(root, ISOLATED)
        found = sympy.N(number.xreplace({root: _NEAR[root] for root in roots}), digits)
        _NEAR[key] = found if found.is_number and not found.has(*NO_VALUE) else None
    return _NEAR[key]


def _is_past(exponent):
    """Whether e to an exponent is one whose decimals are not asked for (limits.MOST_EXPONENT)."""
    found = near(exponent)
    return found is None or abs(found) > limits.MOST_EXPONENT


def forget():
    """Drops what is kept, before an asking and after it, so that nothing outlives its request."""
    _NEAR.clear()
    _ASKED.clear()
    _SHOWN.clear()


def size(number):
    """The size of a decimal, which SymPy takes a hundred times as long to work out of one that is not real."""
    real, imaginary = number.as_real_imag()
    return abs(real) if imaginary == 0 else sympy.sqrt(real ** 2 + imaginary ** 2)


def is_small(part, beside=sympy.S.One):
    """Whether a decimal is not told from 0, beside another."""
    return bool(size(part) <= NEAR * max(1, size(beside)))


def is_nothing(part, digits, beside=sympy.S.One):
    """Whether a decimal of a working to `digits` is not told from 0: it is a sum, and is within half the
    digits of the sizes of its terms, added up (`beside`), where the rounding of the working is in their
    last digits. So nothing turns on how large or small the numbers of an equation are."""
    return bool(size(part) <= sympy.Float(10) ** -(digits // 2) * size(beside))


def is_on(inside, digits, axis, low, high):
    """Whether a decimal of a working is on an axis (0 the real one, 1 the imaginary one), or not told
    from it, and there not strictly between `low` and `high`: on a cut that runs along the axis outside
    them, or beside it."""
    along, across = inside.as_real_imag()[::-1 if axis else 1]
    edge = sympy.Float(10) ** -(digits // 2) * size(inside)
    return is_nothing(across, digits, inside) and not low + edge < along < high - edge


def is_zero(value):
    """Whether a number is 0, or an expression in names is 0 whatever they are."""
    if value.is_Rational:
        return value == 0
    if value.free_symbols:
        return _is_zero_in_general(value)
    found = near(value)
    if found is None:
        return None
    if not is_small(found):
        return False
    # How small a number is says nothing of whether it is 0: 6.626/10³⁴ is told from it by its own digits, where they
    # are the same worked out to twice as many. Those of what is 0 are what a working rounds to, and are not.
    if found != 0 and is_nothing(decimals.worked(value, 2 * DIGITS) - found, DIGITS, found) and decimals.is_told_from_0(value):
        return False
    try:
        return True if _is_asked_exactly(value) and check.is_small_and_zero(value) else None
    except NotImplementedError:
        # SymPy has no way with some numbers, and says so as it is asked whether one is 0: of
        # tanh(1 + ⁵√(−1)·e^(4πi/5)), which is tanh 0, it does. Nothing is shown of such a number.
        return None


def _is_asked_exactly(value):
    """Whether a number is one that an exact test is given (limits.py)."""
    if value.has(decimals.Isolated, sympy.re, sympy.im) or sympy.count_ops(value) > limits.MOST_OPERATIONS:
        # A real or an imaginary part that SymPy does not work out is one that it shows nothing of.
        return False
    return not any(part.exp.is_Rational and not part.exp.is_Integer and part.base.is_real is not True
                   for part in value.atoms(sympy.Pow))


def _is_zero_in_general(value):
    """Of an expression in names: False where it is not 0 at a point, where only decimals of it are worked
    out (stands.AtPoint), and True where SymPy makes it 0, which it is asked of what is short. A decimal is told
    from 0 beside the sizes of its terms alone, as a/5⁴⁸ and a³⁶⁰·b are near 0 at any point drawn, and are not 0."""
    value = rows.reduced(value)
    if not value.free_symbols:
        return is_zero(value)
    # Asked for here, as that module reads this one as it is loaded.
    from . import stands
    points, names = check.Points(check.SEED), sorted(value.free_symbols, key=lambda name: name.name)
    for _ in range(POINTS):
        found = stands.at_point(value, {name: points.draw() for name in names}, True)
        if found is not None and not is_nothing(found[0], WORKINGS[0], found[1]):
            return False
    if sympy.count_ops(value) > limits.MOST_SIMPLIFIED:
        return None
    return True if check.simplified_to_zero(value) else None


def side(number):
    """ABOVE or BELOW for a number shown to be real and on that side of 0, ZERO for one shown to be 0,
    NOT_REAL for one shown not to be real, and None where none is shown."""
    found = near(number)
    if found is None:
        return None
    real, imaginary = found.as_real_imag()
    if imaginary != 0:
        # Decimals with no imaginary part at all are of a number that is real by what it is made of.
        if not is_small(imaginary, found):
            return NOT_REAL
        if number.is_real is not True:
            is_real = is_zero(sympy.im(number))
            if not is_real:
                return None if is_real is None else NOT_REAL
    if not is_small(real):
        return ABOVE if real > 0 else BELOW
    is_0 = is_zero(number)
    if is_0 is not False:
        return ZERO if is_0 else None
    return {1: ABOVE, -1: BELOW}.get(decimals.sign(number)[0])


class Asked(tuple):
    """A statement that a value with names in it is to meet: the value, how it is to stand to a number, `bound`,
    and that number. It is false where the value is no real number, but NE, which is false where the value is
    the bound alone. One that is UNSAID is to hold too, and nothing writes it: whether it does is seen at a
    point."""
    value, relation, bound = (property(lambda one, place=place: one[place]) for place in range(3))

    def __new__(cls, value, relation, bound=sympy.S.Zero):
        return super().__new__(cls, (value, relation, bound))

    def related(self, relation):
        """The same value and bound with another relation between them."""
        return Asked(self.value, relation, self.bound)


GE, GT, LE, LT, NE, UNSAID = "ge", "gt", "le", "lt", "ne", "unsaid"
RELATIONS = {GE: sympy.Ge, GT: sympy.Gt, LE: sympy.Le, LT: sympy.Lt, NE: sympy.Ne}
SIDES = {GE: (ABOVE, ZERO), GT: (ABOVE,), LE: (BELOW, ZERO), LT: (BELOW,), NE: (ABOVE, BELOW, NOT_REAL)}
# The functions that are real of what is real and rise with it throughout, what undoes each, and the number
# past which it never is.
RISING = {sympy.sinh: (sympy.asinh, None), sympy.tanh: (sympy.atanh, sympy.S.One),
          sympy.asinh: (sympy.sinh, None), sympy.atan: (sympy.tan, sympy.pi / 2)}
# What a bound is taken times, for another to follow from it.
TIMES = sympy.S.Half, sympy.S.One, sympy.Integer(2)
# A relation turned round; with its bound no longer one of the values; and with it one of them.
MIRRORED, STRICT, LOOSE = {GE: LE, GT: LT, LE: GE, LT: GT}, {GE: GT, LE: LT}, {GT: GE, LT: LE}


def holds(one):
    """Whether a statement is so at every real value of the names at which its value has one: True, False
    where it is so at none of them, and None where SymPy shows neither with each name a real number. It
    is a proof or nothing: no value is tried. It is kept for the asking."""
    if one not in _SHOWN:
        _SHOWN[one] = _holds(one)
    return _SHOWN[one]


def _holds(one):
    if one.relation == UNSAID or not is_short(one.value) or is_long_to_build(one.value):
        return None
    # A name of a part's own (`_with_named`) is real, and may be known not to be below 0.
    real = {name: sympy.Dummy(real=True) for name in one.value.free_symbols if not name.is_real}
    try:
        found = RELATIONS[one.relation](one.value.xreplace(real), one.bound)
    except TypeError:
        # SymPy puts in no order what it takes not to be real, and it takes i·⁴√a so, which is 0 where a is.
        return None
    return True if found is sympy.S.true else False if found is sympy.S.false else None


def is_long_to_build(value, are_named=False):
    """Whether a sinh, cosh or tanh in a value is of what is not shown to be real and is past limits.MOST_PARTED:
    SymPy looks for the parts of that as it builds what it is in, for over 20 s of sinh⁻¹(sinh w), w of 20 operations.
    With the names as they are (`are_named`), and not as real numbers, nothing with one in it is shown to be to it.
    The parts of a number of times a logarithm are found at once."""
    def is_logarithm(part):
        named = [factor for factor in sympy.Mul.make_args(part) if factor.free_symbols]
        return isinstance(part, sympy.log) or part.is_Mul and len(named) == 1 and is_logarithm(named[0])
    return any(sympy.count_ops(part.args[0]) > limits.MOST_PARTED and not is_logarithm(part.args[0])
               and (are_named or real_where(part.args[0]) != [])
               for part in value.atoms(sympy.sinh, sympy.cosh, sympy.tanh))


def is_unsaid(those):
    """Whether one of some statements is what nothing writes."""
    return any(one.relation == UNSAID for one in those or ())


def is_short(part):
    """Whether an expression in names is one that is factored, divided or written another way: within
    limits.MOST_OPERATIONS, and within limits.MOST_MULTIPLIED in its degree multiplied out."""
    return sympy.count_ops(part) <= limits.MOST_OPERATIONS and degree(part) <= limits.MOST_MULTIPLIED


def degree(part):
    """The degree of an expression multiplied out, or of what is inside a function in it, or a root where that is
    more than limits.MOST_MULTIPLIED: √(c¹²) is of degree 6."""
    if part.is_Pow and part.exp.is_Rational:
        under = degree(part.base)
        return under if under > limits.MOST_MULTIPLIED and part.exp.q > 1 else int(sympy.ceiling(abs(part.exp) * under))
    inside = [degree(item) for item in part.args]
    return sum(inside) if part.is_Mul else max(inside, default=int(part.is_Symbol))


def both(*those):
    """The statements of several lists, each once: None, which is what never holds, where one is that."""
    return None if None in those else list(dict.fromkeys(one for each in those for one in each))


def asks(value, relation, bound=sympy.S.Zero):
    """What a statement comes to, written the shortest: statements that all hold wherever it does and nowhere
    else, none where it is shown to hold at every real value of the names, and None where it is shown to
    hold at none. Each step is one that is the same at every one of them. It is kept for the asking."""
    one = Asked(value, relation, bound)
    if one not in _ASKED:
        # Two ways of writing one statement may each come to the other: one asked again on the way stands.
        _ASKED[one] = [one]
        found = _asks(one)
        parts = [part for part in value.atoms(rows.OddRoot, sympy.Pow) if part != value and part.free_symbols
                 and (not part.is_Pow or part.exp.is_Rational and part.exp.q % 2 == 0)
                 and real_where(part) == []] if found == [one] and not is_long_to_build(value) else []
        _ASKED[one] = _with_named(one, parts) if parts else found
    return _ASKED[one]


def _with_named(one, parts):
    """What a statement comes to with each of some parts that are real a name of its own, as √(t² − 1) + t ≥ 1 is
    t ≥ 1: what holds at every real t holds at each that the part is."""
    # The innermost, as √(√c + 1) is no number of its own beside √c, and where they show nothing the outermost.
    inner = [part for part in parts if not any(part != other and part.has(other) for other in parts)]
    outer = [part for part in parts if not any(part != other and other.has(part) for other in parts)]
    found = _with_each_named(one, inner)
    return found if found != [one] or set(inner) == set(outer) else _with_each_named(one, outer)


def _with_each_named(one, parts):
    """The same, of parts none of which is in another."""
    names, back = {}, {}
    for under in dict.fromkeys(part.base for part in parts if part.is_Pow):
        # The even roots of one thing are powers of one of them, which is not below 0.
        counts = [part.exp for part in parts if part.is_Pow and part.base == under]
        index, name = sympy.ilcm(1, *(count.q for count in counts)), sympy.Dummy(nonnegative=True)
        names[under] = name ** index
        names.update((under ** count, name ** (count * index)) for count in counts)
        back[name] = under ** sympy.Rational(1, index)
    for part in parts:
        if not part.is_Pow:
            names[part] = sympy.Dummy(real=True)
            back[names[part]] = part
    named = Asked(one.value.xreplace(names), *one[1:])
    found = asks(*named)
    return [one] if found == [named] else found and both(*(asks(each.value.xreplace(back), *each[1:]) for each in found))


def _asks(one):
    value, relation, bound = one
    if not value.free_symbols:
        return [] if _is_so(value - bound, relation) else None
    # (∛(1 − a))³ + a is 1, of which nothing is asked. (∛a)⁵ is left as it is, for an odd power to be taken off it.
    plain = rows.reduced(value)
    plain = (value if plain.free_symbols else plain).replace(
        lambda part: isinstance(part, sympy.log) and bool(part.free_symbols), _with_powers_out)
    if plain != value:
        return asks(plain, relation, bound)
    shown = holds(one)
    if shown is not None:
        return [] if shown else None
    if relation != NE and value.is_Add and real_where(value) is None:
        return None
    if not is_short(value):
        if relation != NE or bound != 0 or not (value.is_Mul or value.is_Pow and value.exp.is_Rational):
            return [one]
        # A product or a power that is not 0 is of what is not, however long it is, and 1/a³⁶⁰ is never 0.
        return _of_a_product(one) if value.is_Mul else _of_a_power(one, value.base, value.exp)
    if value.is_Mul and bound == 0 and relation != NE:
        turned = _turned_over(value)
        if turned is not None:
            other, relation = turned[0], MIRRORED[relation] if turned[1] else relation
            return asks(other, STRICT.get(relation, relation))
    number, rest = sympy.factor_terms(value).as_independent(*value.free_symbols, as_Add=False)
    if number.is_real and number != 1:
        turned = MIRRORED.get(relation, relation) if number.is_negative else relation
        return asks(rest, turned, bound / number)
    if relation == NE and (found := _of_a_root_to_be(value, bound)) is not None:
        return found
    # (−1 − √3·i)·⁶√(1/b)/2 is a sum of two terms as it is multiplied out, and is not 0 where ⁶√(1/b) is not.
    is_a_number_of = relation == NE and bound == 0 and number != 1 and _is_so(number, NE)
    if number.is_real is not True and (not value.is_Add or is_a_number_of):
        # A real thing times what is not real is real only where it is 0, which is past no bound at 0.
        is_never = bound == 0 and relation in (GT, LT) and real_where(rest) == [] and side(number) == NOT_REAL
        return None if is_never else asks(rest, NE) if relation == NE and bound == 0 else [one]
    if not value.is_Add:
        value, one = rest, Asked(rest, relation, bound)
    if value.is_Mul and all(isinstance(factor, sympy.exp) for factor in value.args):
        return asks(sympy.exp(sympy.Add(*(factor.args[0] for factor in value.args))), relation, bound)
    number, rest = value.as_independent(*value.free_symbols, as_Add=True)
    if number.is_real and number != 0 and _is_to_be_moved(number, rest, relation, bound):
        return asks(rest, relation, bound - number)
    if relation == NE and bound != 0 and value.is_Mul:
        # (c + eᵇ)/(eᵇ − c) is not 1 where 2c is not 0.
        upper = sympy.expand(sympy.fraction(sympy.together(value - bound))[0])
        if sympy.count_ops(upper) < sympy.count_ops(value):
            return asks(upper, NE)
    if isinstance(value, rows.OddRoot) or value.is_Pow and value.exp.is_Rational:
        return _of_a_power(one, *_base(value))
    if value.is_Mul:
        return _of_a_product(one) if bound == 0 else _by_the_sign_under(one)
    if value.is_Add:
        return _of_a_sum(one)
    return _of_a_function(one) if value.args else [one]


def _of_a_root_to_be(value, bound):
    """What is asked of a number times a root of names for it not to be a number, where one of the two numbers is not
    real: a principal root is the one of what it is to that power, and so ⁴√a is never i, and an odd root of what is
    real is real. None of any other, and where a number is not decided."""
    plain, rest = value.as_independent(*value.free_symbols, as_Add=True)
    times, root = rest.as_independent(*value.free_symbols, as_Add=False)
    number, (under, count) = bound - plain, _base(root)
    if number == 0 or count.p != 1 or count.q == 1 or times.is_real and number.is_real:
        return None
    number = number / times
    whole = sympy.expand(number ** count.q)
    if isinstance(root, rows.OddRoot):
        if real_where(under) != []:
            return None
        return [] if side(number) == NOT_REAL else asks(under, NE, whole) if side(number) is not None else None
    found = side(whole ** count - number)
    return None if found is None else [] if found in SIDES[NE] else asks(under, NE, whole)


def _with_powers_out(part):
    """A logarithm with each factor e to a real power taken out of it: ln(3e⁻ᵃ) is −a + ln 3, as what is above 0
    comes out of the logarithm of anything."""
    factors = sympy.Mul.make_args(part.args[0])
    powers = [factor for factor in factors if _to_e(factor) is not None and real_where(_to_e(factor)) == []]
    return sympy.Add(*map(_to_e, powers), sympy.log(sympy.Mul(*(one for one in factors if one not in powers)))) if powers else part


def _to_e(part):
    """What e is to, for a part that is e to a power or a number above 0 to one, as 2ᵃ is e^(a·ln 2); or None."""
    if isinstance(part, sympy.exp):
        return part.args[0]
    is_power = part.is_Pow and part.exp.free_symbols and not part.base.free_symbols and side(part.base) == ABOVE
    return part.exp * sympy.log(part.base) if is_power else None


def _turned_over(value):
    """What has the sign of a product with a factor P + k·√Q in it, where P² − k²Q is a number of times what
    is under the product: P + k·√Q is that over P − k·√Q. So (−1 + √(1 − a))/a is −1 over 1 + √(1 − a), and
    is never above 0. With it, whether the sign is the other; or None."""
    for factor in value.args if value.is_Mul else ():
        terms = sympy.Add.make_args(factor)
        roots_ = [term for term in terms if _root_in(term)]
        if len(terms) > 1 and len(roots_) == 1:
            other = factor - 2 * roots_[0]
            times = sympy.cancel(sympy.expand(factor * other) * value / factor)
            if not times.free_symbols and times.is_real and times != 0:
                return other, bool(times.is_negative)
    return None


def _is_to_be_moved(number, rest, relation, bound):
    """Whether a statement is plainer with the number of a sum on the other side: a − 2 ≥ 0 is a ≥ 2, and
    1 − 384p ≥ 0 is p ≤ 1/384, and 1 + r > 0 is left as it is, and so is p − √5 < π². What is of one power or function is undone
    with nothing beside it."""
    times, thing = rest.as_independent(*rest.free_symbols, as_Add=False)
    if not rest.is_Add and (thing.is_Function or thing.is_Pow and not thing.exp.is_Integer):
        return True
    if relation == NE and not rest.is_polynomial(*rest.free_symbols):
        return False
    if bound != 0:
        return bound.is_Rational and number.is_Rational or sympy.count_ops(bound - number) < sympy.count_ops(bound)
    return bool(number.is_negative) or not rest.is_Add and times != 1


def _is_so(number, relation):
    """Whether a number is on the side of 0 that a relation has it on."""
    found = side(number)
    if found is None:
        raise rows.Declined("a range is not decided")
    return found in SIDES[relation]


def _base(part):
    """What a factor is a power of, and the fraction it is to: 1/3 of an odd root as the app reads one."""
    base, count = part.args if part.is_Pow and part.exp.is_Rational else (part, sympy.S.One)
    return (base.args[0], count / base.args[1]) if isinstance(base, rows.OddRoot) else (base, count)


def _of_a_power(one, under, count):
    """What is asked of `under` for its power to a fraction to meet a statement: an odd power or root rises
    with it, an even root is one of what is not below 0 alone, and an even power is never below 0."""
    (_, relation, bound), power, index = one, count.p, count.q
    if relation == NE and bound == 0:
        return asks(under, NE) if power > 0 else []
    real = real_where(under) if power not in (1, -1) else []
    if real != []:
        # The square of what is not real is below 0 or is not real, and of no other power is that so.
        is_told = index == 1 and power in (2, -2) and bound == 0 and relation in (GE, GT) and not is_unsaid(real)
        return both(real, asks(under, NE) if relation == GT or power < 0 else []) if is_told else [one]
    if bound == 0:
        relation = STRICT.get(relation, relation) if power < 0 else relation
        if index * power % 2 or index % 2 == 0 and relation in (GE, GT):
            return asks(under, relation)
        if relation in (GE, GT):
            return asks(under, NE) if relation == GT else []
        return both(asks(under, GE), asks(under, LE)) if relation == LE else None
    if index % 2 == 0:
        return _of_an_even_root(under, relation, bound, count)
    if power % 2 == 0 and _is_so(bound, LT):
        return (asks(under, NE) if power < 0 and relation != NE else []) if relation in (GE, GT, NE) else None
    if power != 1 and index != 1 or power < 1:
        return [one]
    if index * power % 2:
        sign = -1 if _is_so(bound, LT) else 1
        return asks(under, relation, (sign * (sign * bound) ** sympy.Rational(1, power)) ** index)
    if relation in (LE, LT) and _is_so(bound, GT):
        far = sympy.root(bound, power)
        return both(asks(under, MIRRORED[relation], -far), asks(under, relation, far))
    return [one]


def _of_an_even_root(under, relation, bound, count):
    """Of a power to a fraction with an even number below, beside a number that is not 0: it is real where what it
    is of is not below 0, never below 0 itself, and rises with that, or falls where the fraction is below 0."""
    real = asks(under, GE if count > 0 else GT)
    if not _is_so(bound, GT):
        return real if relation in (GE, GT) else [] if relation == NE else None
    end = asks(under, relation if count > 0 else MIRRORED.get(relation, relation), bound ** (1 / count))
    return end if relation == NE else both(real, end) if (relation in (LE, LT)) == (count > 0) else end


def _of_a_product(one):
    """Of a product beside 0: a factor above 0 is left out, and so is one below 0, which turns the statement
    round, and an even power, which is not to be 0 where the bound is not one of the values."""
    value, relation, _ = one
    if relation == NE:
        return both(*(asks(factor, NE) for factor in value.args))
    ends = _ends_between(one) if len(value.args) == 2 and relation in (GT, LT) else None
    if ends is not None:
        return both(asks(ends[0], GT, ends[1]), asks(ends[0], LT, ends[2]))
    if sum(real_where(factor) != [] for factor in value.args) > 1:
        # Two that are not real may have a product that is.
        return [one]
    found, left = [], []
    for factor in value.args:
        (base, count), strict = _base(factor), relation in (GT, LT)
        real = real_where(base) == []
        if holds(Asked(factor, GT)):
            continue
        if holds(Asked(factor, LT)):
            relation = MIRRORED[relation]
        elif count.q * count.p % 2 and (real or count in (1, -1)):
            left.append(base if count > 0 else 1 / base)
        elif count.q % 2 and real and (strict or count < 0):
            found = both(found, asks(base, NE))
        elif count.q % 2 == 0 and strict and real:
            found = both(found, asks(base, GT))
        else:
            left.append(factor)
    rest = sympy.Mul(*left)
    return [one] if rest == value else both(found, asks(rest, relation))


def _by_the_sign_under(one):
    """Of a quotient beside a bound, multiplied out where what it divides by is above 0, and where it is below 0: where
    one of the two is shown never to be, the other. (1 + √(a² + 1))/a ≥ 1 is a > 0, and (1 − √(a² + 1))/a ≥ 1 is never."""
    value, relation, bound = one
    under = sympy.fraction(value)[1]
    upper = sympy.cancel(value * under) if is_short(value) else value
    if relation == NE or not under.free_symbols or not is_short(upper - bound * under) \
            or real_where(under) != [] or real_where(upper) != []:
        return [one]
    found = []
    for of_under, of_all in ((GT, relation), (LT, MIRRORED[relation])):
        case = both(asks(under, of_under), asks(upper - bound * under, of_all))
        case = case and settled(case)
        if case is not None and not is_never(case):
            found.append(case)
    return None if not found else found[0] if len(found) == 1 else [one]


def _ends_between(one):
    """The thing, and the two numbers it is to be between, for a quotient or a product of two sums, each of
    a number and a number of times the thing, to be on its side of 0: (1 + a)/(1 − a) is above 0 where a is
    between −1 and 1. A quotient of two is real only where the thing is. None of any other."""
    (first, count), (other, times) = map(_base, one.value.args)
    if {count, times} not in ({1}, {1, -1}) or 1 in (count * times,) and real_where(first) != []:
        return None
    (number, thing), (beside, turned) = (part.as_independent(*part.free_symbols, as_Add=True) for part in (first, other))
    ratio = sympy.cancel(turned / thing)
    if ratio.free_symbols or not (number.is_real and beside.is_real and ratio.is_real) \
            or _is_so(ratio, LT) != (one.relation == GT):
        return None
    ends = -number, -beside / ratio
    return thing, *(ends if _is_so(ends[1] - ends[0], GE) else ends[::-1])


def _of_a_sum(one):
    """Of a sum: P + k·√Q as `_with_a_root` says, and a polynomial by its factors, or by its discriminant."""
    value, relation, bound = one
    if relation == NE and _is_never_0(value - bound):
        return []
    shown = _of_one_side(one)
    if shown is not None:
        return [] if shown else None
    roots_ = [term for term in value.args if _root_in(term)]
    if len(roots_) == len(value.args) == 2 and bound == 0 and relation != NE:
        return _of_two_roots(one, *map(_root_in, roots_))
    if len(roots_) == 1:
        return _with_a_root(one, value - roots_[0] - bound, *_root_in(roots_[0]))
    upper, under = sympy.fraction(sympy.together(value - bound))
    if relation == NE and under.free_symbols and sympy.count_ops(sympy.expand(upper)) < sympy.count_ops(upper):
        return asks(sympy.expand(upper), NE)
    if relation == NE and not upper.is_polynomial(*value.free_symbols):
        # Of e to a power as of a name, as of a·b·eᶜ − a·b.
        named = {power: sympy.Dummy() for power in upper.atoms(sympy.exp)}
        if named and upper.xreplace(named).is_polynomial():
            parts = [factor.xreplace({name: power for power, name in named.items()})
                     for factor, _ in shared.factor_list(upper.xreplace(named))[1]]
            return both(*(asks(factor, NE) for factor in parts)) if len(parts) > 1 else [one]
    if not upper.is_polynomial(*value.free_symbols) or under.free_symbols and relation != NE:
        return [one]
    polynomial = sympy.Poly(upper, *value.free_symbols)
    if polynomial.is_ground and not under.free_symbols:
        return [] if _is_so(polynomial.LC() / under, relation) else None
    if sympy.count_ops(polynomial.as_expr() / under) < sympy.count_ops(value - bound):
        return asks(polynomial.as_expr() / under, relation)
    if relation == NE and len(polynomial.gens) == 1 and polynomial.degree() == 1 and side(polynomial.LC()) == NOT_REAL:
        end = sympy.simplify(-polynomial.nth(0) / polynomial.LC())
        return [] if side(end) == NOT_REAL else asks(polynomial.gens[0] - end, NE) if side(end) is not None else [one]
    if len(polynomial.gens) == 1 and not under.free_symbols and polynomial.degree() == 2 \
            and _is_so(polynomial.discriminant(), LT):
        return [] if _is_so(polynomial.LC() / under, relation) else None
    # With numbers in it that are no fractions a sum is factored as with names for them: (m + e²)² − 6(m + e²).
    is_told = all(times.is_Rational for times in polynomial.coeffs())
    if not is_told and relation != NE:
        return [one]
    number, found = shared.factor_list(upper)
    if not is_told and len(found) == 1 and found[0][1] == 1:
        return [one]
    if relation == NE and (len(found) > 1 or found[0][1] > 1 or under.free_symbols):
        return both(*(asks(factor, NE) for factor, _ in found))
    if any(count > 1 for _, count in found):
        return asks(number / under * sympy.Mul(*(factor ** count for factor, count in found)), relation)
    return [one]


def _of_one_side(one):
    """Whether a sum meets a statement of its sign whose parts, and what is less its bound, are each shown to be on
    one side of 0 or 0, as those of a² + ln(eᵇ + 1); or None."""
    terms = [*one.value.args, -one.bound]
    for loose, strict in ((GE, GT), (LE, LT)):
        if all(asks(term, loose) == [] for term in terms):
            is_past = any(asks(term, strict) == [] for term in terms)
            if one.relation == loose or is_past:
                return one.relation in (loose, strict, NE)
            return False if one.relation == MIRRORED[strict] else None
    return None


def _is_never_0(value):
    """Whether a sum P + S, S being the one square root in it with names under it times what may be, or the one with
    the others under it too, is never 0: it is not where P² − S², which is it times P − S, is shown never to be.
    Neither is to be real."""
    under = {term: part.base for term in sympy.Add.make_args(value) for part in sympy.Mul.make_args(term)
             if part.is_Pow and part.exp == sympy.S.Half and part.free_symbols}
    roots_ = [term for term in under if all(under[term].has(sympy.sqrt(under[other])) for other in under if other != term)]
    if len(roots_) != 1 or not is_short((value - roots_[0]) ** 2):
        return False
    less = sympy.expand(sympy.expand((value - roots_[0]) ** 2) - sympy.expand(roots_[0] ** 2), complex=False)
    return is_zero(less) is False if not less.free_symbols else (not less.is_Add or len(under) > 1) and asks(less, NE) == []


def _root_in(term):
    """The number and what is under the root of a term that is a number times a square root of names."""
    if not term.free_symbols:
        return None
    number, root = term.as_independent(*term.free_symbols, as_Add=False)
    return (number, root.base) if root.is_Pow and root.exp == sympy.S.Half and number.is_real else None


class Parted:
    """What a value with names in it is where it is not real: its real part, `plain`, its other part, the number
    `number` times √(−under), or that number alone where `under` is None, and the side of 0 that is on."""

    def __init__(self, plain, number, under, way):
        self.plain, self.number, self.under, self.way = plain, number, under, way


def parted(value):
    """The parts of a value that is P + k·√Q, or P and a number that is not real, P and Q being real whatever
    the names are and k a number that is real; or None of any other."""
    terms = sympy.Add.make_args(value)
    roots_, numbers = [term for term in terms if _root_in(term)], [term for term in terms if not term.free_symbols]
    number, under = _root_in(roots_[0]) if len(roots_) == 1 else (sympy.im(sympy.Add(*numbers)), None)
    plain = value - roots_[0] if under is not None else value - sympy.I * number
    if real_where(plain) != [] or under is not None and real_where(under) != []:
        return None
    found = side(number)
    return Parted(sympy.expand(plain) if under is None else plain, number, under, 1 if found == ABOVE else -1) \
        if found in (ABOVE, BELOW) else None


def turns(value):
    """Of a sum of a real value and of logarithms, each times a fraction: how many times π its other part comes
    to where some of them are of what is below 0, for each choice of those, and what they are of. None of any
    other."""
    counts, insides, plain = [], [], []
    for term in sympy.Add.make_args(value):
        number, thing = term.as_independent(*term.free_symbols, as_Add=False)
        if isinstance(thing, sympy.log) and number.is_Rational and real_where(thing.args[0]) == []:
            counts.append(number)
            insides.append(thing.args[0])
        else:
            plain.append(term)
    if not counts or len(counts) > limits.MOST_CASES or real_where(sympy.Add(*plain)) != []:
        return None
    chosen = [sympy.S.Zero]
    for count in counts:
        chosen += [some + count for some in chosen]
    return chosen[1:], insides


def _with_a_root(one, plain, number, under):
    """Of P + k·√Q beside 0, by C = P² − k²Q. Where C is below 0 the root is the larger, and its sign is that
    of the sum: a + √(a² + 1) is above 0 and a − √(a² + 1) below it, whatever a is. Where C is above 0 the
    sum has the sign of P wherever the root is real, which it is where C is a number and P² at least that.
    Whether it is 0 needs neither P nor Q to be real."""
    relation = one.relation
    if not is_short(plain ** 2 + under) or relation != NE and real_where(plain) != []:
        return [one]
    if relation in (LE, LT):
        relation, plain, number = MIRRORED[relation], -plain, -number
    less = sympy.expand(plain ** 2 - number ** 2 * under)
    if relation == NE:
        # One of P + k·√Q and P − k·√Q is 0 where C is, and at a number which of them is seen: of the one name, or
        # of a function that they hold no name outside of, as sin⁻¹a.
        apart = asks(less, NE)
        at = [one.value.xreplace(where_0(each.value - each.bound) or {each.value: each.bound}) for each in apart or ()]
        if apart is None or any(there.free_symbols for there in at):
            return [one]
        return [each for each, there in zip(apart, at) if not _is_so(there - one.bound, NE)]
    if not less.free_symbols and _is_so(less, GT):
        return asks(plain, GE, sympy.sqrt(less))
    real, sign = asks(under, GE), asks(plain, relation)
    if number.is_positive:
        if sign == []:
            return real
        past = asks(-less, relation)
        if sign is None or past is not None and is_shown(past, sign):
            # The root is the larger of the two wherever P is not below 0, and is real where it is.
            return past
        if past is not None and is_one_shown(sign, past):
            # It is above 0 where P is, and where the root is the larger, and one of the two is so.
            return real
        # Where P² is never the less of the two the sum is above 0 where P is, and so it is not below 0 where
        # P² is always the more.
        return both(sign, real) if past is None or asks(less, GE if relation == GT else GT) == [] else [one]
    return both(sign, real, asks(less, relation))


def _of_two_roots(one, first, second):
    """Of k·√Q + l·√R beside 0, where k²Q − l²R is a number and not 0: it is real only where both roots are,
    as what is less than 0 under each is not the same beside its number, and one of the two is always larger."""
    (number, under), (count, other) = first, second
    less = sympy.expand(number ** 2 * under - count ** 2 * other)
    if less.free_symbols or real_where(under) != [] or real_where(other) != [] or _is_so(less, LE) and _is_so(less, GE):
        return [one]
    larger = number if _is_so(less, GT) else count
    return both(asks(under, GE), asks(other, GE)) if larger.is_positive == (one.relation in (GT, GE)) else None


def _of_a_function(one):
    """Of a logarithm, a power of e, or a function that is 0 at 0 alone and rises there."""
    (value, relation, bound), power = one, _to_e(one.value)
    inside = value.args[0] if power is None else power
    if isinstance(value, sympy.log):
        return both(asks(inside, GT) if relation in (LE, LT) else [], asks(inside, relation, sympy.exp(bound)))
    if isinstance(value, sympy.Abs) and bound == 0 and relation in (GT, NE):
        return asks(inside, NE)
    if relation == NE and bound == 0 and type(value) in (sympy.acosh, sympy.acos):
        return asks(inside, NE, sympy.S.One)
    if real_where(inside) != []:
        return [one]
    if relation == NE and isinstance(value, sympy.cosh) and bound == 1:
        return asks(inside, NE)
    if relation == NE and isinstance(value, sympy.Abs) and _is_so(bound, GT):
        return both(asks(inside, NE, bound), asks(inside, NE, -bound))
    if power is not None:
        return asks(inside, relation, sympy.log(bound)) if _is_so(bound, GT) else [] if relation in (GE, GT, NE) else None
    if type(value) not in RISING:
        return [one]
    if bound == 0:
        return asks(inside, relation)
    back, most = RISING[type(value)]
    if most is not None and not _is_so(most - abs(bound), GT):
        # It is never as far from 0 as the bound is.
        return [] if relation == NE or (relation in (LE, LT)) == _is_so(bound, GT) else None
    return asks(inside, relation, back(bound))


def always(value, relation):
    """Whether a value is on a side of 0 (GE, GT, LE or LT) at every real value of its names at which it has one:
    True, False where it is there at none, and None where neither is shown. By what `asks` shows; and of a
    quotient of polynomials, which has the sign of the product of the two, by its having no real root, or, where
    that is of the second degree in one of several names, by its discriminant; and of a polynomial in the sine or
    the cosine of one real thing, which is from −1 to 1, by its roots between those. SymPy's own a^(2/3) is
    said to be 0 or above always, as it is where it is real: below 0 it is the principal power, and is not."""
    try:
        return _always(value, relation)
    except rows.Declined:
        # The side of a number on the way is not decided.
        return None


def _always(value, relation):
    if not value.free_symbols:
        found = side(value)
        return None if found is None else found in SIDES[relation]
    found = asks(value, relation)
    if not found or not is_short(value):
        return None if found else found == []
    if not value.is_rational_function(*value.free_symbols):
        return False if relation in (GT, LT) and _is_never_past_0_of_a_wave(value if relation == GT else -value) else None
    top = sympy.expand(sympy.Mul(*sympy.fraction(sympy.together(value))))
    names = sorted(top.free_symbols, key=lambda name: name.name)
    if not names:
        return always(top, relation)
    squares = [name for name in names if len(names) > 1 and sympy.degree(top, name) == 2]
    turns = [(sympy.Poly(top, name).LC(), sympy.expand(sympy.discriminant(top, name))) for name in squares]
    # It is 0 nowhere, and so on the one side of 0 that it is on with 0 for each name.
    if any(always(turn, LT) for _, turn in turns) or len(names) == 1 and all(
            times.is_Rational for times in sympy.Poly(top, *names).coeffs()) and sympy.Poly(top, *names).count_roots() == 0:
        return always(top.subs(dict.fromkeys(names, 0)), relation)
    if relation in (GT, LT) and any(always(first, relation) is False and always(turn, GT) is False for first, turn in turns):
        return False
    return None


def _is_never_past_0_of_a_wave(value):
    """Whether a polynomial in the sine or the cosine of one real thing, with fractions in it alone, is above 0 at no
    number: below it at 0, and 0 at no number between −1 and 1."""
    waves = value.atoms(sympy.sin, sympy.cos)
    if len(waves) != 1:
        return False
    wave, = waves
    letter = sympy.Dummy()
    value = value.xreplace({wave: letter})
    if value.free_symbols != {letter} or not value.is_polynomial(letter) or not is_real_valued(wave):
        return False
    polynomial = sympy.Poly(value, letter)
    return all(number.is_Rational for number in polynomial.coeffs()) and polynomial.eval(0) < 0 \
        and polynomial.count_roots(-1, 1) == sum(polynomial.eval(end) == 0 for end in (-1, 1))


def is_never_below_0(value):
    """Whether a value is shown to be a real number below 0 at no real value of its names."""
    return always(value, LT) is False


def real_where(part, of_letter=None, known=()):
    """What an expression asks of the names to be real, each of them being real, as `asks` gives it. A
    quotient of polynomials in them is real wherever it has a value, and what a function or a power asks is as
    its record says (`rows.needed`). What is not told is UNSAID, and what is in `known` is not asked. `of_letter`
    says whether a letter that stands for another part is real."""
    unsaid = [Asked(part, UNSAID)]
    if part.is_Symbol:
        return [] if of_letter is None or of_letter(part) else unsaid
    if not part.free_symbols:
        return [] if part.is_real or side(part) in (ABOVE, ZERO, BELOW) else None if side(part) == NOT_REAL else unsaid
    found = unsaid
    if part.is_Add or part.is_Mul:
        each = [(item, real_where(item, of_letter, known)) for item in part.args]
        apart = [asked for _, asked in each if asked != []]
        # A product is real where a factor is 0, whatever the others are.
        if not apart or len(apart) == 1 and (part.is_Add or all(
                asked != [] or holds(Asked(item, NE)) for item, asked in each)):
            found = apart[0] if apart else []
    elif (needed := rows.needed(part)) is not None:
        # What is real where a bound of it holds is asked that alone, where it is so nowhere else. Of what is not
        # real a function may be real, as a power may, but one that is no number twice.
        found = both(*(asks(*bound) for bound in needed.bounds))
        for inside in () if needed.is_once and needed.bounds else needed.insides:
            where = real_where(inside, of_letter, known)
            found = both(found, where if where == [] or needed.is_once else unsaid)
        found = unsaid if found != [] and not needed.is_told else found
    return found and [one for one in found if one not in known]


def is_real_valued(part, of_letter=None, known=()):
    """Whether an expression is real wherever it has a value and what is `known` holds, each name being real."""
    if part.is_Symbol or not part.free_symbols:
        return real_where(part, of_letter) == []
    if part.is_Add or part.is_Mul:
        return all(is_real_valued(item, of_letter, known) for item in part.args)
    needed = rows.needed(part)
    return needed is not None and is_met(needed, lambda inside: is_real_valued(inside, of_letter, known), known)


def is_met(needed, is_real, known=(), put=lambda value: value):
    """Whether what a part asks to be real (rows.Needed) is so wherever the part has a value and what is `known`
    holds: ln |u| is real of a real u, as at 0 it has no value. `is_real` says whether what is inside it is, and
    `put` gives what a value is to be looked at as."""
    def is_within(one):
        past = GT if one.relation in (LE, LT) else LT if needed.is_told else LE
        return always(put(one.value - one.bound), past) is False or bool(known) and set(asks(*one) or [one]) <= set(known)
    return all(map(is_real, needed.insides)) and all(map(is_within, needed.bounds))


def is_shown(those, by):
    """Whether each of some statements is one of `by`, or follows from them."""
    if is_unsaid(those) or is_unsaid(by):
        return set(those) <= set(by)
    given = [bounded(one) for one in by if one.relation != NE]
    return all(one in by or one.relation != NE and _follows(*bounded(one)[:2], given) for one in those)


def settled(those):
    """Statements asked once more, with a part of one that another shows to be real as a name of its own: beside
    a > 0, ln a − √((ln a)² + 1) > 0 is t − √(t² + 1) > 0, which no t meets. The square root of the square of
    what another shows not to be below 0 is that. What is past a bound is real, so beside it that is as good as
    another: (√a + a)/a < 0 is (t + t²)/t² < 0. None where one never holds."""
    found = []
    for one in those:
        real = real_where(one.value) or [] if one.relation in MIRRORED else []
        others = {*(other for other in those if other != one), *([] if is_unsaid(real) else real)}
        plain = {part: part.base.base for part in one.value.atoms(sympy.Pow) if part.exp == sympy.S.Half
                 and part.base.is_Pow and part.base.exp == 2 and is_shown([Asked(part.base.base, GE)], others)}
        if plain and one.relation != UNSAID:
            found.append(asks(one.value.xreplace(plain), *one[1:]))
            continue
        parts = [part for part in one.value.atoms(sympy.log, sympy.Pow) if one.relation != UNSAID and part.free_symbols
                 and (not part.is_Pow or part.exp.is_Rational and part.exp.q % 2 == 0)  # 1/ln a is of any sign
                 and part != one.value and real_where(part) and is_shown(real_where(part), others)]
        there = _with_named(one, parts) if parts else [one]
        found += [there] if there in (None, [one]) else [there, [] if is_unsaid(real) else real]
    return both(*found)


def is_one_shown(those, others):
    """Whether, whatever the names are, one of two lists of statements holds: each is one bound of a real value,
    and every number is past the one or past the other."""
    if len(those) != 1 or len(others) != 1 or not {those[0].relation, others[0].relation} <= set(MIRRORED):
        return False
    (over, strict, one), (other, is_too, _) = bounded(those[0]), bounded(others[0])
    between = sympy.expand(over + other)
    return not between.free_symbols and _is_so(between, GT if strict and is_too else GE) and real_where(one.value) == []


def bounded(one):
    """What a bound has not below 0, whether that is not to be 0 either, and the bound."""
    return (one.value - one.bound) * (1 if one.relation in (GE, GT) else -1), one.relation in (GT, LT), one


def _pairs(items):
    """Each two of some items, in their order."""
    return [(one, other) for place, one in enumerate(items) for other in items[place + 1:]]


def is_never(those):
    """Whether some statements are shown never to hold together: two bounds with no number between them, or two
    values that are both to be above 0, or not below it, whose product is below it."""
    bounds = [bounded(one) for one in those if one.relation in MIRRORED][:limits.MOST_JOINED]
    for (over, strict, _), (other, is_too, _) in _pairs(bounds):
        between = sympy.expand(over + other)
        if not between.free_symbols and _is_so(between, LE if strict or is_too else LT):
            return True
        if is_short(over * other) and asks(
                sympy.cancel(sympy.expand(over * other)), GT if strict and is_too else GE) is None:
            return True
    return False


def joined(those):
    """Statements that are all to hold as they are said, in their order: each a statement, or the two bounds
    of one thing as one, with the statement of its least in the place of a value. One that follows from the
    others goes. None where nothing writes one, or they are too many to compare, and where they are shown not
    to hold together, or at no more than one value of a thing."""
    if len(those) > limits.MOST_JOINED or is_unsaid(those) or any(one.value.has(sympy.I) for one in those if one.relation != NE) \
            or is_never(those):
        return None
    apart, bounds = [one for one in those if one.relation == NE], []
    for one in those:
        if one.relation != NE:
            # What is not to be 0, as another statement says, is past its bound: a/b ≥ 0 and a ≠ 0 is a/b > 0.
            over = bounded(one)[0]
            upper = sympy.fraction(sympy.together(over))[0]
            same = [other for other in apart if not sympy.cancel(upper / (other.value - other.bound)).free_symbols]
            apart = [other for other in apart if other not in same]
            bounds.append(bounded(one.related(STRICT.get(one.relation, one.relation)) if same else one))
    # Before one that follows from the others goes: c ≥ 0 and c ≤ 0 leave one value, whatever else shows c ≥ 0.
    between = [sympy.expand(over + other) for (over, _, _), (other, _, _) in _pairs(bounds)]
    if any(not each.free_symbols and not _is_so(each, GT) for each in between):
        return None
    kept, said, faced = [], [], []
    for place, bound in enumerate(bounds):
        if not _follows(*bound[:2], kept + bounds[place + 1:]):
            kept.append(bound)
    for over, _, one in kept:
        facing = [(sympy.expand(over + other), two) for other, _, two in kept if two is not one]
        facing = [(between, two) for between, two in facing if not between.free_symbols]
        if one not in faced:
            said.append(_chain(one, facing[0][1]) if facing else one)
            faced += [two for _, two in facing]
    apart = [one for place, one in enumerate(apart) if not any(
        sympy.expand(one.value - one.bound + other.value - other.bound) == 0 for other in apart[:place])]
    # A power is 0 only where what is raised is.
    apart = [one for one in apart if one.bound or not one.value.is_Pow or not any(
        one.value.base in (part, -part) for part in (sympy.expand(other.value - other.bound) for other in apart))]
    return said + [one for one in apart if not _is_apart(one, kept)]


def _follows(over, strict, others):
    """Whether what is not below 0 by each of `others` shows that `over` is not, or is above 0 where `strict`:
    it is a sum of at most two of them, each once, twice or halved, and of what is not below 0 by what they say."""
    given, nothing = {one for _, _, one in others}, (sympy.S.Zero, False, None)
    for one, other in [(nothing, nothing), *_pairs([nothing, *others]), *((one, one) for one in others)]:
        for times, count in [(times, count) for times in TIMES for count in TIMES]:
            rest = sympy.expand(over - times * one[0] - count * other[0])
            if not rest.free_symbols or sympy.count_ops(rest) <= sympy.count_ops(over):
                needed = asks(rest, GT if strict and not (one[1] or other[1]) else GE)
                if needed is not None and given.issuperset(needed):
                    return True
    return False


def where_0(part):
    """Where a part is 0, as what one name in it is, which is in it once, times a number or a power of e, as b is in
    b·eᵃ − 1; None of any other."""
    for name in sorted(part.free_symbols, key=str):
        times = part.diff(name)
        if name not in times.free_symbols and all(
                isinstance(factor, sympy.exp) or not factor.free_symbols for factor in sympy.Mul.make_args(times)):
            beside = -part.xreplace({name: sympy.S.Zero}) / times
            # One number is written one way, as (√3 + 9)/6 and √3/6 + 3/2 are not two, and ln 4 stays as it was typed.
            beside = beside if beside.free_symbols else sympy.expand(beside, log=False)
            return {name: min(sympy.expand(beside, log=False), sympy.together(beside), key=sympy.count_ops)}
    return None


def _is_apart(one, kept):
    """Whether what is not to be 0 is not, by the bounds kept: it is past one of them, or one fails where it is 0,
    as c² ≥ 1 does, or it divides one that is not 0, or what one divides by, as A and P each do of A/P > 0."""
    part = one.value - one.bound
    at = where_0(part) or {}
    for over in [sympy.expand(over.xreplace(at)) for over, _, _ in kept] if at else ():
        if not over.has(*NO_VALUE) and asks(over, GE) is None:
            return True
    if any(_follows(sign * part, True, kept) for sign in (1, -1)):
        return True
    for over, strict, _ in kept:
        upper, under = sympy.fraction(sympy.together(over))
        if any(part in sympy.Mul.make_args(whole) or whole.is_polynomial(*part.free_symbols) and part.is_polynomial(*part.free_symbols)
               and sympy.rem(whole, part, *sorted(part.free_symbols, key=str)) == 0
               for whole in (upper,) * strict + (under,)):
            return True
    return False


def _chain(one, other):
    """The two bounds of one thing as one statement: of what both are of, or, where one is of it and one of
    it less than a number or with a number beside it, of the thing with no number beside it."""
    thing, bounds = one.value, {}
    if other.value != thing:
        thing -= thing.as_independent(*thing.free_symbols, as_Add=True)[0]
        thing = -thing if thing.could_extract_minus_sign() else thing
    for value, relation, bound in (one, other):
        beside = sympy.expand(value - thing)
        if beside.free_symbols:
            # It is of a number less the thing, which turns it round.
            relation, bound = MIRRORED[relation], sympy.expand(value + thing) - bound
        else:
            bound -= beside
        bounds[relation in (GE, GT)] = relation, bound
    (least, low), (most, high) = bounds[True], bounds[False]
    return Asked(Asked(low, MIRRORED[least], thing), most, high)
