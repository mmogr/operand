"""The roots an equation or a matrix has, as they are given: each
substituted back before it is given (check.py), in a stated order.

The real roots come first, from least to greatest, then the others by real
part and then by imaginary part, and a root that is not a number, as for an
equation with a parameter, after those in SymPy's own order, but for those of a power
of a·x + b, which are in the order powers.py says. When a root has
no exact form the encoded form can write, as when SymPy writes the real
roots of x³ − 3x + 1 = 0 with the real and imaginary parts of cube roots of
complex numbers, or its exact form is more than MAXIMUM_EXACT operations
long, as each of x⁴ + x + 1 = 0's is, each root is given instead as its
decimal of DIGITS significant digits, every digit of it shown to be right and
checked (check.py), and the result is approximate; but for a root whose real
and imaginary parts are shown to be rational, which stays exact, as 1 does
for x⁵ + x = 2, and is checked as any exact root is. A root that long shows
nothing its decimal does not.

The decimals of the roots of a polynomial with rational coefficients are
worked out from the polynomial (isolate.py) and not from what SymPy writes.
Those of any other equation are the decimals of what SymPy writes
(decimals.py).
"""

import sympy
# solveset without its last step, which leaves out each number at which the
# equation has no value: a polynomial has one at every number.
from sympy.solvers.solveset import _solveset

from . import check, decide, decimals, isolate, limits, parameters, powers, surds, write
from .sentences import Failed

DIGITS = 30
# The whole number for each name but the variable, by its place, where a polynomial is
# asked what it is with numbers for them. They are no small ones, at which more
# polynomials factor than do with the names.
NUMBERS_FOR_NAMES = (lambda place: sympy.prime(6 + 3 * place), lambda place: -sympy.prime(8 + 5 * place))
# The most factors there every product of which is looked at.
MOST_JOINED = 6
# The most operations, as SymPy counts them, in a root given exactly.
MAXIMUM_EXACT = powers.MOST_OPERATIONS
# The same for a root of a factor of the first or second degree with other names in
# it, which has no decimal to give in its place. Those of the lens maker's formula
# solved for n have 53, and those of a/(x − b) + c/(x − d) + f/(x − g) = 0 have 124.
MAXIMUM_OF_NAMES = 150


def of_polynomial(equation, variable):
    """The set solveset gives of the roots of an equation whose sides are
    polynomials in `variable` with numbers for coefficients. solveset itself then
    asks whether the equation has a value at each, which it has, and which did not
    end in 40 s for x³⁰ = √2."""
    moved = _of_a_moved_power(equation, variable)
    if moved is not None:
        return moved
    of_complex = sympy.Dummy(complex=True)
    return _solveset(equation.xreplace({variable: of_complex}), of_complex, sympy.S.Complexes)


def _of_a_moved_power(equation, variable):
    """The set of the roots of such an equation that is c·(x + b)ⁿ = d with b not 0, as
    (x + 1)⁷ = √2 is: those of c·xⁿ = d, less b. solveset multiplies the power out and
    lists the roots of it only for some n. None for any other equation, and where one of
    them is past MAXIMUM_EXACT or is not shown to be a root: the real ones are then still
    given exactly, over the real numbers (reals.py)."""
    power, less = _as_a_power_of_numbers(equation.lhs - equation.rhs, variable)
    if less == 0:
        return None
    found = of_polynomial(sympy.Eq(power, 0), variable)
    if not isinstance(found, sympy.FiniteSet) or len(found) != sympy.degree(power, variable) \
            or not all(exact(root) and _writable(root - less) and surds.is_zero(power.subs(variable, root))
                       for root in found):
        return None
    return sympy.FiniteSet(*(root - less for root in found))


def _as_a_power_of_numbers(difference, variable):
    """What `_as_a_power` gives of a polynomial whose coefficients are any numbers."""
    # That it is one with a letter in place of each number holds with the number back.
    numbers = sorted(parameters.irrationals(difference), key=sympy.default_sort_key)
    letters = {number: sympy.Dummy() for number in numbers}
    power, less = _as_a_power(difference.xreplace(letters), variable)
    back = dict(zip(letters.values(), numbers))
    return (difference, less) if less == 0 else (power.xreplace(back), less.xreplace(back))


