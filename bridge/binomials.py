"""The roots of a polynomial of two terms, axⁿ + b, where −b/a is below 0, written as
short as those are where it is above 0.

SymPy writes each root of xⁿ = c as one of them times a root of 1 (`roots_binomial`,
kept here as SYMPYS). For c above 0 the one is ⁿ√c. For c below 0 it is the principal
root of c, which it parts into a real and an imaginary part before it multiplies: so
the real root of x⁷ = −2 came out as −⁷√2·cos²(π/7) − ⁷√2·sin²(π/7), and those of
x⁵ = −3 so long that they were given as decimals.

`roots_binomial` stands in its place wherever SymPy looks for the roots of a polynomial
(`sympy.roots`), put there once when the bridge is loaded, before SymPy's state is
recorded (state.py). SymPy's roots of a polynomial that it only numbers (CRootOf) are not
found so, and none that is written with those is given. With r = −c, above 0:

- where n is odd, (−x)ⁿ is −xⁿ, so the roots are those SymPy writes of xⁿ = r, each
  times −1, and the real one is −ⁿ√r;
- where n is even, they are ⁿ√r times e^(πi(2k + 1)/n) for k from 0 to n − 1, as the
  nth power of each of those is −1 and no two are the same.

Any other polynomial of two terms, as one with c not real or with a name of unknown
sign in it, is left to SymPy. Whatever is written here is put back into the equation
before it is given, as any root is (check.py).
"""

import sympy

SYMPYS = sympy.polys.polyroots.roots_binomial


def roots_binomial(polynomial):
    """The roots of `polynomial`, a SymPy Poly of two terms, one of them a number, which
    SymPy's own code calls by this name."""
    count = polynomial.degree()
    size = sympy.cancel(polynomial.nth(0) / polynomial.nth(count))
    if not size.is_positive:
        return SYMPYS(polynomial)
    if count % 2:
        return [-root for root in SYMPYS(sympy.Poly(polynomial.gen**count - size, polynomial.gen))]
    size, turn = sympy.root(size, count), sympy.I * sympy.pi / count
    return [(size * sympy.exp((2 * place + 1) * turn).expand(complex=True)).expand(power_base=False)
            for place in range(count)]


sympy.polys.polyroots.roots_binomial = roots_binomial
