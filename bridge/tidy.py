"""A derivative as it is written by hand: one quotient over one bottom, with what is on both the top and the bottom
cancelled and the top collected. SymPy gives what the rules give: of x/(x² + 1) it is 1/(x² + 1) − 2x²/(x² + 1)²,
and by hand it is (1 − x²)/(x² + 1)².

One rule does it for every derivative (`derivative`). What the rules give is read as a product of powers (`_read`), each
of something with no more to take out of it, with the fractions of a sum over the least bottom that all of them divide
(`_sum`). What is left of a sum is multiplied out where that is short, with cos² + sin² = 1 and cosh² − sinh² = 1 where
that makes it shorter, and what it shares with the bottom is cancelled (`_cancelled`). The derivative of a sum is taken
term by term: 1/x − 3/x² + 2x, that of ln x + 3/x + x², is three fractions of no one quotient, and stays.

What comes of it is given in place of what the rules give only where

- something was cancelled or joined, so that x/√(x² + 1), tan² x + 1 and x·eˣ + eˣ are as they were;
- it is shorter to read (lengths.py), so that nothing is multiplied out to its loss;
- it is the same number at points on both sides of 0 for each name (`is_same`);
- every number at which the one has no value and the other has is said (`left_out`). −x²/(x²(x² + 1)), the slope of
  tan⁻¹(1/x), says by its x² that it has none at 0, and −1/(x² + 1) does not: it is given only where x ≠ 0. A
  factor that no real number makes 0, as x² + 1, leaves nothing to say, nor does one that is still divided by.
"""

import sympy

from . import build, check, lengths, pieces, rows, write
from .coding import MAXIMUM_STATEMENTS
from .sentences import Failed

# The most terms the top is multiplied out to, and the most a condition says of what is not to be 0.
MOST_TERMS, MOST_SAID = 40, 12
# The most choices of the sides of 0 for the names that the two forms are held to each other on.
MOST_SIDES = 8
# The square of each of these is 1, or −1, and a multiple of the square of the other.
SQUARES = {sympy.cos: (sympy.sin, 1, -1), sympy.sin: (sympy.cos, 1, -1),
           sympy.cosh: (sympy.sinh, 1, 1), sympy.sinh: (sympy.cosh, -1, 1)}
# What each of these is of has no value where what is given for it is 0.
ENDS = {sympy.log: lambda under: (under,), sympy.tan: lambda under: (sympy.cos(under),),
        sympy.sec: lambda under: (sympy.cos(under),), sympy.cot: lambda under: (sympy.sin(under),),
        sympy.csc: lambda under: (sympy.sin(under),), sympy.coth: lambda under: (sympy.sinh(under),),
        sympy.csch: lambda under: (sympy.sinh(under),), sympy.atanh: lambda under: (1 - under, 1 + under)}
# What has a value at every number.
WHOLE = (sympy.exp, sympy.sin, sympy.cos, sympy.sinh, sympy.cosh, sympy.tanh, sympy.asin, sympy.acos, sympy.atan,
         sympy.asinh, sympy.acosh, sympy.erf, sympy.erfi, sympy.Abs, sympy.sign, rows.OddRoot)


def derivative(found, line, variable):
    """What is given for `found`, the derivative SymPy has of `line`, and what is said of the values it leaves out, as
    checks.only_where has it: `found` itself and nothing where there is nothing to tidy. Of a matrix each entry is
    tidied by itself."""
    if isinstance(found, sympy.MatrixBase):
        lines = line if isinstance(line, sympy.MatrixBase) and line.shape == found.shape else [None] * len(found)
        entries, said = [], []
        for entry, its in zip(found, lines):
            made, own = derivative(entry, its, variable)
            both = said + [one for one in own if one not in said]
            made, said = (made, both) if len(both) <= MAXIMUM_STATEMENTS else (entry, said)
            entries.append(made)
        return type(found)(*found.shape, entries), said
    if not isinstance(found, sympy.Expr) or not found.free_symbols \
            or not _powers_below_0(found) or found.has(sympy.Piecewise, sympy.Float, *build.TEMPLATES[1:]):
        return found, []
    terms = [sympy.diff(term, variable) for term in sympy.Add.make_args(line)] if isinstance(line, sympy.Expr) else ()
    made = build.joined(sympy.Add(*map(_tidied, terms))) if len(terms) > 1 and sympy.Add(*terms) == found else None
    if made is None or made != found and not lengths.is_shorter(made, found):
        # What is in two of the terms may cancel, and by itself in each may not be seen to.
        made = build.joined(_tidied(found))
    if found.is_Add and made != found and not lengths.is_shorter(made, found):
        # In one quotient they are longer, and each may still have what cancels in it.
        made = build.joined(sympy.Add(*map(_tidied, found.args)))
    if made == found or not lengths.is_shorter(made, found):
        return found, []
    said = left_out(found, made)
    return (made, said) if said is not None and is_same(made, found) else (found, [])


