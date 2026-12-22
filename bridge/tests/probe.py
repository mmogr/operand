"""A probe of solve on random trigonometric equations, which shares nothing
with the bridge but the encoded form: it draws equations from a generator
of its own, asks the bridge to solve each, and holds the answer to an
evaluator of its own, in floating point, that works a structure out at a
number.

Of each answer it counts:

- a false solution: a root listed, or a member of a family at a whole number
  from −SPAN to SPAN or one of FAR, at which the two sides are not equal or
  either has no value;
- a missing solution: a real root from −REACH to REACH, found where the
  difference of the sides changes sign or touches 0 on a grid of STEP, that
  is neither listed nor a member; that is counted of an equation said to
  have no solution too;
- a false claim that it has every complex solution: an answer that does not
  say it lists the real ones only, of an equation with a solution off the
  real line that Newton's method reaches from a grid of starts.

The evaluator has no value where it divides by less than TINY, which is how
it sees a pole, so a member at a pole is false. A member too large for a
float to be worked out at, as e to the power of one is, is not judged.
"""

import json

import bridge

PI = 3.141592653589793
E = 2.718281828459045
TINY = 1e-7
REACH = 10.0
STEP = 1 / 1024
SPAN = 25
FAR = (-1000, -997, 997, 1000, 1001)
# How near two roots the grid finds are to be one, and how near a root it
# finds is to a solution given to be that one: where the two sides touch
# three times over, as cos x and tan(x + π/2) do, a float places the root
# only to some millionths.
NEAR = 1e-6
COVERED = 1e-4
# The whole number of a family, as the encoded form names it.
WHOLE = ["constant", "whole-number"]
REAL_ONLY = ("real-solutions-only", "any-whole-number-real-solutions-only",
             "any-whole-number-except-zero-real-solutions-only")
EXCEPT_ZERO = ("any-whole-number-except-zero", "any-whole-number-except-zero-real-solutions-only")


class NoValue(Exception):
    """The structure has no value at the number."""


class Draws:
    """Whole numbers from a xorshift generator, by its seed."""

    def __init__(self, seed):
        self.state = seed

    def below(self, count):
        state = self.state
        state ^= (state << 13) & 0xFFFFFFFFFFFFFFFF
        state ^= state >> 7
        state ^= (state << 17) & 0xFFFFFFFFFFFFFFFF
        self.state = state
        return (state >> 11) % count

    def one(self, items):
        return items[self.below(len(items))]


def _inverse(wave, target):
    """The number from −π/2 to π/2 whose sine or tangent is `target`."""
    low, high = -PI / 2, PI / 2
    for _ in range(80):
        middle = (low + high) / 2
        if wave(middle).real < target:
            low = middle
        else:
            high = middle
    return complex((low + high) / 2)


def _sin(z):
    turned = E ** (1j * z)
    return (turned - 1 / turned) / 2j


def _cos(z):
    turned = E ** (1j * z)
    return (turned + 1 / turned) / 2


def _over(top, bottom):
    if abs(bottom) < TINY:
        raise NoValue
    return top / bottom


def _power(base, exponent):
    if exponent.imag == 0 and exponent.real == int(exponent.real) and abs(exponent) < 64:
        found = complex(1)
        for _ in range(abs(int(exponent.real))):
            found *= base
        return found if exponent.real >= 0 else _over(1, found)
    if base == 0:
        raise NoValue
    return base ** exponent


FUNCTIONS = {
    "sin": _sin, "cos": _cos,
    "tan": lambda z: _over(_sin(z), _cos(z)), "cot": lambda z: _over(_cos(z), _sin(z)),
    "sec": lambda z: _over(1, _cos(z)), "csc": lambda z: _over(1, _sin(z)),
    "sqrt": lambda z: z ** 0.5,
    "asin": lambda z: _inverse(_sin, z.real), "acos": lambda z: PI / 2 - _inverse(_sin, z.real),
    "atan": lambda z: _inverse(lambda t: _sin(t) / _cos(t), z.real),
    "degrees": lambda z: z * PI / 180,
}


def value(structure, x, k=0):
    """The complex number a structure is, with the variable `x` and the
    whole number `k`; or NoValue."""
    if isinstance(structure, int):
        return complex(structure)
    if structure == "x":
        return complex(x)
    head, parts = structure[0], structure[1:]
    if head == "constant":
        return {"pi": complex(PI), "e": complex(E), "whole-number": complex(k)}[parts[0]]
    held = [value(part, x, k) for part in parts]
    if head == "add":
        found = sum(held)
    elif head == "mul":
        found = complex(1)
        for item in held:
            found *= item
    elif head == "div":
        found = _over(held[0], held[1])
    elif head == "pow":
        found = _power(held[0], held[1])
    elif head == "root":
        found = held[0] ** (1 / held[1])
    else:
        found = FUNCTIONS[head](held[0])
    return found


