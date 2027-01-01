"""A number with a root inside a root written without the outer one where it can be: √(3 + 2√2) is 1 + √2, and
∛(7 + 5√2) is too. SymPy leaves each as it is, and does not see what cancels for it: it gave the integral of
1/(1 + sin² x) over a turn, √2·π, as eight terms with whole numbers of nine digits.

One rule does it, for a root of any index (`_without`). Its number is c₁ + c₂, for two parts whose squares are rational. A
root of it that is written with no root in a root is r₁ + r₂ of the same kind, and has r₁ − r₂ beside it for c₁ − c₂. Their
product is the root of c₁² − c₂², which has to be rational, or to be so once the number is some rational number times what
it is, and their sum is a rational number times c₁, which a polynomial with rational coefficients gives (`_candidates`). A
square root of a sum of more parts is for SymPy's sqrtdenest. What is found is raised to the power and is the number,
exactly, and of the roots of the number it is the one that was written, as decimals tell.

A line is given with its roots so written (`plain`) only where that is no longer (lengths.is_as_short), and is the same
at points. √(2 + √3), which is (√2 + √6)/2, stays, and so does √(2 + √2), which has no other writing.
"""

import sympy
from sympy.simplify.radsimp import radsimp
from sympy.simplify.sqrtdenest import sqrt_depth, sqrtdenest

from . import lengths, tidy

# How far from 1 the quotient of two roots of one number may be for them to be one: two that are not are apart by far more.
NEAR = sympy.Rational(1, 10 ** 9)
# The largest index of a root that is looked at, and the highest power of it.
MOST_INDEX = 24


def plain(value):
    """`value`, an answer or a list of them, with no root in a root where one can be written without, and that is no
    longer; and as it is where not."""
    if isinstance(value, list):
        return _of_a_list(value)
    if isinstance(value, sympy.Equality):
        found = plain(value.rhs)
        return value if found is value.rhs else sympy.Eq(value.lhs, found, evaluate=False)
    if isinstance(value, sympy.MatrixBase):
        entries = [plain(each) for each in value]
        return value if all(one is other for one, other in zip(entries, value)) else type(value)(*value.shape, entries)
    if not isinstance(value, sympy.Expr) or not _nested(value) or value.has(sympy.Float, sympy.Piecewise):
        return value
    written = dict.fromkeys((_written(value, True), _written(value, False)))
    ways = [way for each in written if each != value for way in _ways(each) if lengths.is_as_short(way, value)]
    return found if ways and tidy.is_same(found := _shortest(ways), value) else value


def _of_a_list(values):
    """The solutions or the eigenvalues in a list all so written, or none of them that can be: x = √2 + √3 and
    x = √(5 − 2√6) are not given beside each other."""
    if not any(isinstance(each, sympy.Basic) and _nested(each) for each in values):
        return values
    found, every = [plain(each) for each in values], [_every(each) for each in values]
    if all(one == other for one, other in zip(found, every)):
        return found
    return every if lengths.is_as_short(every, values) else values


def _every(value):
    """`value`, a solution or a number, with every root in a root that can be written without the outer one so written,
    whether or not it is longer for it."""
    was = value.rhs if isinstance(value, sympy.Equality) else value
    if not isinstance(was, sympy.Expr) or was.has(sympy.Float, sympy.Piecewise) or not _nested(was):
        return value
    written = _written(was, False)
    if written == was or not tidy.is_same(found := _shortest(_ways(written)), was):
        return value
    return sympy.Eq(value.lhs, found, evaluate=False) if isinstance(value, sympy.Equality) else found


def _shortest(ways):
    """The first of some ways of writing a value, or a later one that is as short with fewer parts: what is multiplied out
    is to leave out a part, and not a pair of brackets alone."""
    found, *others = ways
    for way in others:
        if lengths.is_as_short(way, found) and lengths.of(way)[0] < lengths.of(found)[0]:
            found = way
    return found


def _nested(value):
    """The roots in a value of a sum of numbers with a root among them, in one order."""
    return sorted((power for power in value.atoms(sympy.Pow) if power.is_number and _is_root(power) and power.base.is_Add
                   and any(map(_is_root, power.base.atoms(sympy.Pow)))), key=sympy.default_sort_key)


def _is_root(power):
    return power.exp.is_Rational and not power.exp.is_Integer


def _written(value, is_each_as_short):
    """`value` with each such root written without where it can be, from the inside out; where `is_each_as_short`, only
    where the value is no longer for it."""
    tried = set()
    while True:
        power = next((each for each in _nested(value) if each not in tried and not _nested(each.base)), None) \
            or next((each for each in _nested(value) if each not in tried), None)
        if power is None:
            return value
        tried.add(power)
        root = _without(power.base, power.exp.q) if abs(power.exp.p) <= MOST_INDEX else None
        if root is not None:
            whole = root if abs(power.exp.p) == 1 else sympy.factor_terms(sympy.expand(root ** abs(power.exp.p)), sign=False)
            written = value.xreplace({power: whole ** sympy.sign(power.exp.p)})
            value = written if not is_each_as_short or lengths.is_as_short(written, value) else value


