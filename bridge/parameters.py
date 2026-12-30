"""An equation with a name in it other than its variable that divides by something
with a name in it, as 1/f = 1/u + 1/v does: the polynomials whose roots are its roots,
and whether one of those is no root at some values of the other names.

The difference of the sides is read as it was typed (quotients.py) as U/D, with every
polynomial it divides by, its gaps: polynomials in the variable, the other names and
a letter for each number in it that is not rational, as π is. A factor that has the
variable in it and does not factor over the rationals does not factor over the
fractions of the other names either (Gauss's lemma).

- A factor of U that divides a gap is left out: wherever it is 0 the gap is too,
  whatever the names are, and the equation divides by 0.
- Any other factor P is kept. It has no root in common with a gap G but at some
  values of the names: their resultant is a polynomial in the names that is not 0,
  and where neither it nor the first coefficient of P is 0, no root of P is one of
  G. So the roots of the factors that are kept are the roots of the equation.

That one polynomial is another multiplied out holds with any number in the place of a
letter. That one is not 0 does not, as that of √2·√2 − 2 shows. So it is asked again
with the numbers back (`_is_shown`), of each resultant, of the first coefficient of
each P, and of what says that no two of the roots are one. Where it is not shown,
nothing is given.

At values of the names at which the equation divides by 0 at a root of P, one of the
gaps without the variable is 0, or the resultant of P and another is, so a factor of
one of these is. A root is given as a formula in the names (`may_be_none`). Where it
divides by that factor too, it has no value at those values and nothing false is
said, as of 1/a for 1/x = a. Otherwise it may be no root there, as a/3 is none of
a/x = 3 where a is 0. A polynomial that divides another in the letters does so with
the numbers back, so no such root is passed over.
"""

import sympy

from . import decimals, quotients, surds

# The most terms a polynomial in the names may have, its highest degree, that of a·x²
# being 3, and the most the degrees of two whose resultant is worked out may come
# to, multiplied.
MOST_TERMS = 200
MOST_DEGREE = 30
MOST_ELIMINATED = 40


def read(difference, variable):
    """How `difference` reads (`Reading`), or None where there is no name in it other
    than `variable` or nothing with a name in it is divided by."""
    names = names_of(difference, variable)
    if not names or not any(map(_is_divided_by, difference.atoms(sympy.Pow))):
        return None
    return Reading(difference, variable, names)


def of_a_polynomial(difference, variable, factored):
    """How `difference`, a polynomial in the variable that has another name in it, reads,
    or None for any other. `factored` gives the factors of a SymPy Poly with the
    variable first, or None where they are of no use."""
    names = names_of(difference, variable)
    return Reading(difference, variable, names, factored=factored) \
        if names and difference.is_polynomial(variable) else None


def names_of(difference, variable):
    """The names in `difference` other than `variable`, in order."""
    return sorted(difference.free_symbols - {variable}, key=lambda name: name.name)


def _is_divided_by(power):
    """Whether a power is one of something with a name in it to an exponent below 0,
    or to one with a name in it that is written as below 0, as a⁻ⁿ is."""
    if not power.base.free_symbols:
        return False
    with sympy.evaluate(True):
        return power.exp.doit().as_coeff_Mul()[0].is_negative is not False


