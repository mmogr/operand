"""A probe of the decimals the bridge gives, which shares nothing with the
bridge but the encoded form: it draws numbers made to cancel from a
generator of its own, asks the bridge to approximate each and for its other
forms, asks it to solve polynomials whose roots it gives as decimals, and
holds every decimal to a value of its own.

The value is worked out part by part from the structure, each part to
DIGITS[0] digits and again to DIGITS[1], far more than the bridge works to,
with no part of the bridge's code. A number the two workings do not agree
on to AGREE digits is not judged.

Of each reply it counts:

- a wrong digit: a part of a decimal that is not the value's part rounded to
  the digits it is given with, to within SLACK of a unit in its last digit;
  or a part left out that is not 0; or a decimal of fewer than FEWEST
  digits;
- a false zero: an exact 0, or a decimal that is 0, of a number that is
  not 0, which a number is by how it was made or by its value;
- an approximate zero: a decimal that is 0 of a number that is 0, which
  says nothing that tells it from the last;
- a refusal: could-not-do-this, and whether the value was there to give;
- a wrong root: an exact one, whole or of rational parts, that the
  polynomial is not exactly 0 at; a decimal that it is; a decimal root that Newton's method, at ROOT_DIGITS digits
  on the polynomial, moves by more than half a unit in its last digit; a
  count of real roots that is not the count of changes of sign of the
  polynomial on a grid of STEP; or a count of roots that is not its degree.
"""

import json

from bridge.tests import replies
import sympy

DIGITS = (4000, 6000)
AGREE = 100
FEWEST = 15
# The most digits a decimal is given to when DIGITS_ASKED or fewer are asked for.
MOST_GIVEN = 30
DIGITS_ASKED = 10
SLACK = sympy.Rational(1, 10**6)
# Below this, against its size or 1, a value is 0: no working of the bridge
# is to as many digits.
NOTHING = sympy.Rational(1, 10**3300)
ROOT_DIGITS = 120
STEP = sympy.Rational(1, 512)
I = ["constant", "i"]
PI = ["constant", "pi"]
FUNCTIONS = {"sin": sympy.sin, "cos": sympy.cos, "tan": sympy.tan, "sinh": sympy.sinh, "cosh": sympy.cosh,
             "tanh": sympy.tanh, "exp": sympy.exp, "ln": sympy.log, "atan": sympy.atan, "erf": sympy.erf,
             "sqrt": sympy.sqrt, "asinh": sympy.asinh}
MODULUS = 2**61 - 1


class Draws:
    """Whole numbers from a seed, by a generator of the probe's own."""

    def __init__(self, seed):
        self.state = seed % MODULUS or 1

    def below(self, limit):
        self.state = self.state * 48271 % MODULUS
        return self.state % limit

    def between(self, low, high):
        return low + self.below(high - low + 1)

    def one(self, items):
        return items[self.below(len(items))]


def add(*terms):
    return ["add", *terms]


def minus(term):
    return ["mul", -1, term]


def tenth(power):
    """10 to the power −`power`."""
    return ["decimal", 1, power]


def worked(structure, digits):
    """The number a structure is, worked out part by part to `digits`."""
    if isinstance(structure, int):
        return sympy.Integer(structure)
    head, parts = structure[0], structure[1:]
    if head == "constant":
        return {"pi": sympy.pi, "e": sympy.E, "i": sympy.I}[parts[0]]
    if head == "decimal":
        return sympy.Rational(parts[0], 10 ** parts[1])
    values = [worked(part, digits) for part in parts]
    made = {"add": lambda: sympy.Add(*values), "mul": lambda: sympy.Mul(*values), "div": lambda: values[0] / values[1],
            "pow": lambda: values[0] ** values[1]}.get(head) or (lambda: FUNCTIONS[head](*values))
    found = made()
    return found if found.is_Rational else sympy.N(found, digits)