def is_a_moved_power(polynomial, variable):
    """Whether such a polynomial is c·(x + b)ⁿ − d with b not 0, whose real roots are exact however long the others are."""
    return _as_a_power_of_numbers(polynomial, variable)[1] != 0


def written(equation, variable):
    """The roots of an equation whose sides differ by a polynomial in `variable`
    over the rationals, or of such a polynomial, as solveset writes them. None
    where they are not all written, or are known to be past MAXIMUM_EXACT.

    solveset does not see that a polynomial is c·(x + b)ⁿ − d multiplied out: it has no
    way to write the roots of (x + 1)⁷ − 2, and did not end in 40 s for (x + 1)¹⁰ + 2.
    So the roots of one that is, and those of each factor that is, are the roots of
    c·xⁿ − d, less b. Up to degree 5 solveset has a way of its own, which is asked
    first."""
    difference = equation.lhs - equation.rhs if isinstance(equation, sympy.Equality) else equation
    polynomial = isolate.polynomial(difference, variable)
    if polynomial is None:
        return None
    power, less = _as_a_power(polynomial, variable)
    if less != 0:
        found = _by_solveset(equation, polynomial, variable) if polynomial.degree() <= 5 else None
        if found is not None and all(exact(root + less) for root in found):
            return found
        moved = _by_solveset(power, isolate.polynomial(power, variable), variable)
        return None if moved is None else [root - less for root in moved]
    factors = [factor.as_expr() for factor, _ in polynomial.factor_list()[1]]
    moved = [factor for factor in factors if _as_a_power(factor, variable)[1] != 0]
    if not moved:
        return _by_solveset(equation, polynomial, variable)
    others = sympy.Mul(*(factor for factor in factors if factor not in moved))
    found = [written(part, variable) for part in moved + [others] if part.has(variable)]
    return None if None in found else [root for some in found for root in some]


def written_in_full(whole, letter, real=False):
    """The roots of a polynomial of real numbers by formula: None where one is not written so, or its decimals do
    not say whether it is real, as where the formula for a cubic writes one that is with roots of numbers that
    are not. Where the coefficients are fractions each is exact and checked, as of a polynomial typed alone;
    where they are not SymPy's formula is asked for of a cubic at most (limits.MOST_WRITTEN_DEGREE), but for a power of
    the letter and a number, as (x + π)⁵ = −2 multiplied out is, and what asks of its roots is whether the equation
    holds there. On the `real` line the first is so of the real ones alone."""
    is_of_fractions = isolate.polynomial(whole, letter) is not None
    if is_of_fractions:
        found = written(whole, letter)
        if found is None or not all(exact(root) for root in found if not real or _is_real(root)):
            return None
    elif whole.has(decimals.Isolated):
        return None
    elif sympy.degree(whole, letter) <= limits.MOST_WRITTEN_DEGREE:
        found = of_polynomial(sympy.Eq(whole, 0, evaluate=False), letter)
    else:
        found = _of_a_moved_power(sympy.Eq(whole, 0, evaluate=False), letter)
    if not isinstance(found, (list, sympy.FiniteSet)) or any(map(_is_unseen, found)):
        return None
    if is_of_fractions:
        wanted = [root for root in found if not real or _is_real(root)]
        if any(root.has(sympy.Float) for root in given(check.Checks(check.Points(check.SEED)), whole, letter, wanted)):
            return None
    return ordered(found)


def _is_real(root):
    """Whether the decimals of a number have no imaginary part at all, or one that is not told from 0."""
    return decide.near(root).as_real_imag()[1] == 0 or _is_unseen(root)