def _ways(value):
    """A value as it stands, with no root divided by, and that multiplied out and with what is common taken out."""
    whole = value.replace(lambda part: part.is_Pow and part.is_number and part.base.is_Add and part.exp == -1, radsimp)
    whole = whole.replace(lambda part: part.is_Mul and any(each.is_Add and each.is_number for each in part.args), _times)
    flat = sympy.expand(whole, power_base=False, power_exp=False, log=False)
    return [whole if lengths.is_as_short(whole, value) else value, value, whole, flat, sympy.factor_terms(flat, sign=False)]


def _times(*factors):
    """A product with the numbers in it multiplied out where they are then of fewer parts, or of as many with fewer
    marks: √2·(√14 − √10)/4 is (√7 − √5)/2."""
    whole = sympy.Mul(*factors)
    number, rest = whole.as_independent(*whole.free_symbols, as_Add=False)
    made = sympy.factor_terms(sympy.expand(number, power_base=False, power_exp=False, log=False), sign=False)
    before, after = lengths.of(number), lengths.of(made)
    return made * rest if before is not None and after is not None and after[:2] < before[:2] else whole


def _without(number, index):
    """The principal root of a number, of that index, with no root in a root, or None. One of index 4 is the square
    root of the square root."""
    if index > MOST_INDEX or not all(part.is_Rational or part is sympy.I or part.is_Add or part.is_Mul or part.is_Pow
                                     and part.exp.is_Rational for part in sympy.preorder_traversal(number)):
        return None
    for prime, times in sorted(sympy.factorint(index).items()):
        for _ in range(times):
            number = _of_index(sympy.expand(number), prime)
            if number is None:
                return None
    return number


def _of_index(number, prime):
    """The root of a number of an index that is a prime, or None."""
    root = sympy.Pow(number, sympy.Rational(1, prime))
    if not number.is_Add:
        return root

    def is_it(found):
        return sympy.expand(found ** prime - number) == 0 and abs(sympy.N(found / root) - 1) < NEAR
    for found in _candidates(number, prime):
        if not _nested(found) and is_it(found):
            return found
    found = sqrtdenest(root) if prime == 2 else root
    return found if sqrt_depth(found) < sqrt_depth(root) and is_it(found) else None


def _candidates(number, prime):
    """What may be the root of c₁ + c₂: with s and m for the sum and the product of it and what it is with the other sign
    before c₂, it is half of s ± √(s² − 4m). By s = r + m/r, 2c₁ is a polynomial in s (Dickson's)."""
    parts = number.args
    if len(parts) != 2 or not all((part ** 2).is_Rational for part in parts):
        return
    if prime == 2:
        product = sympy.sqrt(parts[0] ** 2 - parts[1] ** 2)
        for first, second in (parts, parts[::-1]) if (product ** 2).is_Rational else ():
            product = sympy.sqrt(first ** 2 - second ** 2)
            for way in (product, -product) if product.is_Rational else ():
                yield from _sums(sympy.sqrt((first + way) / 2), sympy.sqrt((first - way) / 2))
        return
    # ∛(14 + 10√2) is ∛2·(1 + √2): what is to be over it for m to be rational is one number, but for whole powers.
    over = sympy.Integer(1)
    for factor, count in sympy.factorint(abs(parts[0] ** 2 - parts[1] ** 2)).items():
        over *= factor ** (count * (prime - 1) // 2 % prime)
    first, second = (part * over for part in parts)
    size = first ** 2 - second ** 2
    product = sympy.sign(size) * sympy.Pow(abs(size), sympy.Rational(1, prime))
    if not product.is_Rational:
        return
    # The sum is t·c₁: Dₙ(t·c₁, m) = 2c₁, over c₁, has rational coefficients.
    letter = sympy.Dummy()
    polynomial = sympy.expand(_dickson(letter * first, product, prime) / first) - 2
    for times in sympy.Poly(polynomial, letter).ground_roots():
        half = times * first / 2
        for found in _sums(half, sympy.sqrt(half ** 2 - product)):
            yield sympy.factor_terms(found, sign=False) / sympy.Pow(over, sympy.Rational(1, prime))


def _sums(one, other):
    for sign in (1, -1):
        for turn in (1, -1):
            yield sign * one + turn * other


def _dickson(total, product, count):
    """rⁿ + (m/r)ⁿ in terms of r + m/r and m."""
    before, now = sympy.Integer(2), total
    for _ in range(count - 1):
        before, now = now, sympy.expand(total * now - product * before)
    return now