def _powers_below_0(value):
    return any(power.exp.is_Rational and power.exp.is_negative for power in value.atoms(sympy.Pow))


class _Product:
    """A number times powers: what each is of, and whether it is under an odd root as the app reads one (rows.OddRoot),
    by the rational number it is to. `is_changed` where something was joined or cancelled on the way."""

    def __init__(self, number=sympy.S.One, powers=(), is_changed=False):
        self.number, self.powers, self.is_changed = number, dict(powers), is_changed

    def times(self, other):
        powers = dict(self.powers)
        cancels = any(powers.get(of, 0) * count < 0 for of, count in other.powers.items())
        for of, count in other.powers.items():
            powers[of] = powers.get(of, 0) + count
        return _Product(self.number * other.number, {of: count for of, count in powers.items() if count},
                        self.is_changed or other.is_changed or cancels)

    def to(self, count):
        """This to a whole power."""
        return _Product(self.number ** count, {of: count * own for of, own in self.powers.items()}, self.is_changed)

    def value(self):
        number, powers = self.number, []
        for (of, is_odd), count in self.powers.items():
            if count.is_Integer and of.is_Add and all(term.could_extract_minus_sign() for term in of.args):
                # (−x − 2)³ is −(x + 2)³.
                number, of = number * (-1) ** count, -of
            powers.append(_raised(of, is_odd, count))
        return sympy.Mul(number, *powers)


def _raised(base, is_odd, count):
    if is_odd and not count.is_Integer:
        return rows.OddRoot(base, count.q) ** count.p
    under, exponent = base.as_base_exp()
    if not exponent.is_Rational:
        return sympy.Pow(under, count * exponent)
    # √(x²) is not x.
    return sympy.Pow(base, count)


def _tidied(value):
    """`value` as one quotient, or as it is where nothing in it is joined or cancelled."""
    found = _read(value)
    return found.value() if found.is_changed else value


def _read(value):
    """A value as a product of powers."""
    if value.is_number:
        return _Product(value)
    if value.is_Mul:
        found = _Product()
        for part in value.args:
            found = found.times(_read(part))
        return _cancelled(found)
    if value.is_Add:
        return _sum([_read(part) for part in value.args])
    if isinstance(value, rows.OddRoot):
        return _Product(powers={(value.args[0], True): 1 / value.args[1]})
    if isinstance(value, (sympy.Pow, sympy.exp)):
        base, exponent = value.as_base_exp()
        if exponent.is_Integer:
            return _read(base).to(exponent)
        if not exponent.is_Rational:
            # Of eˣ and e⁻ˣ, or 2ˣ and 2²ˣ, each is a power of the one.
            count, rest = exponent.as_coeff_Mul()
            if rest.could_extract_minus_sign():
                count, rest = -count, -rest
            return _Product(powers={(sympy.Pow(base, rest), False): count}) if count.is_Rational \
                else _Product(powers={(value, False): sympy.S.One})
        number, rest = base.as_content_primitive()
        if number.is_Rational and number.is_positive and ((number ** exponent).is_Rational or not number.is_Integer):
            # √(1 − x²/4) is √(4 − x²)/2, and √(5x + 5) stays under one root.
            return _Product(number ** exponent, {(rest, False): exponent}, number != 1)
        return _Product(powers={(base, False): exponent})
    return _Product(powers={(value, False): sympy.S.One})


def _sum(terms):
    """A sum of products over the least bottom, and with what each has taken out of it."""
    odd = {of for term in terms for (of, is_odd) in term.powers if is_odd}
    for term in terms:
        # u is the whole power of its odd root that it is.
        term.powers = {(of, is_odd or of in odd and count.is_Integer): count for (of, is_odd), count in term.powers.items()}
    least = {of: min(term.powers.get(of, sympy.S.Zero) for term in terms) for of in dict.fromkeys(
        of for term in terms for of in term.powers)}
    least = {of: count for of, count in least.items() if count}
    shared = _Product(powers=least)
    under = _Product(powers={of: -count for of, count in least.items()})
    rest = sympy.Add(*(term.times(under).value() for term in terms))
    shared.is_changed = any(term.is_changed for term in terms) or any(count < 0 for count in least.values())
    found = [_cancelled(shared.times(_of_one(top))) for top in _tops(rest)]
    return found[0] if len(found) == 1 else found[_place_of_shortest(found)]


