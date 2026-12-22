"""The operations of the table in Sources/Operations/OperationTable.swift, by
their identifiers, each from built SymPy objects to a result's forms,
recording in the request's checks (check.py) how each root and
antiderivative was checked. The templates in the expression and the arguments
are worked out first (templates.py), so each operation works on what they
are worth; limit, sum and product are that and no more, as are
differentiate on a derivative and integrate on an indefinite integral, each
by its own variable.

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
  When a root has no exact form the encoded form can write, as when SymPy
  writes the real roots of x³ − 3x + 1 = 0 with the real and imaginary
  parts of cube roots of complex numbers, or its exact form is more than
  MAXIMUM_EXACT operations long, as each of x⁴ + x + 1 = 0's is, every root
  is given instead as its decimal of DIGITS significant digits, each checked
  at points, and the result is approximate. A root that long shows nothing
  its decimal does not, and substituting it back can take minutes: for
  x⁴ + x + 1 = 0 it ran past three.
- partial fractions writes a quotient of polynomials in the variable as a
  sum of quotients, each with a denominator SymPy cannot factor further over
  the rationals. Anything else says not-rational.
- substitute puts the replacement in place of the variable wherever it is
  free, so the derivative of x² with 2 in place of x is 4. The replacement
  is an expression; an equation, a list or a matrix in its place says
  arguments-do-not-fit.
- series gives the series of an expression in the variable about 0, each
  term whose power of the variable is at most the order, without its
  remainder: a sum of terms, each a number or a name other than the
  variable times a rational power of it, so a Laurent series about a pole,
  such as 1/x + x/6 + ... for 1/sin x, is given. It is worked out from the
  left of 0 and from the right, and the two must be the same: |x|, √(x²)
  and √x, whose series differ on the two sides, say no-series, as does
  anything with no series of powers, such as ln x or e^(1/x).
- integrate gives an antiderivative with no constant, and differentiates it
  and compares before it is given. One SymPy hands back undone says
  no-antiderivative.
- approximate gives a value that is not rational as a decimal of DIGITS
  significant digits, or of more if more are asked for, and a rational value
  as itself, exact. A definite integral, a sum or a product SymPy cannot
  work out exactly is worked out in decimals; one that does not converge
  says so first, where SymPy can tell. The app rounds each decimal to the
  digits it shows (ExpressionCore's DecimalForm), so a value is rounded
  once, in one place.
- A result that fails its check says check-failed and is not given.
- A result has one form. Its other forms come on a request of their own
  (`forms`), from that form alone: the decimal of DIGITS significant digits
  of one that is a number but not a rational, such as 2√2, then its
  factored and its expanded forms, each where it differs from those before;
  an expanded form past the encoded form's bounds is not worked out.
  A rational number has no decimal from the engine: the app works it out
  from the exact value. A result that is not an expression, such as an
  equation, a list of roots or a matrix, and one already approximate, has no
  other form.
"""

import sympy

from . import coding, write
from .sentences import Failed
from .templates import settle

DIGITS = 30
# The functions with a value at every complex number.
DEFINED_EVERYWHERE = (sympy.sin, sympy.cos, sympy.exp, sympy.sinh, sympy.cosh, sympy.Abs, sympy.Piecewise)
# The most operations, as SymPy counts them, in a root given exactly.
MAXIMUM_EXACT = 50
# The highest order of a series that is given.
MAXIMUM_ORDER = 100


def _variable(argument):
    if not isinstance(argument, sympy.Symbol):
        raise Failed("arguments-do-not-fit")
    return argument


def _solve(checks, equation, variable, typed):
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
    ordered = sorted(roots, key=_order)
    # The equation as typed, its templates worked out.
    difference = settle(difference, checks)
    ordered = [root for root in ordered if _defined(difference.subs(variable, root))]
    if not ordered:
        raise Failed("no-solution")
    if all(sympy.count_ops(root) <= MAXIMUM_EXACT and _writable(root) for root in ordered):
        return [sympy.Eq(variable, checks.root(difference, variable, root)) for root in ordered]
    decimals = [sympy.N(root, DIGITS, chop=True) for root in ordered]
    if any(decimal.free_symbols or not decimal.is_number for decimal in decimals):
        raise Failed("could-not-do-this")
    return [sympy.Eq(variable, checks.decimal_root(difference, variable, decimal)) for decimal in decimals]


def _writable(root):
    """Whether the encoded form can write `root` exactly."""
    try:
        write.write(root)
    except Failed:
        return False
    return True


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
    if root.free_symbols or not root.is_number:
        return (1, False, 0.0, 0.0, sympy.default_sort_key(root))
    # The parts are read from the decimal, as SymPy cannot always part a
    # nested radical of complex numbers exactly.
    real, imaginary = (float(part) for part in sympy.N(root, DIGITS, chop=True).as_real_imag())
    return (0, imaginary != 0, real, imaginary, sympy.default_sort_key(root))


def _integrate(checks, integrand, variable):
    variable = _variable(variable)
    return checks.antiderivative(sympy.integrate(integrand, variable), integrand, variable)


def _partial_fractions(_, value, variable):
    return sympy.apart(value, _variable(variable))


def _substitute(_, value, variable, replacement):
    variable = _variable(variable)
    if not isinstance(replacement, sympy.Expr) or isinstance(replacement, sympy.MatrixBase):
        raise Failed("arguments-do-not-fit")
    return value.subs(variable, replacement)