def difference(equation, x):
    """The left side less the right at `x`, real for a real `x`."""
    found = value(equation[1], x) - value(equation[2], x)
    return found.real if isinstance(x, float) else found


def _valued(equation, x):
    try:
        return difference(equation, x)
    except (NoValue, ArithmeticError, ValueError):
        return None


def _crossing(equation, low, high):
    """The root between two points at which the difference differs in sign,
    or None where there is none, as at a pole."""
    at_low = _valued(equation, low)
    for _ in range(70):
        middle = (low + high) / 2
        found = _valued(equation, middle)
        if found is None:
            return None
        if (found < 0) == (at_low < 0):
            low, at_low = middle, found
        else:
            high = middle
    return middle if abs(found) < 1e-7 else None


def _touching(equation, low, high):
    """The root where the size of the difference dips to 0, or None."""
    for _ in range(80):
        third = (high - low) / 3
        first, second = _valued(equation, low + third), _valued(equation, high - third)
        if first is None or second is None:
            return None
        if abs(first) < abs(second):
            high -= third
        else:
            low += third
    found = _valued(equation, (low + high) / 2)
    return (low + high) / 2 if found is not None and abs(found) < 1e-12 else None


def real_roots(equation):
    """The real roots of an equation from −REACH to REACH that the grid
    finds."""
    found = []
    points = [-REACH + STEP * index + 1e-4 * STEP for index in range(int(2 * REACH / STEP))]
    values = [_valued(equation, point) for point in points]
    for index in range(1, len(points)):
        before, here = values[index - 1], values[index]
        if before is None or here is None:
            continue
        root = None
        if here == 0:
            root = points[index]
        elif before and (before < 0) != (here < 0):
            root = _crossing(equation, points[index - 1], points[index])
        elif index + 1 < len(points) and values[index + 1] is not None and before \
                and abs(before) >= abs(here) <= abs(values[index + 1]):
            root = _touching(equation, points[index - 1], points[index + 1])
        if root is not None and all(abs(root - other) > NEAR for other in found):
            found.append(root)
    return found


def complex_root(equation):
    """A solution off the real line that Newton's method settles on, or
    None. Where the difference only dies away, as 1/cos z does far from the
    real line, it is as small a little way off, and that is no solution."""
    for across in range(-6, 7):
        for up in (0.3, -0.3, 1.0, -1.0, 2.5, -2.5):
            z = complex(across, up)
            try:
                for _ in range(60):
                    slope = (difference(equation, z + 1e-6) - difference(equation, z - 1e-6)) / 2e-6
                    z -= difference(equation, z) / slope
                at, beside = abs(difference(equation, z)), abs(difference(equation, z + 0.01))
                if at < 1e-11 and at < 1e-6 * beside and abs(z.imag) > 1e-4 and abs(z) < 50:
                    return z
            except (NoValue, ArithmeticError, ValueError):
                continue
    return None


def _solves(equation, x):
    """Whether the real number `x` solves the equation, to what a float and
    the slope there allow. True where a float cannot hold the sides."""
    try:
        found, left, right = (difference(equation, at) for at in (x, x - 1e-5, x + 1e-5))
    except OverflowError:
        return True
    except (NoValue, ArithmeticError, ValueError):
        return False
    return abs(found) <= 1e-9 * (1 + abs(x)) * (1 + abs(right - left) / 2e-5)


def _listed(reply):
    """The roots and the families of a reply, each family an offset and a
    step, as numbers."""
    form = reply["forms"][0]["expression"]
    roots, families = [], []
    for item in form[1:] if form[0] == "list" else [form]:
        at = [value(item[2], 0, k).real for k in (0, 1, 2)]
        if json.dumps(WHOLE) in json.dumps(item[2]):
            assert abs(at[2] - 2 * at[1] + at[0]) < 1e-9, "a member that is not an offset and a step"
            families.append((at[0], at[1] - at[0]))
        else:
            roots.append(at[0])
    return roots, families


