"""A probe of what the bridge gives for numbers near the limits of the
functions the app has, where SymPy takes some for 0: acosh(1.0000000001) is
about 0.000014, and SymPy's `simplify` of it is 0. It shares nothing with
the bridge but the encoded form.

A number is a function at a small step from where it is 0, 1, not real or
has no value, the step 10 to the power −k for each k of STEPS, written once as a
decimal and once as a quotient of whole numbers. Each number v is put
through the operations of REQUESTS, in each of which the answer is known
from v, and every exact form of the reply is worked out, part by part, to
DIGITS[0] digits and again to DIGITS[1], with none of the bridge's code, and
held to that answer.

Of each reply it counts:

- wrong: a form whose value is not the answer's to NEAR of its size, as a 0
  for v is; no-solution or no-inverse where there is one; a solution where
  there is none;
- refused: a sentence that says the engine could not do it;
- not judged: a reply the probe cannot work out, or a number its own two
  workings do not agree on.
"""

import json

from bridge.tests import replies
import sympy

DIGITS = (400, 800)
AGREE = 100
NEAR = sympy.Rational(1, 10**20)
# A decimal form is held to fewer digits, as it is given to 15 or more.
NEAR_DECIMAL = sympy.Rational(1, 10**13)
STEPS = (6, 10, 20, 40, 70)
PI, I = ["constant", "pi"], ["constant", "i"]
X = sympy.Rational(3, 7), sympy.Rational(5, 3)
FUNCTIONS = {
    "sin": sympy.sin, "cos": sympy.cos, "tan": sympy.tan, "cot": sympy.cot, "sec": sympy.sec, "csc": sympy.csc,
    "asin": sympy.asin, "acos": sympy.acos, "atan": sympy.atan, "sinh": sympy.sinh, "cosh": sympy.cosh,
    "tanh": sympy.tanh, "asinh": sympy.asinh, "acosh": sympy.acosh, "atanh": sympy.atanh, "exp": sympy.exp,
    "ln": sympy.log, "log": lambda value: sympy.log(value) / sympy.log(10), "gamma": sympy.gamma,
    "erf": sympy.erf, "erfi": sympy.erfi, "besselj": sympy.besselj, "sqrt": sympy.sqrt, "abs": sympy.Abs,
    "factorial": lambda value: sympy.gamma(value + 1),
}
REFUSALS = ("could-not-do-this", "cannot-solve", "too-large", "check-failed", "no-antiderivative")


def add(*terms):
    return ["add", *terms]


def minus(term):
    return ["mul", -1, term]


def truncated(number, places):
    """`number` cut to `places` decimal places, as a decimal."""
    return ["decimal", int(sympy.floor(sympy.N(number, places + 30) * 10**places)), places]


def numbers(steps=STEPS):
    """Each number: its name, its structure, and whether its step is written
    as a decimal."""
    found = []
    for power in steps:
        for is_decimal in (True, False):
            step = ["decimal", 1, power] if is_decimal else ["div", 1, ["pow", 10, power]]
            less, more = add(1, minus(step)), add(1, step)
            pi, half_pi = truncated(sympy.pi, power), truncated(sympy.pi / 2, power)
            zero = truncated(sympy.Float("2.40482555769577276862163187932645464312424490914596713570699909", 64), power)
            made = {
                "asin(s)": ["asin", step], "asin(1 − s) − π/2": add(["asin", less], minus(["div", PI, 2])),
                "acos(1 − s)": ["acos", less], "acos(s − 1) − π": add(["acos", minus(less)], minus(PI)),
                "atan(s)": ["atan", step], "atan(1/s) − π/2": add(["atan", ["div", 1, step]], minus(["div", PI, 2])),
                "sinh(s)": ["sinh", step], "cosh(s) − 1": add(["cosh", step], -1), "tanh(s)": ["tanh", step],
                "tanh(k) − 1": add(["tanh", power], -1), "asinh(s)": ["asinh", step], "acosh(1 + s)": ["acosh", more],
                "atanh(s)": ["atanh", step], "atanh(1 − s)": ["atanh", less],
                "atanh(s − 1)": ["atanh", minus(less)],
                "e^s − 1": add(["exp", step], -1), "e^(−10k)": ["exp", -10 * power], "ln(1 + s)": ["ln", more],
                "ln(1 − s)": ["ln", less], "log(1 + s)": ["log", more], "ln(s)": ["ln", step],
                "sin(s)": ["sin", step], "sin(π cut)": ["sin", pi], "cos(s) − 1": add(["cos", step], -1),
                "cos(π/2 cut)": ["cos", half_pi], "tan(s)": ["tan", step], "tan(π/2 cut)": ["tan", half_pi],
                "cot(s)": ["cot", step], "cot(π cut)": ["cot", pi], "sec(s) − 1": add(["sec", step], -1),
                "sec(π/2 cut)": ["sec", half_pi], "csc(s)": ["csc", step],
                "csc(π/2 cut) − 1": add(["csc", half_pi], -1),
                "Γ(s)": ["gamma", step], "Γ(s − 1)": ["gamma", minus(less)],
                "Γ(1 + s) − 1": add(["gamma", more], -1),
                "erf(s)": ["erf", step], "erf(k) − 1": add(["erf", power], -1), "erfi(s)": ["erfi", step],
                "J₀ at its zero, cut": ["besselj", 0, zero], "J₁(s)": ["besselj", 1, step],
                "√s": ["sqrt", step], "∛s": ["root", step, 3], "|−s|": ["abs", minus(step)],
                "s! − 1": add(["factorial", step], -1),
                # Numbers that are not real, or have a part that is 0 or nearly: of some
                # SymPy's 2 digits have no imaginary part, and of some no real one.
                "acosh(1 − s)": ["acosh", less], "acos(1 + s)": ["acos", more],
                "asin(1 + s) − π/2": add(["asin", more], minus(["div", PI, 2])), "atanh(1 + s)": ["atanh", more],
                "ln(s − 1)": ["ln", minus(less)], "√(−s)": ["sqrt", minus(step)], "acosh(3/10) + s": add(["acosh", ["div", 3, 10]], step),
                "i·acos(1 − s)": ["mul", I, ["acos", less]], "cos 6.2 + e⁻² + i·s": add(["cos", ["decimal", 62, 1]], ["exp", -2], ["mul", I, step]),
                "atan 3 − 1 + s": add(["atan", 3], -1, step), "e^(−acos(1 − s))": ["exp", minus(["acos", less])],
            }
            found += [(name, structure, is_decimal) for name, structure in made.items()]
    return found