def _series(_, value, variable, order):
    variable = _variable(variable)
    if not isinstance(order, sympy.Integer) or not 1 <= order <= MAXIMUM_ORDER:
        raise Failed("arguments-do-not-fit")
    # SymPy takes a series from the right of 0 unless told otherwise.
    right, left = (sympy.series(value, variable, 0, int(order) + 1, dir=side).removeO() for side in ("+", "-"))
    if sympy.simplify(right - left) != 0:
        raise Failed("no-series")
    kept = []
    for term in sympy.Add.make_args(right):
        coefficient, power = term.as_coeff_exponent(variable)
        if coefficient.has(variable) or not power.is_Rational:
            raise Failed("no-series")
        if power <= order:
            kept.append(term)
    return sympy.Add(*kept)


def _approximate(_, value, count):
    if not isinstance(count, sympy.Integer) or not 1 <= count <= 1000:
        raise Failed("arguments-do-not-fit")
    if value.is_Rational:
        return value
    found = sympy.N(value, max(DIGITS, int(count)))
    if found.has(sympy.zoo, sympy.nan):
        raise Failed("not-defined")
    if found.has(sympy.oo, -sympy.oo):
        raise Failed("not-finite")
    if found.free_symbols or not found.is_number:
        raise Failed("could-not-do-this")
    return found


OPERATIONS = {
    "simplify": lambda _, value: sympy.simplify(value),
    "expand": lambda _, value: sympy.expand(value),
    "factor": lambda _, value: sympy.factor(value),
    "partial-fractions": _partial_fractions,
    "solve": _solve,
    "differentiate": lambda _, value, variable: sympy.diff(value, _variable(variable)),
    "integrate": _integrate,
    "limit": lambda _, value: value,
    "sum": lambda _, value: value,
    "product": lambda _, value: value,
    "series": _series,
    "substitute": _substitute,
    "approximate": _approximate,
}
# The count of arguments each takes, as its parameters in the table.
ARGUMENTS = {"simplify": 0, "expand": 0, "factor": 0, "partial-fractions": 1, "solve": 1, "differentiate": 1,
             "integrate": 1, "limit": 0, "sum": 0, "product": 0, "series": 2, "substitute": 2, "approximate": 1}


def _settled(operation, expression, checks):
    """The expression with its templates worked out. For approximate, one
    SymPy cannot work out exactly is left for its decimal to be worked out
    numerically."""
    try:
        return settle(expression, checks)
    except Failed as failed:
        if operation == "approximate" and failed.key in ("no-antiderivative", "could-not-do-this"):
            return expression
        raise


def _is_own_template(operation, expression, arguments):
    """Whether `expression` is the template of `operation` by the variable it
    is given: a derivative to differentiate, or an indefinite integral to
    integrate, by its own variable. The operation then works the template
    out, and goes no further."""
    if operation == "differentiate" and isinstance(expression, sympy.Derivative):
        return expression.variable_count == ((arguments[0], 1),)
    if operation == "integrate" and isinstance(expression, sympy.Integral):
        return expression.limits == ((arguments[0],),)
    return False


def work(operation, expression, arguments, checks, typed):
    """The forms of the result of `operation`, each a SymPy object and whether
    it is approximate. What it checks, it records in `checks`. `typed` is the
    expression as typed, built with nothing worked out (build.as_typed),
    which solve checks its roots against."""
    if len(arguments) != ARGUMENTS[operation]:
        raise Failed("arguments-do-not-fit")
    settled = _settled(operation, expression, checks)
    arguments = [settle(argument, checks) for argument in arguments]
    found = settled if _is_own_template(operation, expression, arguments) else \
        OPERATIONS[operation](checks, settled, *arguments, *([typed] if operation == "solve" else []))
    if operation == "approximate":
        return [(found, not found.is_Rational)]
    # A result with a decimal in it, as roots given as decimals are, is
    # approximate, and has no other form.
    approximate = any(item.has(sympy.Float) for item in (found if isinstance(found, list) else [found]))
    return [(found, approximate)]


def forms(value):
    """`value`, exact, then its other forms, each a SymPy object and whether
    it is approximate, as the docstring above says."""
    found = [(value, False)]
    if not isinstance(value, sympy.Expr) or isinstance(value, sympy.MatrixBase) or value.has(sympy.Float):
        return found
    if value.is_number and not value.is_Rational and value.is_finite:
        decimal = sympy.N(value, DIGITS)
        if decimal.is_number and decimal.has(sympy.Float):
            found.append((decimal, True))
    expanded = [] if _expands_past_bounds(value) else [sympy.expand(value)]
    for form in [sympy.factor(value)] + expanded:
        if all(form != other for other, approximate in found if not approximate):
            found.append((form, False))
    return found


def _expands_past_bounds(value):
    """Whether expanding `value` gives a power of a sum more terms than the
    encoded form holds nodes, as (a + b + c + d + e + f)^40 does: working
    that out takes minutes, and it could not be sent."""
    for power in value.atoms(sympy.Pow):
        base, exponent = power.args
        if isinstance(base, sympy.Add) and exponent.is_Integer and exponent > 1 \
                and sympy.binomial(len(base.args) + exponent - 1, exponent) > coding.MAXIMUM_NODES:
            return True
    return False