def judged(equation):
    """What the bridge answers `equation` with, and what is wrong with it:
    the kind of answer, and its false solutions, its missing ones, and whether
    it falsely claims every complex one."""
    text = json.dumps(equation, separators=(",", ":"))
    request = '{"version":3,"operation":"solve","expression":%s,"arguments":["x"]}' % text
    reply = json.loads(bridge.reply(request.encode("utf-8")))
    if "failed" in reply and reply["failed"] not in ("no-solution", "no-real-solution"):
        return reply["failed"], [], [], False
    false, complete = [], False
    if "failed" in reply:
        kind, roots, families, hole = reply["failed"], [], [], False
        complete = reply["failed"] == "no-solution"
    else:
        roots, families = _listed(reply)
        remark = reply.get("remark")
        kind, hole = "family" if families else "roots", remark in EXCEPT_ZERO
        complete = remark not in REAL_ONLY and remark != "every-number-except"
        false += [root for root in roots if not _solves(equation, root)]
        for offset, step in families:
            tried = [k for k in list(range(-SPAN, SPAN + 1)) + list(FAR) if k or not hole]
            false += [offset + step * k for k in tried if not _solves(equation, offset + step * k)]
        if reply.get("remark") == "every-number-except":
            return "every-number-except", [], [], False

    def covered(root):
        if any(abs(root - other) < COVERED for other in roots):
            return True
        return any(abs(root - offset - step * round((root - offset) / step)) < COVERED
                   and (round((root - offset) / step) or not hole) for offset, step in families)

    missing = [root for root in real_roots(equation) if not covered(root)]
    return kind, false, missing, complete and complex_root(equation) is not None


def _inside(draws):
    by = draws.one([1, 1, 1, 1, 2, 3, ["div", 1, 2], ["constant", "pi"], -1, ["div", 1, 3], 5])
    plus = draws.one([0, 0, 0, 0, ["div", ["constant", "pi"], 3], ["div", ["constant", "pi"], 4], 1,
                      ["mul", -1, ["div", ["constant", "pi"], 6]], ["div", ["constant", "pi"], 2]])
    scaled = "x" if by == 1 else ["mul", by, "x"]
    return scaled if plus == 0 else ["add", scaled, plus]


def _wave(draws):
    return [draws.one(["sin", "sin", "cos", "cos", "tan", "tan", "cot", "sec", "csc"]), _inside(draws)]


def _level(draws):
    return draws.one([0, 0, 0, 1, -1, ["div", 1, 2], ["div", -1, 2], ["div", ["sqrt", 3], 2], ["div", ["sqrt", 2], 2],
                      ["div", 1, 3], 2, ["sqrt", 3], ["div", 3, 2], -2])


def _less(wave, level):
    return wave if level == 0 else ["add", wave, ["mul", -1, level]]


SHAPES = tuple(range(14))


def equation(draws, shapes=SHAPES):
    """An equation in x drawn from the shapes false answers hide in, those
    numbered in `shapes`: a wave at a level, products and quotients of waves,
    of polynomials and of x − mπ, squares, sums, degrees, and x outside a
    wave."""
    wave, other, level = _wave(draws), _wave(draws), _level(draws)
    x, pi = "x", ["constant", "pi"]
    shape = draws.one(shapes)
    if shape == 0:
        return ["eq", wave, level]
    if shape == 1:
        return ["eq", ["mul", draws.one([2, 3, -1]), wave], level]
    if shape == 2:
        return ["eq", ["mul", wave, other], draws.one([0, 0, 0, level])]
    if shape == 3:
        factor = draws.one([x, ["add", x, -1], ["add", ["pow", x, 2], -4], ["add", x, pi], ["add", ["pow", x, 2], 1]])
        return ["eq", ["mul", factor, wave], 0]
    if shape == 4:
        under = draws.one([x, x, ["add", x, ["mul", draws.one([-1, -2, 1, -1000]), pi]],
                           ["mul", x, ["add", x, ["mul", -1, pi]]], _less(other, level), other])
        return ["eq", ["div", wave, under], 0]
    if shape == 5:
        return ["eq", ["pow", wave, 2], level]
    if shape == 6:
        first, second, third = draws.one([(2, -1, 0), (2, -3, 1), (1, 0, -1), (4, 0, -3), (1, -1, -2), (1, 1, 1)])
        return ["eq", ["add", ["mul", first, ["pow", wave, 2]], ["mul", second, wave], third], 0]
    if shape == 7:
        return ["eq", ["add", wave, other], level]
    if shape == 8:
        return ["eq", wave, other]
    if shape == 9:
        return ["eq", [wave[0], ["degrees", x]], level]
    if shape == 10:
        return draws.one([["eq", wave, ["div", x, 10]], ["eq", ["add", x, wave], 0], ["eq", wave, x]])
    if shape == 11:
        return ["eq", ["mul", ["pow", ["constant", "e"], x], wave], 0]
    if shape == 12:
        return ["eq", ["div", wave, other], level]
    return ["eq", ["div", 1, wave], level]


def run(count, seed=0x0B5E55ED, shapes=SHAPES):
    """The counts of what `judged` finds over `count` equations of `shapes`
    drawn from `seed`, by kind of answer, and each equation with a false or
    a missing solution or a false claim."""
    draws = Draws(seed)
    counts, wrong = {}, []
    for _ in range(count):
        asked = equation(draws, shapes)
        kind, false, missing, claim = judged(asked)
        counts[kind] = counts.get(kind, 0) + 1
        if false or missing or claim:
            wrong.append((asked, kind, false[:3], missing[:3], claim))
    return counts, wrong