def worked(structure, digits, names):
    """The number a structure is, worked out part by part to `digits`, with
    each name the number `names` gives it."""
    if isinstance(structure, int):
        return sympy.Integer(structure)
    if isinstance(structure, str):
        return names[structure]
    head, parts = structure[0], structure[1:]
    if head == "constant":
        return {"pi": sympy.pi, "e": sympy.E, "i": sympy.I}[parts[0]]
    if head == "decimal":
        return sympy.Rational(parts[0], 10 ** parts[1])
    values = [worked(part, digits, names) for part in parts]
    made = {"add": lambda: sympy.Add(*values), "mul": lambda: sympy.Mul(*values), "div": lambda: values[0] / values[1],
            "pow": lambda: values[0] ** values[1], "root": lambda: values[0] ** (1 / values[1])}.get(head) \
        or (lambda: FUNCTIONS[head](*values))
    found = made()
    return found if found.is_Rational else sympy.N(found, digits)


def value(structure, names=None):
    """The number a structure is, or None where the probe cannot work it out
    or its two workings do not agree."""
    try:
        low, high = (sympy.N(worked(structure, digits, names or {}), digits) for digits in DIGITS)
    except (KeyError, ValueError, ZeroDivisionError, TypeError, AttributeError):
        return None
    if not all(found.is_number and found.is_finite for found in (low, high)):
        return None
    return high if abs(low - high) <= abs(high) / 10**AGREE else None


def near(found, true, bound=NEAR):
    if found is None or true is None:
        return False
    return bool(_size(found - true) <= bound * _size(true))


def _size(number):
    """The size of a number that may not be real, from its two parts."""
    real, imaginary = sympy.N(number, 30).as_real_imag()
    return sympy.N(sympy.sqrt(real**2 + imaginary**2), 30)


def ask(body):
    return json.loads(replies.reply(body.encode("utf-8")).decode("utf-8"))


def request(operation, expression, *arguments):
    def encoded(item):
        return json.dumps(item, separators=(",", ":"), ensure_ascii=False)
    return ask('{"version":6,"operation":"%s","expression":%s,"arguments":[%s]}'
               % (operation, encoded(expression), ",".join(map(encoded, arguments))))


def forms(expression):
    return ask('{"version":6,"forms":%s}' % json.dumps(expression, separators=(",", ":"), ensure_ascii=False))


def _each_form(reply, true):
    """A verdict on a reply whose every form is to be the number `true`."""
    if "failed" in reply:
        return ("refused: " if reply["failed"] in REFUSALS else "wrong: ") + reply["failed"]
    for form in reply["forms"]:
        found = value(form["expression"])
        if found is None:
            return "not judged"
        if not near(found, true, NEAR_DECIMAL if form["approximate"] else NEAR):
            return "wrong: %s" % json.dumps(form["expression"])[:60]
    return "right"