def _is_unseen(root):
    """Whether the decimals of a number have an imaginary part that is not told from 0."""
    near = decide.near(root)
    return near is None or near.as_real_imag()[1] != 0 and decide.is_small(near.as_real_imag()[1], near)


def _by_solveset(equation, polynomial, variable):
    """The roots of an equation, or of a polynomial, as solveset writes them, where
    `polynomial` is the one over the rationals whose roots they are. None
    where it does not write each with roots of numbers, or does not list as many
    as the polynomial has that differ; where one of them is past MAXIMUM_EXACT
    before solveset parts it into a real and an imaginary part, as it is then no
    shorter after, and parting the roots of x⁴ + 3x³ − 4x² − 4x − 4 did not end
    in 30 s; and where one is known to be before it is written (_is_past_exact).

    solveset itself then asks whether the equation has a value at each root,
    which did not end in 30 s for x⁴ + x = 5."""
    of_complex = sympy.Dummy(complex=True)
    equation = equation.xreplace({variable: of_complex})
    difference = equation.lhs - equation.rhs if isinstance(equation, sympy.Equality) else equation
    # One term with the variable in it, as in 2 − 3x⁷ = 1, is a power that
    # solveset undoes, where `roots` is given what it is multiplied out.
    factors = [factor for factor, _ in polynomial.factor_list()[1]]
    if any(factor.degree() > 2 for factor in factors) \
            and difference.as_independent(of_complex, as_Add=True)[1].is_Add:
        if any(map(_is_past_exact, factors)):
            return None
        all_of_them = sympy.roots(polynomial, cubics=True, quartics=True, quintics=True)
        if polynomial.degree() > sum(all_of_them.values()) \
                or any(sympy.count_ops(root) > MAXIMUM_EXACT for root in all_of_them):
            return None
    found = _solveset(equation, of_complex, sympy.S.Complexes)
    if not isinstance(found, sympy.FiniteSet) or found.has(sympy.CRootOf) \
            or len(found) != sum(factor.degree() for factor in factors):
        return None
    return list(found)


def of_factors(checks, factors, variable):
    """The roots (powers.Found) of the polynomials `factors`, no two with one in common,
    which may have other names in them (parameters.py), in order and checked, each with
    the factor it is of. Where they have none and are over the rationals they are those
    of the product of them, and the factor is None. Otherwise each is checked in its own
    polynomial, as `_as_a_power` has it, and the whole is None where SymPy does not
    write each exactly, as many as the degrees say. The roots of c·(x + b)ⁿ = d with n
    above 2 are written as powers.py says, which may give the first alone."""
    whole = sympy.Mul(*factors)
    if isolate.polynomial(whole, variable) is not None:
        return powers.Found(dict.fromkeys(given(checks, whole, variable, written(whole, variable))), True)
    of_root, of_powers, is_whole = {}, {}, True
    for factor in factors:
        power, less = _as_a_power(factor, variable)
        terms = _two_terms(power, variable)
        if terms is not None:
            found = powers.of_two_terms(checks, terms, variable, sympy.degree(factor, variable))
            if found is None:
                return None
            is_whole = is_whole and found.is_whole
            moved = {root - less: factor for root in found.roots}
            if not all(map(_writable, moved)):
                return None
            of_powers.update(moved)
            continue
        if _is_long(power, variable):
            return None
        found = sympy.solveset(power, variable, sympy.S.Complexes)
        degree = sympy.degree(factor, variable)
        if not isinstance(found, sympy.FiniteSet) or len(found) != degree \
                or not all(exact(root - less, _most(degree)) for root in found):
            return None
        of_root.update({root - less: (factor, power, root) for root in found})
    kept = {}
    for root in ordered(of_root):
        factor, power, moved = of_root[root]
        # c·(x + b)¹⁰ − a, multiplied out, took 2 s to work out at each root.
        checks.root(power, variable, moved)
        kept[root] = factor
    # The numbers in the order of numbers, then the others, those of a power last.
    kept.update(of_powers)
    numbers = [root for root in kept if root.is_number]
    return powers.Found({root: kept[root] for root in ordered(numbers) + [root for root in kept if not root.is_number]},
                        is_whole)