def value(structure):
    """The real and imaginary parts of the number a structure is, or None
    where two workings of it do not agree."""
    low, high = (sympy.N(worked(structure, digits), digits).as_real_imag() for digits in DIGITS)
    size = max(abs(part) for part in high)
    for one, other in zip(low, high):
        if abs(one - other) > sympy.Rational(1, 10**AGREE) * max(abs(other), size * NOTHING):
            return None
    return high


def numbers(draws, count):
    """`count` numbers made to cancel: a name for its kind, a structure,
    and whether it is 0 by how it was made, True, False or None."""
    kinds = sorted(KINDS)
    return [(kind,) + KINDS[kind](draws) for kind in (draws.one(kinds) for _ in range(count))]


def _hyperbolic(draws):
    at = ["decimal", draws.between(10, 20000), 1]
    return add(["cosh", at], minus(["sinh", at])), False


def _cosine(draws):
    power = draws.between(1, 80)
    return ["div", add(1, minus(["cos", tenth(power)])), tenth(2 * power)], False


def _exponential(draws):
    # ln(eˣ + 1) − x and (eˣ + 1)/eˣ − 1 are each about e⁻ˣ.
    at = draws.between(1, 3000)
    more = add(["exp", at], 1)
    return draws.one([add(["ln", more], -at), add(["div", more, ["exp", at]], -1)]), False


def _tangent(draws):
    return ["tan", add(["div", PI, 2], minus(tenth(draws.between(1, 300))))], False


def _root(draws):
    power, index = draws.between(1, 300), draws.one([2, 3, 5])
    inside = add(["pow", 10, index * power], 1)
    return add(["pow", inside, ["div", 1, index]], minus(["pow", 10, power])), False


def _conjugate(draws):
    # (1 + √2)ⁿ + (1 − √2)ⁿ is a whole number, twice the nth of 1, 1, 3, 7, …
    count = draws.between(5, 400)
    before, whole = 1, 1
    for _ in range(count - 1):
        before, whole = whole, 2 * whole + before
    power = ["pow", add(1, ["sqrt", 2]), count]
    if draws.below(2):
        return add(power, ["pow", add(1, minus(["sqrt", 2])), count], -2 * whole), True
    return add(power, -2 * whole), False


def _identity(draws):
    at = ["decimal", draws.between(1, 99999), draws.between(0, 4)]
    kind = draws.below(5)
    if kind == 0:
        nothing = add(["pow", ["sin", at], 2], ["pow", ["cos", at], 2], -1)
    elif kind == 1:
        nothing = add(["pow", ["cosh", at], 2], minus(["pow", ["sinh", at], 2]), -1)
    elif kind == 2:
        nothing = add(["sin", ["mul", 2, at]], minus(["mul", 2, ["sin", at], ["cos", at]]))
    elif kind == 3:
        nothing = add(["mul", ["exp", at], ["exp", minus(at)]], -1)
    else:
        nothing = add(["tan", at], minus(["div", ["sin", at], ["cos", at]]))
    if draws.below(2):
        return nothing, True
    return add(nothing, tenth(draws.between(1, 400))), False


def _logarithm(draws):
    small = tenth(draws.between(1, 600))
    if draws.below(2):
        return ["ln", add(1, small)], False
    at = draws.between(2, 999)
    return add(["ln", add(at, small)], minus(["ln", at])), False


def _far(draws):
    if draws.below(2):
        return add(["erf", draws.between(1, 40)], -1), False
    return add(["atan", ["pow", 10, draws.between(1, 300)]], minus(["div", PI, 2])), False


def _complex(draws):
    kind = draws.below(4)
    if kind == 0:
        return ["mul", I, _hyperbolic(draws)[0]], False
    if kind == 1:
        return add(draws.between(1, 9), ["mul", I, _logarithm(draws)[0]]), False
    one, other, index = draws.between(1, 9), draws.between(1, 9), draws.one([3, 5, 7])
    both = [["pow", add(one, part), ["div", 1, index]] for part in (["mul", other, I], ["mul", -other, I])]
    if kind == 2:
        return add(*both), False
    return add(both[0], minus(both[1])), False


