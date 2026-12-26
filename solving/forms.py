"""The forms people write, of the class ADR 0012 gives: formulas and the
exercises of a course, with numbers filled in at random. An equation of these
is nearer what is typed than one `draws.py` composes, and easier, so the two
sets of figures are kept apart and the grammar's is the one a change is
steered by. A form is the text of an equation (`text.py`), with the name it is
solved for after a semicolon where that is not x.
"""

import random

from . import text

FORMS = {
    "a power": (
        "ℯ^x = {p}", "{b}^x = {p}", "{a}*ℯ^({c}*x) = {p}", "{a}*{b}^x + {d} = {q}", "ℯ^({c}*x+{d}) = {p}",
        "{b}^({c}*x+{d}) = {p}", "{a}*ℯ^(-x/{m}) = {p}", "10^x = {p}", "ℯ^x = -{p}", "{p}*{f}^x = {q}",
        "{b}^(x+1) = {b}^(2*x-{m})", "ℯ^(2*x) = {p}", "{p}*(1+{r})^x = {q}"),
    "powers of one base": (
        "ℯ^(2*x) - {s}*ℯ^x + {pr} = 0", "{b}^(2*x) - {s}*{b}^x + {pr} = 0", "4^x - {s}*2^x + {pr} = 0",
        "ℯ^x + {p}*ℯ^(-x) = {q}", "ℯ^x - {p}*ℯ^(-x) = {k}", "(ℯ^x + {a})^2 = {p}", "(ℯ^x)^2 - {s}*ℯ^x + {pr} = 0",
        "ℯ^(3*x) = {p}*ℯ^x", "1/(ℯ^x + {p}) = {h}"),
    "a logarithm": (
        "ln(x) = {c}", "ln({a}*x+{d}) = {c}", "{a}*ln(x) + {d} = {p}", "log(x) = {c}", "log({p}*x) = {c}",
        "ln(x^2) = {c}", "2*ln(x) = {c}", "ln(x)/ln({b}) = {c}", "ln(x-{k}) = 0", "ln({p}/x) = {c}",
        "{p} = {q} - ln(x)"),
    "logarithms added": (
        "ln(x) + ln(x+{k}) = ln({p})", "ln(x) + ln(x-{k}) = {c}", "ln(x+{k}) - ln(x) = {c}",
        "log(x) + log(x-{k}) = 1", "2*ln(x) = ln({p}*x+{q})", "ln(x+{k}) = ln({p}*x+{d})",
        "ln(x-{k}) + ln(x+{k}) = ln({p})", "ln(x) + ln({p}) = {c}", "ln(x) - ln(x-{k}) = ln({p})",
        "log(x+{p}) - log(x) = 1"),
    "a polynomial in a logarithm": (
        "ln(x)^2 - {s}*ln(x) + {pr} = 0", "ln(x)^2 = {p}", "(ln(x)+{a})^2 = {p}", "ln(x)^3 = {c}", "1/ln(x) = {c}",
        "ln(x)^2 = {p}*ln(x)", "log(x)^2 - {s}*log(x) + {pr} = 0", "(ln(x)-{k})*(ln(x)+{m}) = {p}", "ln(x)^2 = -{p}"),
    "a root": (
        "sqrt(x) = {p}", "sqrt(x) = -{p}", "sqrt({a}*x+{d}) = {p}", "sqrt(x+{k}) = x - {m}", "root(x+{k},3) = {c}",
        "x^(2/3) = {p}", "x^(3/2) = {p}", "sqrt(x^2+{k}) = {p}", "{a}*sqrt(x) + {d} = {p}", "1/sqrt(x) = {p}",
        "sqrt(2*x+{k}) = sqrt(x+{m})", "root(x,4) = {p}", "sqrt({p}-x) = {q}", "x^(1/3) = -{p}", "sqrt(x) = {p}*x"),
    "two roots": (
        "sqrt(x) + sqrt(x+{k}) = {p}", "sqrt(x+{k}) - sqrt(x) = {m}", "sqrt(x+{k}) + sqrt(x-{m}) = {p}",
        "sqrt(2*x+{k}) - sqrt(x) = 1", "sqrt(x) + sqrt({p}-x) = {m}"),
    "a polynomial in a root": (
        "x - {s}*sqrt(x) + {pr} = 0", "(sqrt(x) + {a})^2 = {p}", "x^(2/3) - {s}*x^(1/3) + {pr} = 0",
        "sqrt(x)^3 = {p}", "x + sqrt(x) = {p}", "(sqrt(x)-{k})*(sqrt(x)+{m}) = {p}", "x = {p}*sqrt(x) + {q}",
        "(sqrt(x)+1)^3 = {p}", "1/sqrt(x) + sqrt(x) = {p}"),
    "an absolute value": (
        "abs(x) = {p}", "abs(x-{k}) = {p}", "abs({a}*x+{d}) = {p}", "abs(x-{k}) = -{p}", "abs(x^2-{p}) = {k}",
        "abs(x-{k}) = {b}*x + {d}", "abs(x)^2 - {s}*abs(x) + {pr} = 0", "{a}*abs(x) + {d} = {p}",
        "abs(x-{k}) = abs(x+{m})", "abs(2*x-{k}) = x"),
    "sin, cos, tan": (
        "sin(x) = {w}", "cos({b}*x) = {w}", "tan(x) = {c}", "2*sin(x)^2 - sin(x) - 1 = 0", "sin(x)^2 = {w2}",
        "{b}*sin(x) + 1 = 0", "cos(x)^2 - cos(x) = 0", "tan(x)^2 = 3", "sin(x+{k}) = {w}", "cos(x) = {p}",
        "{b}*cos(x) = 1", "tan({b}*x) = 1",
        "sec(x) = {p}", "csc({b}*x) = 2", "cot(x) = {c}"),
    "an inverse, a hyperbolic": (
        "atan(x) = {u}", "asin(x) = {u}", "acos({b}*x) = {u}", "sinh(x) = {c}", "cosh(x) = {p}", "tanh(x) = {h}",
        "asinh(x) = {c}", "atan(x)^2 = {u}", "asin(x) = {p}", "atan(x) = {p}", "acos(x) = -{u}", "atanh(x) = {c}"),
    "one in another": (
        "ℯ^sqrt(x) = {p}", "ln(sqrt(x)+{a}) = {c}", "sqrt(ln(x)) = {p}", "abs(ln(x)) = {c}", "(ℯ^x + {a})^3 = {p}",
        "ln(ln(x)) = {c}", "ℯ^(x^2) = {p}", "ln(x^2-{k}) = {c}", "2^(x^2-{k}) = {p}", "sqrt(ℯ^x + {k}) = {p}",
        "ln(abs(x)) = {c}", "ℯ^abs(x) = {p}", "sqrt(sqrt(x)+{k}) = {p}", "ℯ^(2*sqrt(x)) - {s}*ℯ^sqrt(x) + {pr} = 0",
        "ln(x)^2 = ln(x^2)", "sqrt(abs(x)-{k}) = {p}", "(ln(x)^2-{p})^2 = {q}"),
    "a product": (
        "(ℯ^x - {p})*(x - {k}) = 0", "x*ln(x) = 0", "(sqrt(x) - {p})*(x + {k}) = 0", "x*ℯ^x = 0",
        "(ln(x) - {c})*(x^2 - {p}) = 0", "(ℯ^x-{p})*(ln(x)-{c}) = 0", "(abs(x)-{p})*(x-{k}) = 0", "ℯ^x*(x^2-{p}) = 0",
        "(x-{k})/ln(x) = 0", "x^2*ℯ^x = {p}*ℯ^x", "x*ln(x) = {p}*x", "x*sqrt(x) = {p}*x"),
    "a polynomial, a quotient": (
        "x^2 - {s}*x + {pr} = 0", "{a}*x + {d} = {p}", "x^3 = {c}", "x^2 = -{p}", "1/x + 1/(x+{k}) = {h}",
        "(x+{k})/(x-{m}) = {p}", "x^4 - {s}*x^2 + {pr} = 0", "x^3 - {s}*x + {m} = 0", "{a}*x^2 + {d}*x = {p}",
        "(x-{k})^2 = {p}", "x/(x+{k}) = {h}", "x^5 = {p}"),
    "in an exponent, names": (
        "A = P*ℯ^(r*t) ; t", "A = P*ℯ^(r*t) ; r", "N = M*ℯ^(-k*t) ; t", "N = M*ℯ^(-k*t) ; k", "y = a*b^x",
        "A = P*(1+r)^t ; t", "A = P*(1+r/n)^(n*t) ; t", "N = M*(1/2)^(t/h) ; t", "N = M*(1/2)^(t/h) ; h", "ℯ^x = a",
        "2^x = a", "a*ℯ^x = b", "ℯ^(a*x) = b", "y = a*ℯ^(b*x) + c", "T = S + D*ℯ^(-k*t) ; t", "a^x = b", "10^x = a",
        "{p}*ℯ^(k*t) = N ; t", "ℯ^(a*x) = {p}", "a^x = {p}", "{b}^x = a", "A = {p}*(1+r)^t ; t", "y = a*b^x ; b",
        "{p}*ℯ^({c}*x) = a", "A = P*{f}^t ; t", "y = a*x^b ; b", "ℯ^(x+a) = b", "ℯ^(2*x) - a*ℯ^x = 0"),
    "in a base, names": (
        "y = a*x^b", "A = P*(1+r)^t ; r", "A = P*(1+r/n)^(n*t) ; r", "x^a = b", "T = k*L^n ; L", "x^a = {p}",
        "y = {p}*x^b", "(x+a)^b = c", "y = a*x^(1/b)", "P*V^g = C ; V", "x^(a/2) = b"),
    "in a logarithm, names": (
        "ln(x) = a", "y = a*ln(x) + b", "ln(a*x) = b", "p = -log(h) ; h", "L = 10*log(I/J) ; I",
        "L = 10*log(I/J) ; J", "ln(x) - ln(a) = b", "ln(x) + ln(a) = b", "ln(x/a) = k*t", "ln(x+a) = b",
        "a*ln(x)^2 = b", "ln(x) + ln(x+a) = b", "log(x) = a", "ln(x) = a + {c}", "ln(x) = ln(a) + ln(b)",
        "{p}*ln(x) = a", "ln(x-a) = {c}", "y = ln(a*x+b)", "ln(x)^2 = a"),
    "under a root, names": (
        "sqrt(x) + sqrt(x+a) = b", "(sqrt(x)+a)^2 = b", "sqrt(x+a) = b + c", "a*sqrt(x) + b = c",
        "T = 2*π*sqrt(L/g) ; L", "T = 2*π*sqrt(L/g) ; g", "sqrt(x) = a", "v = sqrt(u^2 + 2*a*s) ; s",
        "v = sqrt(u^2 + 2*a*s) ; u", "sqrt(a*x+b) = c*x", "x - a*sqrt(x) = b", "root(x,3) = a", "x^(2/3) = a",
        "c = sqrt(a^2+b^2) ; a", "sqrt(x)+sqrt(a) = b", "sqrt(x+a) = {p}", "(sqrt(x)+a)^2 = {p}", "sqrt(x) = a + {k}",
        "sqrt(x-a) = b*sqrt(x)", "r = sqrt(A/π) ; A", "sqrt(x)^3 = a", "root(x,4) = a"),
    "an absolute value, names": (
        "abs(x-a) = b", "abs(a*x) = b", "abs(x) = a", "abs(x+a) = {p}", "a*abs(x) = b", "abs(x-a) = {p}",
        "abs(x/a) = {p}", "abs(x-a) + b = c", "abs({b}*x-a) = b"),
    "sin, cos, tan, names": (
        "sin(x) = a", "a*sin(x) = b", "tan(x) = a", "cos(a*x) = b", "sin(a*x) = 0", "y = a*sin(b*x)", "cos(x) = a",
        "sin(x+a) = {w}", "atan(x) = a", "sinh(x) = a", "asin(x) = a", "tan(a*x) = 1"),
    "a polynomial, a quotient, names": (
        "a/x = 3", "1/f = 1/u + 1/v ; f", "1/f = 1/u + 1/v ; u", "A = P*(1+r)^5 ; r", "a*x^2 + b*x + c = 0",
        "a*x + b = c*x + d", "R = V/I ; I", "y = (a*x+b)/(c*x+d)", "F = G*m*M/r^2 ; r", "K = m*v^2/2 ; v", "x^2 = a",
        "V = 4*π*r^3/3 ; r", "a*x + {d} = {p}", "x^2 + a*x = {p}", "(x-a)^2 = b", "s = u*t + a*t^2/2 ; t", "x^3 = a"),
}
WHOLES = (2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 16, 20, 25, 27, 100)
# What each letter in braces stands for: most equations have an answer that
# comes out, and some have none.
FILLS = {
    "p": WHOLES, "q": (1, 2, 3, 5, 7, 11, 13, 30, 50), "a": (2, 3, 4, 5, -2, -3, 7), "d": (1, 2, 3, 4, -1, -2, -5, 6),
    "b": (2, 3, 5, 10), "c": (1, 2, 3, -1, -2, 4, "1/2", "-1/2", "3/2", 0), "k": (1, 2, 3, 4, 5, 7, 9),
    "m": (1, 2, 3, 4, 6),
    "h": ("1/2", "1/3", "2/3", "3/4", "1/4", "-1/2", "2"), "f": ("1.05", "1.5", "0.5", "0.9", "1.08", "2.5"),
    "r": ("0.05", "0.08", "0.1", "0.035"), "w2": ("1", "1/2", "1/4", "3/4", "0"),
    "w": ("0", "1/2", "-1/2", "1", "-1", "sqrt(2)/2", "sqrt(3)/2", "1/3", "2", "-sqrt(3)/2", "3/5"),
    "u": ("1", "1/2", "π/4", "π/6", "-1", "π/3", "0", "-π/4", "1/3"),
}
ROOTS = (1, 2, 3, 4, 5, 6), (1, 2, 3, 5, 7, 8)


def _filled(form, draws):
    values = {place: draws.choice(numbers) for place, numbers in FILLS.items()}
    # The sum and the product of two roots, for a quadratic.
    one, other = draws.choice(ROOTS[0]) * draws.choice((1, 1, 1, -1)), draws.choice(ROOTS[1])
    asked, _, name = form.format(s=one + other, pr=one * other, **values).partition(" ; ")
    equation, name = text.question("%s ; %s" % (asked, name or "x"))
    return "%s ; %s" % (text.equation(equation), name)


def drawn(seed, count):
    """About `count` equations from a seed, as many of each kind, as pairs of
    a kind and an equation with the name it is solved for."""
    draws = random.Random(seed)
    for kind, forms in FORMS.items():
        seen, tries, wanted = [], 0, max(1, round(count / len(FORMS)))
        while len(seen) < wanted and tries < 40 * wanted:
            tries += 1
            asked = _filled(draws.choice(forms), draws)
            if asked not in seen:
                seen.append(asked)
        yield from ((kind, asked) for asked in seen)