def is_of_powers(factors, variable):
    """Whether one of the polynomials `factors` with another name in it is c·(x + b)ⁿ − d
    with n above 2, or none of them has another name in it, as a in a·(x + 1)⁷ = 2a."""
    if isolate.polynomial(sympy.Mul(*factors), variable) is not None:
        return True
    return any(factor.free_symbols != {variable} and _two_terms(_as_a_power(factor, variable)[0], variable) is not None
               for factor in factors)


def factors_with_powers(polynomial):
    """The factors of a SymPy Poly over the rationals with the variable first of its
    letters, or None where `is_of_powers` is shown to say no of them. It does of nearly
    every equation, and to factor a sum of squares with seven names in it can take minutes.

    That is asked of the polynomial with a whole number for each name. A factor
    c·(x + b)ⁿ − d of it is one still, and is the product of some of the factors that there
    then are. And where no factor has a name in it but the variable, the polynomial is the
    same one whatever the numbers are, but for what it is multiplied by."""
    if polynomial.degree() < 3:
        return None
    first, second = (_with_numbers_for_names(polynomial, numbers) for numbers in NUMBERS_FOR_NAMES)
    if first.degree() == second.degree() == polynomial.degree():
        if first.is_irreducible:
            if first.monic() != second.monic() and not _is_a_power(first):
                return None
            # It has no two factors with the variable in them.
            variable, *names = polynomial.gens
            times, rest = sympy.Poly(polynomial, variable, domain=sympy.QQ[names]).primitive()
            parts = [rest.as_expr()] + [times] * bool(times.free_symbols)
            return [sympy.Poly(part, polynomial.gens, domain="QQ") for part in parts]
        if first.monic() != second.monic() and not _may_have_a_power(first):
            return None
    # SymPy finds them by the first letter, soonest where that is of the least degree. With
    # the variable first (x − h)·((x + p)³ + a² − s − vz), multiplied out, took over 15 s,
    # and under a tenth of one so.
    by_degree = sorted(polynomial.gens, key=lambda letter: (polynomial.degree(letter), polynomial.gens.index(letter)))
    return [factor.reorder(*polynomial.gens) for factor, _ in polynomial.reorder(*by_degree).factor_list()[1]]


def _may_have_a_power(at_numbers):
    """Whether the product of some of the factors of a polynomial of numbers alone is
    c·(x + b)ⁿ − d with n above 2, or that is not looked for."""
    factors = at_numbers.factor_list()[1]
    if any(times > 1 for _, times in factors) or len(factors) > MOST_JOINED:
        return True
    products = [at_numbers.one]
    for factor, _ in factors:
        products += [product * factor for product in products]
    return any(product.degree() > 2 and _is_a_power(product) for product in products)


def _is_a_power(at_numbers):
    return _two_terms(_as_a_power(at_numbers.as_expr(), at_numbers.gen)[0], at_numbers.gen) is not None


def _with_numbers_for_names(polynomial, numbers):
    variable, *others = polynomial.gens
    return sympy.Poly(polynomial.eval(dict(zip(others, map(numbers, range(len(others)))))), variable, domain="QQ")


def _two_terms(power, variable):
    """c·x − d where a polynomial in the variable is c·xⁿ − d with n above 2, and None for
    any other."""
    terms = sympy.Poly(power, variable).terms()
    if len(terms) != 2 or terms[0][0][0] < 3 or terms[1][0][0] != 0:
        return None
    return terms[0][1] * variable + terms[1][1]