def _near(draws):
    # A value less itself rounded to some digits.
    # No power of e to a decimal: SymPy takes e^61.37 for the 6137th power
    # of e^0.01 when it is asked to factor the number for its other forms,
    # and does not finish.
    at = ["decimal", draws.between(1, 9999), draws.between(2, 4)]
    whole = [draws.one(["sin", "cos", "atan", "sqrt", "asinh"]), at]
    digits = draws.between(5, 200)
    rounded = sympy.Integer(sympy.floor(sympy.N(worked(whole, 400), 400) * 10**digits))
    return add(whole, minus(["decimal", int(rounded), digits])), False


def _plain(draws):
    one = [draws.one(["sin", "cos", "atan", "sqrt", "ln", "asinh"]), ["decimal", draws.between(1, 9999), 2]]
    other = [draws.one(["cos", "exp", "sqrt", "cosh"]), ["div", draws.between(1, 99), draws.between(1, 9)]]
    # Of a base above 0: an odd root of a number below 0 is its real root
    # in the bridge, and the principal one here.
    base = [draws.one(["exp", "sqrt", "cosh"]), ["div", draws.between(1, 99), draws.between(1, 9)]]
    power = ["pow", base, ["div", draws.between(-99, 99), draws.between(1, 9)]]
    return draws.one([one, ["mul", one, other], ["div", one, other], add(one, other), power,
                      add(one, ["mul", I, other]), ["mul", one, ["pow", 10, draws.between(-400, 400)]]]), None


KINDS = {"cosh − sinh": _hyperbolic, "(1 − cos t)/t²": _cosine, "eˣ + 1 beside eˣ": _exponential,
         "tan near a pole": _tangent, "a root less a power of 10": _root,
         "(1 + √2)ⁿ less a whole number": _conjugate,
         "an identity": _identity, "ln near 1": _logarithm, "erf and atan far out": _far, "complex": _complex,
         "a value less its digits": _near, "plain": _plain}


def given(reply):
    """What a reply holds, in the order it gives them: for each form, a key
    it failed by, or its structure and whether it is approximate."""
    found = json.loads(reply)
    if "failed" in found:
        return [found["failed"]]
    return [(form["expression"], form["approximate"]) for form in found["forms"]]