def _of_one(value):
    """A value with its number apart, and the rest to the first power. A fraction in it is joined with the numbers beside
    it: 6x(2/3 − x) is 2x(2 − 3x)."""
    if value.is_number:
        return _Product(value)
    number, rest = value.as_content_primitive()
    return _Product(number, {(rest, False): sympy.S.One}, not number.is_Integer)


def _place_of_shortest(found):
    values = [each.value() for each in found]
    shortest = lengths.shortest(values)
    return 0 if shortest is None else values.index(shortest)


def _tops(rest):
    """What is left of a sum: multiplied out, and with one of the two squares of an angle written by the other where it
    has both; and as it stands."""
    if not rest.is_Add or lengths.is_past(rest, MOST_TERMS):
        return [rest]
    whole = rows.reduced(sympy.expand(rest))
    found = [whole]
    for wave in sorted(whole.atoms(*SQUARES), key=sympy.default_sort_key):
        other, one, times = SQUARES[type(wave)]
        if whole.has(other(*wave.args)):
            found.append(sympy.expand(whole.replace(
                lambda part, wave=wave: part.is_Pow and part.base == wave and part.exp.is_Integer and part.exp > 1,
                lambda part, wave=wave: (one + times * other(*wave.args) ** 2) ** (part.exp // 2) * wave ** (part.exp % 2))))
    return list(dict.fromkeys([*found, rest]))


def _cancelled(product):
    """A product with what a sum in its top and one in its bottom have in common cancelled."""
    tried = set()
    while True:
        pair = next(((top, under) for top, count in product.powers.items() if count > 0 and count.is_Integer and not top[1]
                     for under, own in product.powers.items() if own < 0 and (top, under) not in tried
                     and (top[0].is_Add or under[0].is_Add)), None)
        if pair is None:
            return product
        tried.add(pair)
        top, under = pair
        alike = _common(top[0], under[0])
        if alike is None:
            continue
        common, over, beneath = alike
        powers = dict(product.powers)
        count = powers.pop(top)
        if beneath.is_number:
            # The whole of what is divided by, to any power, is in the top.
            made = _of_one(over / beneath).to(count).times(_Product(powers={under: count}))
        elif powers[under].is_Integer and not under[1]:
            own = powers.pop(under)
            made = _of_one(over).to(count).times(_of_one(common).to(count + own)).times(_of_one(beneath).to(own))
        else:
            continue
        product = _Product(product.number, powers, True).times(made)


def _common(top, base):
    """What a sum and what is divided by have in common, and each over that; or None where that is a number."""
    names, back = _in_roots(top, base)
    top, base = (value.xreplace(names) for value in (top, base))
    common = sympy.gcd(top, base)
    if common.is_number or not common.free_symbols:
        return None
    return tuple(value.xreplace(back) for value in (common, sympy.cancel(top / common), sympy.cancel(base / common)))


def _in_roots(*values):
    """Each name that has a root taken of it, and its roots, as whole powers of a letter that stands for the root they are
    all powers of, and what puts it back: x − 1 is (√x − 1)(√x + 1)."""
    names, back = {}, {}
    powers = set().union(*(value.atoms(sympy.Pow, rows.OddRoot) for value in values))
    for name in sorted(set().union(*(value.free_symbols for value in values)), key=lambda name: name.name):
        odd = [power for power in powers if isinstance(power, rows.OddRoot) and power.args[0] == name]
        own = [power for power in powers if power.is_Pow and power.base == name and power.exp.is_Rational]
        index = sympy.ilcm(1, 1, *(power.args[1] for power in odd), *(power.exp.q for power in own))
        if index == 1 or odd and any(power.exp.q > 1 for power in own):
            continue
        letter = sympy.Dummy()
        names.update({power: letter ** (index / power.args[1]) for power in odd})
        names.update({power: letter ** (index * power.exp) for power in own})
        names[name] = letter ** index
        back[letter] = rows.OddRoot(name, index) if odd else name ** sympy.Rational(1, index)
    return names, back


def is_same(one, other):
    """Whether two forms are one number at points drawn for their names on both sides of 0, one for each choice of sides
    up to MOST_SIDES of them. A function that is not known, or its slope, stands as a name."""
    for kind in (sympy.Derivative, sympy.core.function.AppliedUndef):
        parts = sorted(one.atoms(kind) | other.atoms(kind), key=sympy.default_sort_key)
        names = {part: sympy.Dummy("%s%d" % (kind.__name__, place)) for place, part in enumerate(parts)}
        one, other = one.xreplace(names), other.xreplace(names)
    names, points, agreed = sorted(other.free_symbols, key=lambda name: name.name), check.Points(check.SEED), 0
    chosen = check.sides(len(names))
    wanted = max(check.AGREEING, min(len(chosen), MOST_SIDES))
    for place in range(4 * wanted):
        at = {name: sympy.N(side * abs(points.draw()), check.DIGITS) for name, side in zip(names, chosen[place % len(chosen)])}
        mine, its = (sympy.N(each, check.DIGITS, subs=at) for each in (one, other))
        if all(each.is_number and each.is_finite for each in (mine, its)):
            if abs(mine - its) > check.TOLERANCE * max(1, abs(its)):
                return False
            agreed += 1
            if agreed == wanted:
                return True
    return False


def left_out(found, made):
    """What is said of the values at which `made` has a value and `found`, which it is given in place of, has none: a
    list of statements as checks.only_where has them; or None where that is not told, or is long."""
    (left, unknown), (kept, still) = _divided_by(found), _divided_by(made)
    if unknown - still:
        return None
    kept = set().union(*map(_factors, kept))
    asked = {factor for each in left for factor in _factors(each)} - kept
    asked = sorted({other for factor in asked for other in _at_numbers(factor) if pieces.sign(other) is None},
                   key=sympy.default_sort_key)
    if len(asked) > MAXIMUM_STATEMENTS or any(sympy.count_ops(factor) > MOST_SAID for factor in asked):
        return None
    try:
        # Of one name what it is not, and of more, or of what is no polynomial, that it is not 0.
        return [pieces.statement([factor]) if len(factor.free_symbols) == 1 and factor.is_polynomial()
                else ["ne", write.write(factor, True), 0] for factor in asked]
    except Failed:
        return None


def _at_numbers(factor):
    """What is 0 where a factor is. One with square roots of polynomials in it is 0 only where it is times itself with
    each root the other way round: x + √(x² + 1) nowhere, as that is −1, and √x − 1 at 1 alone, as that is x − 1."""
    whole = factor
    roots = [power for power in factor.atoms(sympy.Pow) if power.exp == sympy.S.Half and power.base.is_polynomial()]
    for root in sorted(roots, key=sympy.default_sort_key):
        whole = sympy.expand(whole * whole.xreplace({root: -root}))
    if not roots or whole == 0 or not whole.is_polynomial(*whole.free_symbols):
        return [factor]
    found = []
    for other, _ in sympy.factor_list(whole)[1]:
        name, *more = other.free_symbols
        if pieces.sign(other) is None:
            at = factor
            if not more and sympy.degree(other) == 1:
                at = factor.subs(name, -other.subs(name, 0) / other.coeff(name))
            if not at.is_number or at != 0 and not check.is_past_tolerance(at):
                return [factor]
            found += [other] if at == 0 else []
    return found


def _divided_by(value):
    """What `value` has no value at a 0 of, and each part of it that has none at numbers that are not known here."""
    found, unknown = set(), set()
    for part in sympy.preorder_traversal(value):
        if part.is_Pow and part.exp.is_Rational:
            found |= {part.base} if part.exp.is_negative else set()
        elif type(part) in ENDS:
            found.update(ENDS[type(part)](*part.args))
        elif part.is_Pow and not part.base.is_positive or isinstance(part, (sympy.Function, sympy.Derivative)) \
                and not isinstance(part, WHOLE):
            unknown.add(part)
    return {part for part in found if part.free_symbols}, unknown


def _factors(value):
    """The factors of what is divided by, each once, as a polynomial in the parts of it that are none."""
    top = sympy.fraction(sympy.together(value))[0]
    if not top.is_polynomial(*top.atoms(sympy.Symbol, sympy.Function)):
        return {top}
    factors = [factor.base if factor.is_Pow and factor.exp.is_Rational else factor for factor, _ in sympy.factor_list(top)[1]]
    return {-factor if factor.could_extract_minus_sign() else factor for factor in factors}