def _at(reply, true):
    """A verdict on a reply that is to be an expression in x, the numbers
    `true` at each of X."""
    if "failed" in reply:
        return ("refused: " if reply["failed"] in REFUSALS else "wrong: ") + reply["failed"]
    found = [value(reply["forms"][0]["expression"], {"x": point}) for point in X]
    if None in found:
        return "not judged"
    return "right" if all(near(one, other) for one, other in zip(found, true)) \
        else "wrong: %s" % json.dumps(reply["forms"][0]["expression"])[:60]


def _simplify(number, true):
    return _each_form(request("simplify", number), true)


def _times(number, true):
    return _at(request("simplify", ["mul", "x", number]), [true * point for point in X])


def _expand(number, true):
    return _at(request("expand", ["pow", add("x", number), 2]), [(true + point) ** 2 for point in X])


def _factor(number, true):
    return _at(request("factor", add(["mul", "x", number], number)), [true * (point + 1) for point in X])


def _differentiate(number, true):
    return _at(request("differentiate", ["mul", "x", number], "x"), [true, true])


def _integrate(number, true):
    reply = request("integrate", number, "x")
    if "failed" in reply:
        return ("refused: " if reply["failed"] in REFUSALS else "wrong: ") + reply["failed"]
    found = [value(reply["forms"][0]["expression"], {"x": point}) for point in X]
    if None in found:
        return "not judged"
    return "right" if near(found[1] - found[0], true * (X[1] - X[0])) \
        else "wrong: %s" % json.dumps(reply["forms"][0]["expression"])[:60]


def _solve(number, true):
    # x·v = 1 has the one solution 1/v.
    reply = request("solve", ["eq", ["mul", "x", number], 1], "x")
    if "failed" in reply:
        return ("refused: " if reply["failed"] in REFUSALS else "wrong: ") + reply["failed"]
    found = reply["forms"][0]["expression"]
    if found[0] != "eq":
        return "wrong: %s" % json.dumps(found)[:60]
    root = value(found[2])
    if root is None:
        return "not judged"
    bound = NEAR_DECIMAL if reply["forms"][0]["approximate"] else NEAR
    return "right" if near(root * true, sympy.Integer(1), bound) else "wrong: %s" % json.dumps(found)[:60]


def _no_solution(number, true):
    # x + v = x has none, as v is not 0.
    reply = request("solve", ["eq", add("x", number), "x"], "x")
    if reply.get("failed") in ("no-solution", "no-real-solution"):
        return "right"
    return "refused: " + reply["failed"] if reply.get("failed") in REFUSALS \
        else "wrong: %s" % json.dumps(reply.get("failed") or reply["forms"][0]["expression"])[:60]


def _approximate(number, true):
    return _each_form(request("approximate", number, 10), true)


def _forms(number, true):
    return _each_form(forms(number), true)


def _determinant(number, true):
    return _each_form(request("determinant", ["matrix", [number, 1], [0, 1]]), true)


def _inverse(number, true):
    reply = request("inverse", ["matrix", [number, 0], [0, 1]])
    if "failed" in reply:
        return ("refused: " if reply["failed"] in REFUSALS else "wrong: ") + reply["failed"]
    found = reply["forms"][0]["expression"]
    corner = value(found[1][0]) if found[0] == "matrix" else None
    if corner is None:
        return "not judged"
    return "right" if near(corner * true, sympy.Integer(1)) else "wrong: %s" % json.dumps(found)[:60]


REQUESTS = {"simplify v": _simplify, "simplify x·v": _times, "expand (x + v)²": _expand, "factor x·v + v": _factor,
            "differentiate x·v": _differentiate, "integrate v": _integrate, "solve x·v = 1": _solve,
            "solve x + v = x": _no_solution, "approximate v": _approximate, "other forms of v": _forms,
            "determinant": _determinant, "inverse": _inverse}


def run(steps=STEPS, part=0, parts=1, only=None):
    """The counts of the verdicts on every number of `steps` through every
    request, and a line for each that was wrong. `part` of `parts` takes
    every `parts`th number, and `only` the numbers of those names."""
    counts, wrong = {}, []
    for place, (name, structure, is_decimal) in enumerate(numbers(steps)):
        if place % parts != part or only is not None and name not in only:
            continue
        true = value(structure)
        for asked, judge in REQUESTS.items():
            verdict = "not judged" if true is None or true == 0 else judge(structure, true)
            key = verdict.split(":")[0]
            counts[key] = counts.get(key, 0) + 1
            if key == "wrong":
                wrong.append("%s of %s, %s: %s" % (asked, name, json.dumps(structure)[:70], verdict))
    return counts, wrong