class Reading:
    """`factors` are the polynomials whose roots are those of the difference: SymPy
    expressions with the variable in each, no two with a root in common and none with
    one twice. There are none where the equation has no root whatever the names are.
    In their place is None where they are not shown, and where the names at some
    values make every number a root and at others none."""

    def __init__(self, difference, variable, names, factored=None):
        self.variable, self.names = variable, names
        numbers = irrationals(difference)
        self.letters = {number: sympy.Dummy() for number in sorted(numbers, key=sympy.default_sort_key)}
        self.gens = [variable] + names + list(self.letters.values())
        # Each number is told from 0, which shows it to have a value.
        found = quotients.read(difference, self._whole, MOST_TERMS) \
            if all(map(decimals.is_told_from_0, self.letters)) else None
        # Beside each factor, what is 0 where a root of it may be none. None where
        # that is not known.
        self.factors, self.conditions = (None, None) if found is None else self._read(*found, factored)

    def _polynomial(self, part):
        return sympy.Poly(part, self.gens, domain="QQ")

    def _whole(self, part):
        if part.free_symbols:
            return self._polynomial(part) if part in self.gens else None
        with sympy.evaluate(True):
            number = part.doit()
        return self._polynomial(self.letters.get(number, number)) \
            if number in self.letters or number.is_Rational else None

    def _read(self, over, _, gaps, factored):
        """The factors and the conditions, or None and None where they are not shown."""
        if over.is_zero or any(part.total_degree() > MOST_DEGREE for part in (over,) + gaps):
            return None, None
        divided = {factor for gap in gaps for factor, _ in gap.factor_list()[1]}
        factors = factored(over) if factored else [factor for factor, _ in over.factor_list()[1]]
        if factors is None:
            return None, None
        left = [factor for factor in factors if factor not in divided]
        kept = [factor for factor in left if factor.degree() > 0]
        without = [factor for factor in left if factor.degree() == 0]
        if not all(map(self._is_shown, without)) or self.letters and not self._differ(kept):
            return None, None
        conditions = []
        for factor in kept:
            conditions.append(set())
            for gap in divided:
                if factor.degree() * gap.degree() > MOST_ELIMINATED:
                    return None, None
                condition = factor.resultant(gap) if gap.degree() > 0 else gap
                if not self._is_shown(condition):
                    return None, None
                conditions[-1].update(part for part, _ in self._polynomial(condition.as_expr()).factor_list()[1]
                                      if part.as_expr().has(*self.names))
        # A factor with other names alone in it is 0 at some values of theirs, where
        # every number is a root.
        if not kept and any(factor.as_expr().has(*self.names) for factor in without):
            return None, conditions
        return [self._with_numbers(factor) for factor in kept], conditions

    def may_be_none(self, found):
        """Whether one of the roots `found`, as it is written, may have a value at
        values of the names at which the equation divides by 0 there. It is False
        only where none has, and True where that is not known. They may be a
        dictionary, each with the one of `factors` it is a root of or None."""
        if self.conditions is None:
            return True
        of = found if isinstance(found, dict) else {}
        return any(self.conditions) and any(self._is_none_somewhere(root, of.get(root)) for root in found)

    def _is_none_somewhere(self, root, of):
        # Those of its factor, and of every factor where it is not shown which that is.
        wanted = [conditions for factor, conditions in zip(self.factors, self.conditions)
                  if (factor == of if of is not None
                      else len(self.factors) == 1 or surds.is_zero(factor.subs(self.variable, root)))]
        divided = [part for part in map(self._divisor, divisors(root)) if part is not None]
        return any(not any(part.rem(condition).is_zero for part in divided)
                   for condition in set().union(*(wanted or self.conditions)))

    def _divisor(self, part):
        """`part` as a polynomial, or None where it is not one in the letters."""
        try:
            return self._polynomial(part.xreplace(self.letters))
        except (sympy.PolynomialError, sympy.CoercionFailed):
            return None

    def _differ(self, kept):
        """Whether the roots of the polynomials `kept` are shown, with the numbers
        back, to be as many as their degrees say."""
        return all(self._is_shown(self._first(factor)) for factor in kept) \
            and all(factor.degree() == 1 or self._is_shown(factor.discriminant()) for factor in kept) \
            and all(self._is_shown(factor.resultant(other))
                    for place, factor in enumerate(kept) for other in kept[:place])

    def _first(self, factor):
        """The first coefficient of a polynomial in the variable."""
        return self._polynomial(sympy.LC(factor.as_expr(), self.variable))

    def _with_numbers(self, polynomial):
        return polynomial.as_expr().xreplace({letter: number for number, letter in self.letters.items()})

    def _is_shown(self, polynomial):
        """Whether a polynomial without the variable in it is shown not to be 0 at
        every value of the names."""
        if not self.letters:
            return not polynomial.is_zero
        return any(map(decimals.is_told_from_0, sympy.Poly(self._with_numbers(polynomial), self.names).coeffs()))


def divisors(root):
    """What a root divides by as write.py writes it, which is not always as SymPy
    holds it: 1/(1 + a/b) is written b/(a + b), and has a value where b is 0. A
    root in what it divides by is 0 where what is under it is."""
    if isinstance(root, (sympy.Mul, sympy.Pow)):
        over, under = root.as_numer_denom()
        if under != 1:
            bases = [factor.base if isinstance(factor, sympy.Pow) and factor.exp.is_Rational else factor
                     for factor in sympy.Mul.make_args(under)]
            return bases + divisors(over) + divisors(under)
    return [found for part in root.args for found in divisors(part)]


def irrationals(part):
    """Each number that is not rational, and is no sum, product or whole power of
    others, in a part of the difference."""
    if not part.free_symbols:
        with sympy.evaluate(True):
            number = part.doit()
        if number.is_Rational:
            return set()
        if not (part.is_Add or part.is_Mul or part.is_Pow and part.exp.is_Integer):
            return {number}
    return {number for item in part.args for number in irrationals(item)}


def factors_of_numbers(whole, letter):
    """The factors with `letter` in them, each once, of a polynomial whose coefficients are numbers, as Polys in it:
    those that do not factor further over the fractions, and i where it is there, with a letter in the place of each
    other number: t² − (πi + 1 + i)·t + πi·(1 + i) is (t − πi)(t − 1 − i). √6 is √2·√3 there, each with its letter.
    What holds with a letter there holds with the number back, so every root is a root of one of them. Two may
    still have one in common, as nothing is known of the letters."""
    back = {}

    def letter_for(number):
        if number.is_Pow and number.base.is_Integer and number.base > 1 and number.exp.is_Rational:
            return sympy.Mul(*(back.setdefault(sympy.Pow(prime, number.exp), sympy.Dummy()) ** count
                               for prime, count in sympy.factorint(number.base).items()))
        return back.setdefault(number, sympy.Dummy())
    numbers = {number: letter_for(number) for number in sorted(irrationals(whole) - {sympy.I}, key=sympy.default_sort_key)}
    over = sympy.fraction(sympy.together(whole.xreplace(numbers)))[0]
    back = {one: number for number, one in back.items()}
    domain = "QQ_I" if over.has(sympy.I) else "QQ"
    polynomial = sympy.Poly(over, letter, *back, domain=domain)
    # One that has no factors with whole numbers for the letters has none with the letters, where its degree stays: that
    # is asked first, as those of (log₁₀ x)⁶ − (log₁₀ x)⁵/π + 4·ln 2·(log₁₀ x)³ − e + 2i were looked for over 20 s.
    there = polynomial.eval({one: sympy.prime(30 + 7 * place) for place, one in enumerate(back)}) if back else polynomial
    is_whole = there.degree() == polynomial.degree(letter) and sum(count for _, count in there.factor_list()[1]) == 1
    found = [over] if is_whole else [factor.as_expr() for factor, _ in polynomial.factor_list()[1]]
    return [sympy.Poly(factor.xreplace(back), letter, domain="EX" if factor.has(sympy.I, *back) else "QQ")
            for factor in found if factor.has(letter)]
