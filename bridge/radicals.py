"""An equation with its variable under one square root and nowhere else, and another
name in it, as T = 2π√(L/g) has L: its roots, and whether one of those is none at some
values of the other names.

What is written with the root, √R, is read with a letter s in its place, as typed. To
be taken it is then a quotient of polynomials in s and the other names whose upper one,
less the factors that something divided by has too (parameters.py), is αs + β, with
neither α nor β holding the variable or s. The equation then says that √R is c = −β/α,
and nothing else of the variable. R is a quotient of polynomials itself, so

- each solution is a root of α²R = β², as R is the square of √R. That equation is read
  with every polynomial that is divided by: in R, and beside it, where s is c. So its
  roots, which parameters.py gives, are every solution, as the names are in general,
  and none divides by 0 but at some values of theirs (`Reading.may_be_none`);
- of such a root it is known that R is c², and √(c²) is c, not −c, where the real part
  of c is above 0, or is 0 and the imaginary part is not below it. There the root is a
  solution, and elsewhere it is none. A quotient of polynomials that is not the same at
  every value of the names comes to every number but one at most as they go over the
  complex numbers, so there a root is none at some values (`needs_a_sign`). Where c is
  one number, as in √(ax) = 3, it is settled once for all, and there is no solution at
  any value of the names where −c is the root. A name in c does not show that c
  varies, as (a·sin π/7 + 1)/(a·cos 5π/14 + 1) is 1: `_told` settles which it is, and
  where it does not the equation is not read.

A root is put back in two steps: c for s into the equation, and the root into α²R = β²,
each shown exactly. Where one is shown at points alone none is given here, and the
equation is solved as any other is.

A root another way of solving gives, of an equation with its variable under a root of
an even index, may be none too, as e²ᵃ is of √x = eᵃ where a is iπ. `is_shown_at_all`
says whether putting it back leaves what is 0 wherever it has a value.
"""

import sympy

from . import check, decimals, parameters, roots, surds
from .sentences import Failed


class _Other(Exception):
    """The equation is of another kind."""


def read(difference, variable):
    """The equation `difference` = 0 (`UnderARoot`), or None where it is not of the kind
    above, or not shown to be."""
    names = parameters.names_of(difference, variable)
    if not names or not _is_under_a_root(difference, variable):
        return None
    letter, under = sympy.Dummy("s"), []
    try:
        with sympy.evaluate(False):
            rest = _with_letter(difference, variable, letter, under)
    except _Other:
        return None
    if any(other != under[0] for other in under):
        return None
    outer = parameters.Reading(rest, letter, names)
    if not outer.factors or len(outer.factors) > 1:
        return None
    line = sympy.Poly(outer.factors[0], letter)
    if line.degree() != 1:
        return None
    first, last = line.all_coeffs()
    value = sympy.cancel(-last / first)
    if value.free_symbols and outer.letters:
        # Of rational numbers alone, a quotient with nothing to cancel varies.
        value = _told(value, names)
        if value is None:
            return None
        if value.is_number:
            first, last = sympy.S.One, -value
    with sympy.evaluate(False):
        squared = sympy.Add(sympy.Mul(first**2, under[0]), sympy.Mul(-1, last**2))
    inner = parameters.Reading(squared, variable, names, outer.divided_by_at_a_root())
    return UnderARoot(rest, letter, value, inner) if inner.factors else None


def _told(value, names):
    """`value`, a quotient of polynomials in `names`, where its decimals at two points
    show that it varies; the number it is where it is shown to be the same at every
    point; and None where neither is shown."""
    points = check.Points(check.SEED)
    one, other = (value.subs({name: points.draw() for name in names}) for _ in range(2))
    if decimals.is_told_from_0(one - other):
        return value
    # Where all but one of the names are 0 the number is short.
    for place in [{}] + [{name: 1} for name in names]:
        number = value.subs({name: place.get(name, 0) for name in names})
        if number.is_finite:
            return number if surds.is_zero(sympy.expand_log(value - number, factor=True)) else None
    return None