def _as_a_power(factor, variable):
    """A polynomial whose roots are those of `factor`, each with the second of what
    is given added to it: where that makes it one power of the variable and a number,
    as c·(x + b)³ − a is multiplied out, that is c·x³ − a and b. Otherwise it is the
    same polynomial and 0."""
    whole = sympy.Poly(factor, variable).to_field()
    degree = whole.degree()
    if degree > 2:
        first, second, third = (whole.nth(degree - place) for place in range(3))
        less = sympy.cancel(second / (degree * first))
        # The third says no of nearly every other, whose power would be long to make.
        if sympy.cancel(third - sympy.binomial(degree, 2) * less**2 * first) == 0:
            power = sympy.Poly(variable + less, variable).set_domain(whole.domain) ** degree
            left = whole - power.mul_ground(first)
            if left.degree() == 0:
                return sympy.numer(sympy.together(first * variable**degree + left.nth(0))), less
    return factor, sympy.S.Zero


def _most(degree):
    """The most operations in a root given of a factor of that degree."""
    return MAXIMUM_OF_NAMES if degree <= 2 else MAXIMUM_EXACT


def _is_long(factor, variable):
    """Whether the coefficients of a polynomial are so long that its roots are not
    looked for. A root of the first or second degree has each of them in it. So has
    one of a cubic or a quartic, most of them twice or more, though those of
    x⁴ + x² + c have c once, and SymPy took over a minute to write some. A power of
    the variable equal to something has no such formula."""
    powers = sympy.Poly(factor, variable).terms()
    degree = powers[0][0][0]
    long = sum(sympy.count_ops(coefficient) for _, coefficient in powers)
    if degree <= 2:
        return long > MAXIMUM_OF_NAMES
    return len(powers) > 2 and long > MAXIMUM_EXACT // 2


