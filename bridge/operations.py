"""The operations of the table in Sources/Operations/OperationTable.swift, by
their identifiers, each from built SymPy objects to a result: its forms and
whether it was checked.

- solve finds every root of an equation over the complex numbers. One root
  is given as `variable = root`, several as a list of those: the real roots
  first, from least to greatest, then the others by real part and then by
  imaginary part, and a root that is not a number, as for an equation with a
  parameter, after those in SymPy's own order. An equation with no root,
  such as |x| = −1, says no-solution; one every number solves, such as
  x = x, says every-number, as do one SymPy has already found true and one
  whose roots are every complex number; any other set, such as a family,
  says cannot-solve. Each root is substituted back, into the equation as
  typed, with nothing cancelled, before it is given, and a root at which
  that equation has no value, as 0 for x²/x = 0, is no root. An equation
  that is true wherever it has a value, as x/x = 1, says every-number only
  if nothing in it can be undefined; one that might be says cannot-solve. A
  power to a rational exponent whose denominator is odd, as ∛x, is its real
  power, so ∛x = −2 has the root −8.
- partial fractions writes a quotient of polynomials in the variable as a
  sum of quotients, each with a denominator SymPy cannot factor further over
  the rationals. Anything else says not-rational.
- substitute puts the replacement in place of the variable wherever it is
  free, then works out what that leaves, so the derivative of x² with 2 in
  place of x is 4. The replacement is an expression; an equation, a list or
  a matrix in its place says arguments-do-not-fit. A result that still holds
  an integral, a sum, a product, a limit or a derivative SymPy could not work
  out says could-not-do-this, rather than give that as an answer.
- integrate gives an antiderivative with no constant, and differentiates it
  and compares before it is given. One SymPy hands back undone says
  no-antiderivative.
- approximate gives a value that is not rational as a decimal of DIGITS
  significant digits, or of more if more are asked for, and a rational value
  as itself, exact: the app rounds each to the digits it shows
  (ExpressionCore's DecimalForm), so a value is rounded once, in one place.
- A result that fails its check says check-failed and is not given.
- An exact result that is a number but not a rational, such as 2√2, has its
  decimal of DIGITS significant digits as a second form. A rational result
  has none: the app works its decimal out from the exact value.
"""

import sympy

from .sentences import Failed

DIGITS = 30
# The functions with a value at every complex number.
DEFINED_EVERYWHERE = (sympy.sin, sympy.cos, sympy.exp, sympy.sinh, sympy.cosh, sympy.Abs, sympy.Piecewise)
# What SymPy hands back when it could not work an operation out.
UNDONE = (sympy.Integral, sympy.Sum, sympy.Product, sympy.Limit, sympy.Derivative, sympy.Subs)


def _zero(value):
    return sympy.simplify(value) == 0


def _variable(argument):
    if not isinstance(argument, sympy.Symbol):
        raise Failed("arguments-do-not-fit")
    return argument


def _solve(equation, variable, typed):
    variable = _variable(variable)
    if not isinstance(typed, sympy.Equality):
        raise Failed("arguments-do-not-fit")
    # The equation as typed, with nothing cancelled, and odd roots real.
    with sympy.evaluate(False):
        difference = _real_roots(sympy.Add(typed.lhs, sympy.Mul(-1, typed.rhs)))
    # SymPy decides some equations as they are built: x = x is true, and
    # |x| = -1 false.
    if equation is sympy.S.true:
        raise Failed(_every_number(difference, variable))
    if equation is sympy.S.false:
        raise Failed("no-solution")
    roots = sympy.solveset(_real_roots(equation), variable, sympy.S.Complexes)
    if roots is sympy.S.EmptySet:
        raise Failed("no-solution")
    if roots == sympy.S.Complexes:
        raise Failed(_every_number(difference, variable))
    if not isinstance(roots, sympy.FiniteSet):
        raise Failed("cannot-solve")
    ordered = [root for root in sorted(roots, key=_order) if _defined(difference.subs(variable, root))]
    if not ordered:
        raise Failed("no-solution")
    if not all(_zero(difference.subs(variable, root)) for root in ordered):
        raise Failed("check-failed")
    return [sympy.Eq(variable, root) for root in ordered], True


def _real_roots(value):
    """`value` with each power to a rational exponent whose denominator is
    odd, as ∛x is, made the real power, as build.py makes such a power of a
    number: so ∛x = −2 has the root −8, and x = ∛(−8) as typed the root −2."""
    def exponent(part):
        # As typed, 1/3 may be a power of 3 not yet worked out.
        if not (isinstance(part, sympy.Pow) and part.exp.is_number):
            return None
        with sympy.evaluate(True):
            return part.exp.doit()

    def odd(part):
        found = exponent(part)
        return isinstance(found, sympy.Rational) and found.q % 2 == 1 and found.q > 1

    def real(part):
        with sympy.evaluate(True):
            return sympy.real_root(part.base, exponent(part).q) ** exponent(part).p
    return value.replace(odd, real)