class UnderARoot:
    """`rest` is the equation with `letter` in place of the root, `value` what the root
    is to be, which varies where it has a name in it, and `inner` the reading of the
    equation its square makes."""

    def __init__(self, rest, letter, value, inner):
        self.rest, self.letter, self.value, self.inner = rest, letter, value, inner
        # Whether what the root is to be is, at some values of the names, no root.
        self.needs_a_sign = bool(value.free_symbols)

    def is_never(self):
        """Whether the root is to be a number that is shown to be no square root, as −3
        and −i are not; None where that is not shown."""
        if self.needs_a_sign:
            return False
        for part in self.value.as_real_imag():
            sign = None if part.has(sympy.re, sympy.im) else decimals.sign(part)[0]
            if sign != 0:
                return None if sign is None else sign < 0
        # One shown to be 0 though it is not written so has longer roots than 0 has.
        return False if self.value == 0 else None

    def solutions(self, checks):
        """The roots, each with its factor, in order and checked, or None where SymPy
        does not write them or one is not shown to be a root."""
        passed = len(checks.passed)
        try:
            checks.root(self.rest, self.letter, self.value)
            found = roots.of_factors(checks, self.inner.factors, self.inner.variable)
        except Failed:
            found = None
        if found is None or not found.is_whole or "numerically" in checks.passed[passed:]:
            del checks.passed[passed:]
            return None
        return {_shorter(root): factor for root, factor in found.roots.items()}


def _shorter(root):
    """A root that is a quotient of polynomials, as (a + b)² where that is shorter than
    a² + 2ab + b² and without a term such as a·(ln 4 − 2 ln 2), and any other as it is."""
    if not all(power.exp.is_Integer for power in root.atoms(sympy.Pow)):
        return root
    split = sympy.expand_log(root, factor=True)
    if split != root:
        split = sympy.expand(split)
        if sympy.count_ops(split) < sympy.count_ops(root) and check.simplified_to_zero(split - root):
            root = split
    other = sympy.factor(root)
    return other if sympy.count_ops(other) < sympy.count_ops(root) and surds.is_zero(other - root) else root


def is_shown_at_all(difference, variable, found):
    """Whether each of the roots `found` is shown to be one at every value of the other
    names at which the equation has a value there. It is not asked of an equation with
    no other name, or without its variable under a root of an even index."""
    if not _is_under_a_root(difference, variable) or not parameters.names_of(difference, variable):
        return True
    values = [difference.subs(variable, root).doit() for root in found]
    # What has no name in it is the same at every value, and was shown to be 0.
    return all(not value.free_symbols or surds.is_zero(value) or surds.is_zero(_joined(value)) for value in values)


def _joined(value):
    """`value` with what is under each root in it written as one quotient, as both are in
    √(1/(a − 1) + 1) − √(a/(a − 1)). It is the same wherever it has a value, and so are
    its roots, as nothing is taken out from under one."""
    def one_quotient(part):
        try:
            return sympy.Pow(sympy.cancel(sympy.together(part.base)), part.exp)
        except (sympy.BasePolynomialError, NotImplementedError):
            return part
    return value.replace(lambda part: part.is_Pow and part.base.free_symbols and _index(part) > 1, one_quotient)


def _is_under_a_root(difference, variable):
    return any(_index(power) % 2 == 0 for power in difference.atoms(sympy.Pow) if power.base.has(variable))


def _index(power):
    """What the exponent of a power divides by: 2 for a square root, and 1 where the
    exponent is no fraction."""
    with sympy.evaluate(True):
        exponent = power.exp.doit()
    return exponent.q if exponent.is_Rational else 1


def _with_letter(part, variable, letter, under):
    """`part` with a power of `letter` for each power of a square root with the variable
    under it, what is under each being put in `under`."""
    if not part.has(variable):
        return part
    # An exponent with a name in it, as (a/a)/2 has, may divide by 0.
    if part.is_Pow and not part.exp.free_symbols and _index(part) == 2:
        under.append(part.base)
        with sympy.evaluate(True):
            count = (2 * part.exp).doit()
        return sympy.Pow(letter, count)
    if not part.args:
        raise _Other()
    return part.func(*(_with_letter(item, variable, letter, under) for item in part.args))