def _is_past_exact(factor):
    """Whether a polynomial that does not factor is q(h(x)), as x⁶ − 4x² + 1 is,
    with a root y of q so long that the roots of h(x) = y are past MAXIMUM_EXACT,
    or that SymPy does not write. SymPy writes x with the real and the imaginary
    part of y, each at least twice: those of a square root of y are in its size
    and its angle both. So a y of more than half of MAXIMUM_EXACT is long enough.
    To write x all the same, SymPy asks for signs of what y is made of, which
    took minutes for 2x⁶ + 9x⁴ − 1."""
    outer, *others = factor.decompose()
    if not others:
        return False
    for part in others[:-1]:
        outer = outer.compose(part)
    if _is_past_exact(outer):
        return True
    found = sympy.roots(outer, cubics=True, quartics=True, quintics=True)
    return outer.degree() > sum(found.values()) \
        or any(sympy.count_ops(root) > MAXIMUM_EXACT // 2 for root in found)


def given(checks, difference, variable, found, repeated=False):
    """The roots `found` of `difference` in `variable`, each as often as it
    is listed, in order and checked, all exact, or each a decimal but for
    those whose parts are shown to be rational. The decimals of a polynomial
    over the rationals are those of all its roots, each as many times as it is
    one where they are `repeated`; `found` may be None for such a one alone.
    They are given too where an exact root of one is not shown to be a root, as
    those SymPy writes of x⁸ + 2x⁶ − 2x⁴ + 2x² + 1 are not, or of an equation that is no
    polynomial over the rationals, whose roots are numbers none of which is shown to be
    no root. A root of c·(x + b)ⁿ − d
    has b added to it and is then put into c·xⁿ − d, which is the same polynomial, and
    it is as long as that root: (x + 1)¹⁵ = 5 has exact roots, as x¹⁵ = 5 has."""
    polynomial = isolate.polynomial(difference, variable)
    power, less = difference, sympy.S.Zero
    if polynomial is not None:
        power, less = _as_a_power(polynomial, variable)
    elif difference.free_symbols == {variable} and difference.is_polynomial(variable):
        power, less = _as_a_power_of_numbers(difference, variable)
    if found is not None and all(exact(root + less) for root in found):
        listed = ordered(found)
        try:
            for root in listed:
                checks.root(difference if less == 0 else power, variable, root + less)
            return listed
        except Failed:
            # One whose decimals show that it is no root is not to be given as one either.
            if polynomial is None and any(not root.is_number or _is_shown_none(difference.subs(variable, root))
                                          for root in found):
                raise
    if polynomial is not None:
        worked = [(decimal, root, shown) for root, decimal, times, shown in isolate.roots(polynomial, DIGITS)
                  for _ in range(times if repeated else 1)]
    elif any(root.free_symbols or not root.is_number for root in found):
        raise Failed("could-not-do-this")
    else:
        worked = [(decimals.decimal(root, DIGITS), decimals.rational_parts(root), None) for root in ordered(found)]
    # In order by their decimals, the exact ones among them: one whose
    # imaginary part is small is not real, and what orders exact roots would
    # take it to be.
    listed = []
    for decimal, root, shown in sorted(worked, key=lambda one: _decimal_order(one[0])):
        if root is not None and _writable(root):
            listed.append(checks.root(difference, variable, root))
        elif shown is None:
            listed.append(checks.decimal_root(difference, variable, decimal))
        else:
            listed.append(checks.decimal_of_a_root(polynomial, shown, decimal))
    return listed


def shown(checks, found, is_in_one=False):
    """Roots that solve's method has shown to be every solution (stands.py), as `given` lists roots: all
    exact and in order, or each a decimal but for those whose parts are shown to be rational. A decimal
    has only digits that are shown (decimals.py), of a root that is isolated among them. Those of an equation
    with names and its variable `is_in_one` root or power are as long as powers.py has them, and in its order."""
    worked = None
    if not all(exact(root, powers.MOST_ALONE if is_in_one else MAXIMUM_EXACT) for root in found):
        worked = [(decimals.decimal(root, DIGITS), root) for root in found]
    if worked is None:
        checks.passed.append("symbolically")
        return list(found) if is_in_one else ordered(found)
    checks.passed.append("numerically")
    worked.sort(key=lambda one: _decimal_order(one[0]))
    return [root if decimals.rational_parts(root) is not None and _writable(root) else decimal
            for decimal, root in worked]


def _is_shown_none(value):
    """Whether what an equation's sides differ by at a number is shown not to be 0."""
    return check.is_past_tolerance(value) or decimals.is_shown_not_zero(value)


def each_once(found):
    """`found` less each number that is another of them written another way, as
    SymPy lists both ∛(2 + √5) and (1 + √5)/2 where an equation is a product and
    each is a root of one factor. check-failed where two are not told apart and not
    shown to be the same."""
    kept, numbers = [], []
    for root in ordered(found):
        if root.is_number:
            at = sympy.N(root, check.DIGITS)
            near = [other for other, value in numbers if abs(value - at) <= check.TOLERANCE * (1 + abs(at))]
            same = [check.is_small_and_zero(root - other) for other in near]
            if True in same:
                continue
            if None in same:
                raise Failed("check-failed")
            numbers.append((root, at))
        kept.append(root)
    return kept


def _decimal_order(decimal):
    real, imaginary = decimal.as_real_imag()
    return (imaginary != 0, real, imaginary)


def ordered(found):
    """`found` in the order an answer gives them."""
    return sorted(found, key=_order)


def exact(root, most=MAXIMUM_EXACT):
    """Whether `root` is given exactly, and not as a decimal."""
    return sympy.count_ops(root) <= most and _writable(root)


def _writable(root):
    """Whether the encoded form can write `root` exactly. It has no isolated root, which is not looked for by
    writing: SymPy took 40 s over that of √(cosh t + 2) with such a one for t."""
    if root.has(decimals.Isolated):
        return False
    try:
        write.write(root)
    except Failed:
        return False
    return True


def _order(root):
    """The key a root is ordered by, as the docstring above says; SymPy's own
    order breaks a tie. The parts are read from the decimal, as SymPy cannot
    always part a nested radical of complex numbers exactly."""
    if root.free_symbols or not root.is_number:
        return (1, False, 0.0, 0.0, sympy.default_sort_key(root))
    real, imaginary = (float(part) for part in sympy.N(root, DIGITS, chop=True).as_real_imag())
    return (0, imaginary != 0, real, imaginary, sympy.default_sort_key(root))