def _defined(value):
    """Whether a value has a finite value: a root at which the equation as
    typed divides by zero, as x²/x = 0 does at 0, is no root."""
    return not value.has(sympy.nan, sympy.zoo, sympy.oo, -sympy.oo)


def _every_number(difference, variable):
    """The key for an equation every number solves once worked out: every
    number only if the equation as typed has a value at every number, which
    is so when nothing in it can be undefined but a quotient or a logarithm
    of something with no zero. Anything else, as x/x = 1, undefined at 0, or
    tan x = tan x, undefined where tan x is, which the engine cannot yet say,
    says it cannot solve it."""
    for part in sympy.preorder_traversal(difference):
        if isinstance(part, sympy.Pow) and part.exp.is_negative:
            under = part.base
        elif isinstance(part, sympy.log):
            under = part.args[0]
        elif isinstance(part, sympy.Function) and not isinstance(part, DEFINED_EVERYWHERE):
            return "cannot-solve"
        else:
            continue
        if sympy.solveset(under, variable, sympy.S.Complexes) is not sympy.S.EmptySet:
            return "cannot-solve"
    return "every-number"


def _order(root):
    """Real roots first, from least to greatest, then the rest by real part
    and then by imaginary part; SymPy's own order breaks a tie. A root whose
    parts are not numbers, as when the equation has a parameter, such as
    ±√a for x² = a, comes after those, in SymPy's own order."""
    real, imaginary = root.as_real_imag()
    if not (real.is_number and imaginary.is_number):
        return (1, False, 0.0, 0.0, sympy.default_sort_key(root))
    real, imaginary = (float(sympy.N(part, DIGITS)) for part in (real, imaginary))
    return (0, imaginary != 0, real, imaginary, sympy.default_sort_key(root))


def _integrate(integrand, variable):
    variable = _variable(variable)
    found = sympy.integrate(integrand, variable)
    if found.has(sympy.Integral):
        raise Failed("no-antiderivative")
    if not _zero(sympy.diff(found, variable) - integrand):
        raise Failed("check-failed")
    return found, True


def _partial_fractions(value, variable):
    return sympy.apart(value, _variable(variable)), False


def _substitute(value, variable, replacement):
    variable = _variable(variable)
    if not isinstance(replacement, sympy.Expr) or isinstance(replacement, sympy.MatrixBase):
        raise Failed("arguments-do-not-fit")
    found = value.subs(variable, replacement).doit()
    if found.has(*UNDONE):
        raise Failed("could-not-do-this")
    return found, False


def _approximate(value, count):
    if not isinstance(count, sympy.Integer) or not 1 <= count <= 1000:
        raise Failed("arguments-do-not-fit")
    if value.is_Rational:
        return value, False
    found = sympy.N(value, max(DIGITS, int(count)))
    if found.has(sympy.zoo, sympy.nan):
        raise Failed("not-defined")
    if found.has(sympy.oo, -sympy.oo):
        raise Failed("not-finite")
    if found.free_symbols or not found.is_number:
        raise Failed("could-not-do-this")
    return found, False


OPERATIONS = {
    "simplify": lambda value: (sympy.simplify(value), False),
    "expand": lambda value: (sympy.expand(value), False),
    "factor": lambda value: (sympy.factor(value), False),
    "partial-fractions": _partial_fractions,
    "solve": _solve,
    "differentiate": lambda value, variable: (sympy.diff(value, _variable(variable)), False),
    "integrate": _integrate,
    "substitute": _substitute,
    "approximate": _approximate,
}
# The count of arguments each takes, as its parameters in the table.
ARGUMENTS = {"simplify": 0, "expand": 0, "factor": 0, "partial-fractions": 1, "solve": 1, "differentiate": 1,
             "integrate": 1, "substitute": 2, "approximate": 1}


def work(operation, expression, arguments, typed):
    """The forms of the result of `operation`, each a SymPy object and whether
    it is approximate, and whether the result was checked. `typed` is the
    expression as typed, built with nothing worked out (build.as_typed)."""
    if len(arguments) != ARGUMENTS[operation]:
        raise Failed("arguments-do-not-fit")
    # Solve is given the expression as typed too, to check its roots against.
    found, checked = OPERATIONS[operation](expression, *arguments, *([typed] if operation == "solve" else []))
    if operation == "approximate":
        return [(found, not found.is_Rational)], checked
    forms = [(found, False)]
    if isinstance(found, sympy.Expr) and found.is_number and not found.is_Rational and found.is_finite \
            and not found.has(sympy.Float):
        decimal = sympy.N(found, DIGITS)
        if decimal.is_Float:
            forms.append((decimal, True))
    return forms, checked