def decimal(structure):
    """The real and the imaginary part a written number has, each a whole
    number and the count of places it is over, or None where it is left out;
    or None for what is no number in decimals."""
    def part(item):
        if isinstance(item, list) and item[0] == "mul" and item[1] == -1 and len(item) == 3:
            found = part(item[2])
            return found and (-found[0], found[1])
        if isinstance(item, list) and item[0] == "decimal":
            # A number past 10 to the power MOST_GIVEN is written out with
            # noughts for the digits it is not given to.
            spare = len(str(abs(item[1]))) - MOST_GIVEN if item[2] == 0 else 0
            return (item[1] // 10**spare, -spare) if spare > 0 and item[1] % 10**spare == 0 else (item[1], item[2])
        return (item, 0) if isinstance(item, int) else None

    def imaginary(item):
        if isinstance(item, list) and item[0] == "mul" and item[-1] == I:
            return part(item[1]) if len(item) == 3 else part(item[:-1])
        return None
    if imaginary(structure):
        return None, imaginary(structure)
    if isinstance(structure, list) and structure[0] == "add" and len(structure) == 3:
        real, other = sorted(structure[1:], key=lambda item: imaginary(item) is not None)
        return part(real) and imaginary(other) and (part(real), imaginary(other))
    return part(structure) and (part(structure), None)


def judged(structure, approximate, true, is_nothing):
    """What a form given for a number is: "right", or a line that says how
    it is wrong, or "≈ 0 of 0"; and "not judged" where the probe has no
    value to hold it to."""
    if true is None and is_nothing is None:
        return "not judged"
    zero = is_nothing if true is None else all(abs(part) <= NOTHING * max(1, *map(abs, true)) for part in true)
    if structure == 0 and not approximate:
        return "right" if zero else "a false zero: exact 0"
    if not approximate and true is not None and (isinstance(structure, int) or structure[0] == "div"):
        # A number SymPy knows to be rational, as it does (eˣ + 1) − eˣ.
        exact = sympy.Rational(*(structure[1:] if isinstance(structure, list) else [structure]))
        return "right" if abs(exact - true[0]) + abs(true[1]) <= NOTHING * max(1, abs(exact)) else "a wrong rational"
    parts = decimal(structure)
    if parts is None or not approximate:
        return "no decimal: %s" % json.dumps(structure)[:80]
    if all(part is None or part[0] == 0 for part in parts):
        return "≈ 0 of 0" if zero else "a false zero: ≈ 0"
    if true is None:
        return "not judged"
    size = max(abs(part) for part in true)
    for part, real in zip(parts, true):
        if part is None:
            if abs(real) > NOTHING * size:
                return "a part left out that is not 0"
            continue
        digits = len(str(abs(part[0])))
        if part[0] == 0 or digits < FEWEST:
            return "a part of %d digits" % (0 if part[0] == 0 else digits)
        unit = 1 / sympy.Integer(10) ** part[1]
        if abs(part[0] * unit - real) > (sympy.Rational(1, 2) + SLACK) * unit:
            return "a wrong digit: %s" % json.dumps(structure)[:120]
    return "right"


def ask(body):
    return replies.reply(body.encode("utf-8")).decode("utf-8")


def run(count, seed=20261223, forms=True):
    """The counts of what `count` numbers drawn from `seed` were given as,
    and a line for each that was wrong. Without `forms` the other forms of
    each are not asked for: factoring a number for them takes SymPy 40
    seconds of some of these."""
    counts, wrong = {}, []

    def count_one(what):
        counts[what] = counts.get(what, 0) + 1
    for kind, structure, is_nothing in numbers(Draws(seed), count):
        true = value(structure)
        encoded = json.dumps(structure, separators=(",", ":"), ensure_ascii=False)
        asked = given(ask('{"version":6,"operation":"approximate","expression":%s,"arguments":[%d]}'
                          % (encoded, DIGITS_ASKED)))
        others = given(ask('{"version":6,"forms":%s}' % encoded))[1:] if forms else []
        if isinstance(asked[0], str):
            there = "with a value" if true is not None and any(part != 0 for part in true) else "with none known"
            count_one("refused, %s: %s" % (there, asked[0]))
            verdict = "right"
        else:
            verdict = judged(asked[0][0], asked[0][1], true, is_nothing)
            count_one(verdict.split(":")[0])
        others = [form for form in others if not isinstance(form, str) and (form[1] or form[0] == 0)]
        if others and not isinstance(asked[0], str) and others[0] != asked[0]:
            verdict = "another decimal among its forms: %s" % json.dumps(others[0])[:80]
        elif others and isinstance(asked[0], str):
            verdict = "a decimal among its forms and none when asked"
        if verdict not in ("right", "not judged", "≈ 0 of 0"):
            wrong.append("%s: %s: %s" % (kind, verdict, encoded[:200]))
    return counts, wrong


def polynomials(draws, count):
    """`count` polynomials of whole coefficients, as lists from the highest
    power down, whose roots have no short exact form. None of degree 4:
    SymPy takes minutes to simplify what is left of some when a root as it
    writes it is put back."""
    found = []
    for _ in range(count):
        degree = draws.one([3, 5, 6])
        found.append([draws.between(1, 9)] + [draws.between(-9, 9) for _ in range(degree - 1)]
                     + [draws.one([-7, -5, -3, -1, 1, 3, 5, 7])])
    return found


def at(coefficients, point):
    total = 0
    for coefficient in coefficients:
        total = total * point + coefficient
    return total


def roots(count, seed=20261223):
    """The counts of what solving `count` polynomials drawn from `seed`
    gave, and a line for each that was wrong."""
    counts, wrong = {}, []
    for coefficients in polynomials(Draws(seed), count):
        degree = len(coefficients) - 1
        terms = [["mul", coefficient, ["pow", "x", degree - place]] if place < degree else coefficient
                 for place, coefficient in enumerate(coefficients) if coefficient]
        encoded = json.dumps(["eq", add(*terms), 0], separators=(",", ":"))
        found = given(ask('{"version":6,"operation":"solve","expression":%s,"arguments":["x"]}' % encoded))[0]
        verdict = _roots_judged(coefficients, found)
        counts[verdict.split(":")[0]] = counts.get(verdict.split(":")[0], 0) + 1
        if verdict not in ("right", "exact"):
            wrong.append("%s: %s" % (verdict, encoded))
    return counts, wrong


def _exact(item):
    """The number a structure of whole numbers and i alone is; None for any
    other."""
    if isinstance(item, int):
        return sympy.Integer(item)
    if item == I:
        return sympy.I
    if not isinstance(item, list) or item[0] not in ("add", "mul", "div"):
        return None
    parts = [_exact(part) for part in item[1:]]
    if None in parts:
        return None
    if item[0] == "div":
        return parts[0] / parts[1]
    return sympy.Add(*parts) if item[0] == "add" else sympy.Mul(*parts)


def _roots_judged(coefficients, found):
    if isinstance(found, str):
        return "refused: %s" % found
    listed, approximate = found
    if not approximate:
        return "exact"
    listed = [item[2] for item in (listed[1:] if listed[0] == "list" else [listed])]
    slope = [coefficient * (len(coefficients) - 1 - place) for place, coefficient in enumerate(coefficients[:-1])]
    real = 0
    for item in listed:
        parts = decimal(item)
        whole = _exact(item)
        if whole is not None:
            if sympy.expand(at(coefficients, whole)) != 0:
                return "a wrong exact root: %s" % json.dumps(item)[:80]
            real += whole.is_real
            continue
        if parts is None or parts[0] is None and parts[1] is None:
            return "a root that is no decimal: %s" % json.dumps(item)[:80]
        real += parts[1] is None
        shown = [sympy.Rational(0) if part is None else part[0] / sympy.Integer(10) ** part[1] for part in parts]
        if sympy.expand(at(coefficients, shown[0] + shown[1] * sympy.I)) == 0:
            return "an exact root given as a decimal: %s" % json.dumps(item)[:80]
        point = sympy.N(shown[0] + shown[1] * sympy.I, ROOT_DIGITS)
        for _ in range(8):
            point = sympy.N(point - at(coefficients, point) / at(slope, point), ROOT_DIGITS)
        for part, true in zip(parts, point.as_real_imag()):
            if part is None and abs(true) > sympy.Rational(1, 10 ** (ROOT_DIGITS // 2)):
                return "a root with a part left out that is not 0: %s" % json.dumps(item)[:80]
            unit = part and 1 / sympy.Integer(10) ** part[1]
            if part is not None and (len(str(abs(part[0]))) < FEWEST
                                     or abs(part[0] * unit - true) > (sympy.Rational(1, 2) + SLACK) * unit):
                return "a wrong root: %s" % json.dumps(item)[:120]
    if len(listed) != len(coefficients) - 1:
        return "%d roots of a polynomial of degree %d" % (len(listed), len(coefficients) - 1)
    reach = 1 + max(map(abs, coefficients))
    signs = [at(coefficients, -reach + step * STEP) > 0 for step in range(int(2 * reach / STEP) + 1)]
    changes = sum(1 for one, other in zip(signs, signs[1:]) if one != other)
    return "right" if changes == real else "%d real roots where the sign changes %d times" % (real, changes)
