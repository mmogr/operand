"""The numbers among which is every solution of an equation, found by taking
its structure apart, with numbers for the other names.

What the equation is made of is read as a quotient of polynomials in its
pieces: the largest parts with the variable in them that are no sum, product
or whole power. One piece is solved for and undone, each function on every
branch it has. Several are first made one: logarithms joined, powers of one
base put as powers of one letter, roots multiplied out over every choice of
each, absolute values taken in every case of their signs.

Every step may add numbers that do not solve the equation as it is typed, and
`truth.py` holds each to that. None may lose one. A function with no end of
solutions is undone at the whole numbers from −TURNS to TURNS, and at FAR either
way, which is marked `far`: where that solves the equation too, nothing outside
the function gives its solutions an end.
"""

import itertools
import math

import mpmath as mp

from . import polynomials
from .values import I, NoValue, Unread, fraction, has, value

# The second is a multiple of each whole number to 12, so what it gives inside
# a logarithm taken that many times is what 0 gives.
TURNS, FAR = 3, 27720
ALL_TURNS = (*range(-TURNS, TURNS + 1), -FAR, FAR)
DEEPEST = 12
MOST = 600
# Where structures are worked out to see how they go together.
POINTS = [mp.mpc("0.7319", "0.2113"), mp.mpc("1.3907", "-0.4721"), mp.mpc("2.2741", "0.8317"),
          mp.mpc("0.4177", "-1.1239")]
# The largest denominator of a ratio read as a fraction.
FINEST = 12
WAVES = ("sin", "cos", "tan", "sec", "csc", "cot")
SWELLS = ("sinh", "cosh", "tanh", "coth")
INVERSES = {"asin": mp.sin, "acos": mp.cos, "atan": mp.tan, "asinh": mp.sinh, "acosh": mp.cosh, "atanh": mp.tanh}
OVER = {"sec": "cos", "csc": "sin", "cot": "tan", "coth": "tanh"}
E = ["constant", "e"]


def candidates(equation, name, at):
    """Pairs of a number and whether it is `far`."""
    with mp.workdps(120):
        left, right = equation[1:]
        nothing = [side for side in (left, right) if not has(side, name) and value(side, at) == 0]
        # One side alone where the other is 0, so that a power of it is seen as
        # one: a root that is one many times does not settle in a polynomial.
        part = ["add", left, ["mul", -1, right]] if not nothing else left if nothing[0] is right else right
        return _solved(part, mp.mpc(0), name, at, 0)


def _solved(part, target, name, at, depth):
    """Where `part` is `target`."""
    if part == name:
        return [(target, False)]
    if not has(part, name):
        return []
    if depth > DEEPEST:
        raise Unread("too deep")
    if target == 0:
        whole = fraction(part[2]) if part[0] == "pow" else None
        if whole and whole[1] == 1:
            return _solved(part[1], target, name, at, depth + 1) if whole[0] > 0 else []
        if part[0] in ("mul", "div"):
            parts = part[1:] if part[0] == "mul" else part[1:2]
            return [pair for item in parts for pair in _solved(item, target, name, at, depth + 1)]
    found = _pieces(part, name)
    if len(found) == 1:
        piece = found[0]
        if part == piece:
            return _undone(piece, target, name, at, depth)
        over, under = polynomials.quotient(part, [(piece,) + polynomials.letter(0, 1)], 1, at)
        levels = polynomials.roots(polynomials.plus(over, under, -target)) if over else []
        return _each(piece, levels, name, at, depth)
    for way in (_apart, _logarithms, _sizes, _exponentials, _roots):
        try:
            return way(part, target, found, name, at, depth + 1)
        except Unread:
            continue
    raise Unread("pieces with nothing in common")


def _each(piece, levels, name, at, depth):
    found = [pair for level in levels for pair in _solved(piece, level, name, at, depth + 1)]
    if len(found) > MOST:
        raise Unread("too many")
    return found


def _pieces(part, name):
    """The pieces of a structure, each once."""
    if not has(part, name):
        return []
    if part == name:
        return [part]
    inside = part[1:]
    if part[0] == "pow":
        whole = fraction(part[2])
        inside = part[1:2] if whole and whole[1] == 1 else None
    elif part[0] not in ("add", "mul", "div"):
        inside = None
    if inside is None:
        return [part]
    found = []
    for item in inside:
        found += [piece for piece in _pieces(item, name) if piece not in found]
    return found


def _undone(piece, target, name, at, depth):
    """Where one function, or one power that is not whole, is `target`."""
    head, inside = piece[0], piece[1]
    if head == "pow":
        return _power_undone(piece, target, name, at, depth)
    if head in OVER:
        if target == 0:
            # 1/tan u is 0 where cos u is.
            return _undone(["cos" if head == "cot" else "cosh", inside], target, name, at, depth) \
                if head in ("cot", "coth") else []
        return _undone([OVER[head], inside], 1 / target, name, at, depth)
    turn = 2 * mp.pi
    first, step = None, turn
    if head in ("sqrt", "root"):
        index = 2 if head == "sqrt" else fraction(piece[2])[0]
        first = [target ** index]
    elif head == "abs":
        first = [target, -target]
    elif head in ("ln", "log"):
        first = [mp.exp(target * (mp.log(10) if head == "log" else 1))]
    elif head in INVERSES:
        first = [INVERSES[head](target)]
    if first is not None:
        found = _each(inside, first, name, at, depth)
        if head == "abs" and target.imag == 0 and target.real > 0:
            # |z| = w has a circle of solutions, of which two are taken.
            found += [(z, True) for z, _ in _each(inside, [target * mp.exp(I * a) for a in (1, 2.5)], name, at, depth)]
        return found
    if head == "exp":
        first, step = [mp.log(target)] if target != 0 else [], turn * I
    elif head == "sin":
        first = [mp.asin(target), mp.pi - mp.asin(target)]
    elif head == "cos":
        first = [mp.acos(target), -mp.acos(target)]
    elif head == "tan":
        first, step = [mp.atan(target)] if abs(target ** 2 + 1) > polynomials.NOTHING else [], mp.pi
    elif head == "sinh":
        first, step = [mp.asinh(target), mp.pi * I - mp.asinh(target)], turn * I
    elif head == "cosh":
        first, step = [mp.acosh(target), -mp.acosh(target)], turn * I
    elif head == "tanh":
        first, step = [mp.atanh(target)] if abs(target ** 2 - 1) > polynomials.NOTHING else [], mp.pi * I
    else:
        raise Unread(head)
    return _turned(inside, first, step, name, at, depth)


def _turned(inside, first, step, name, at, depth):
    """Where `inside` is one of `first` and any whole number of steps."""
    found = _each(inside, first, name, at, depth)
    for turn in ALL_TURNS:
        if turn:
            levels = [one + turn * step for one in first]
            found += [(z, far or abs(turn) == FAR) for z, far in _each(inside, levels, name, at, depth)]
    return found


def _power_undone(piece, target, name, at, depth):
    _, base, exponent = piece
    if not has(base, name):
        by = mp.log(value(base, at)) if value(base, at) != 0 else 0
        if target == 0 or by == 0:
            return []
        return _turned(exponent, [mp.log(target) / by], 2 * mp.pi * I / by, name, at, depth)
    if has(exponent, name):
        raise Unread("the variable in a base and its exponent")
    whole = fraction(exponent)
    if not whole:
        by = value(exponent, at)
        if target == 0 or by == 0:
            return _each(base, [target], name, at, depth) if by.real > 0 else []
        found = []
        for turn in ALL_TURNS:
            level = mp.exp((mp.log(target) + 2 * mp.pi * I * turn) / by)
            found += [(z, far or abs(turn) == FAR) for z, far in _each(base, [level], name, at, depth)]
        return found
    p, q = whole
    if target == 0:
        return _each(base, [target], name, at, depth) if p > 0 else []
    level = target ** q if p > 0 else (1 / target) ** q
    first = mp.exp(mp.log(level) / abs(p))
    return _each(base, [first * mp.expjpi(mp.mpf(2 * turn) / abs(p)) for turn in range(abs(p))], name, at, depth)


# Several pieces made one, or taken apart. Each of these raises Unread where
# the equation is not of its kind.

def _lettered(found):
    """Each piece a letter of its own."""
    return [(piece,) + polynomials.letter(place, len(found)) for place, piece in enumerate(found)]


def _apart(part, target, found, name, at, depth):
    """Two pieces, and a product of a factor in each: x·ln x = 2x."""
    if len(found) != 2:
        raise Unread("not two pieces")
    over, under = polynomials.quotient(part, _lettered(found), 2, at)
    over = polynomials.plus(over, under, -target)
    both = polynomials.factors(over) if over else None
    if both is None:
        raise Unread("no product")
    return [pair for piece, factor in zip(found, both)
            for pair in _each(piece, polynomials.roots(factor), name, at, depth)]


def _linear(part, target, found, at):
    """The coefficients c₁, …, and c₀ of a part that is c₁·piece₁ + … + c₀,
    less the target."""
    count = len(found)
    over, under = polynomials.quotient(part, _lettered(found), count, at)
    if len(under) != 1 or any(sum(powers) for powers in under) or any(sum(powers) > 1 for powers in over):
        raise Unread("not a sum of its pieces")
    by, none = next(iter(under.values())), (0,) * count
    ones = [tuple(int(i == j) for j in range(count)) for i in range(count)]
    return [over.get(one, 0) / by for one in ones], over.get(none, 0) / by - target


def _ratios(numbers):
    """The numbers as whole multiples of one, the least there is: the
    multiples, and that one."""
    first = next((number for number in numbers if number != 0), None)
    if first is None:
        raise Unread("nothing but 0")
    found = []
    for number in numbers:
        ratio = number / first
        over = next((q for q in range(1, FINEST + 1)
                     if abs(ratio * q - mp.nint((ratio * q).real)) < mp.mpf(10) ** -30), None)
        if over is None:
            raise Unread("in no ratio of small whole numbers")
        found.append((int(mp.nint((ratio * over).real)), over))
    shared = math.lcm(*(q for _, q in found))
    multiples = [p * shared // q for p, q in found]
    by = math.gcd(*multiples)
    return [multiple // by for multiple in multiples], first * by / shared


def _logarithms(part, target, found, name, at, depth):
    """Σ cᵢ ln uᵢ = c, with the c in ratios of whole numbers: Π uᵢ^cᵢ = e^c."""
    if any(piece[0] not in ("ln", "log") for piece in found):
        raise Unread("not all logarithms")
    numbers, rest = _linear(part, target, found, at)
    powers, by = _ratios([number / (mp.log(10) if piece[0] == "log" else 1) for number, piece in zip(numbers, found)])
    joined = ["mul"] + [["pow", piece[1], power] for piece, power in zip(found, powers)]
    return _solved(joined, mp.exp(-rest / by), name, at, depth)


def _put(part, given):
    """`part` with each structure of the pairs `given` in the place of its first."""
    for old, new in given:
        if part == old:
            return new
    if not isinstance(part, list) or part[0] in ("constant", "decimal"):
        return part
    return [part[0]] + [_put(item, given) for item in part[1:]]


def _sizes(part, target, found, name, at, depth):
    """Absolute values: each case of their signs, for the real solutions."""
    held = [piece for piece in found if piece[0] == "abs"]
    if not held or len(held) > 4:
        raise Unread("no absolute value")
    cases = itertools.product((1, -1), repeat=len(held))
    return [pair for signs in cases for pair in _solved(
        _put(part, [(piece, ["mul", sign, piece[1]]) for piece, sign in zip(held, signs)]), target, name, at, depth)]


def _as_powers(part):
    """`part` with each sine, hyperbolic sine and their like as powers of e."""
    if not isinstance(part, list) or part[0] in ("constant", "decimal"):
        return part
    head, inside = part[0], [_as_powers(item) for item in part[1:]]
    if head == "exp":
        return ["pow", E, inside[0]]
    if head not in WAVES + SWELLS:
        return [head] + inside
    by = ["constant", "i"] if head in WAVES else 1
    up, down = ["pow", E, ["mul", by, inside[0]]], ["pow", E, ["mul", -1, by, inside[0]]]
    sine = ["div", ["add", up, ["mul", -1, down]], ["mul", 2, by]]
    cosine = ["div", ["add", up, down], 2]
    if head in OVER:
        return ["div", cosine, sine] if head in ("cot", "coth") else ["div", 1, cosine if head == "sec" else sine]
    return {"sin": sine, "cos": cosine}.get(head.rstrip("h")) or ["div", sine, cosine]


def _exponentials(part, target, found, name, at, depth):
    """Powers whose exponents go up together: e^(2u) − 3eᵘ = 1."""
    part = _as_powers(part)
    found = _pieces(part, name)
    if any(piece[0] != "pow" or has(piece[1], name) for piece in found):
        raise Unread("not all powers of numbers")
    bases = [value(piece[1], at) for piece in found]
    if any(base in (0, 1) for base in bases):
        raise Unread("a base that is 0 or 1")
    exponents = [["mul", piece[2], mp.log(base)] for piece, base in zip(found, bases)]
    try:
        return _together(part, target, found, exponents, name, at, depth)
    except Unread:
        # 4ˣ + 6ˣ = 9ˣ: with no term left over, each may be divided by one.
        numbers, rest = _linear(part, target, found, at)
        if abs(rest) > polynomials.NOTHING or len(found) < 2:
            raise
        less = [["add", one, ["mul", -1, exponents[-1]]] for one in exponents[:-1]]
        letters = [["pow", E, one] for one in less]
        divided = ["add"] + [["mul", number, letter] for number, letter in zip(numbers, letters)]
        return _together(divided, -numbers[-1], letters, less, name, at, depth)


def _together(part, target, found, exponents, name, at, depth):
    """Powers of e in one letter z = e^(u/m), u the first exponent."""
    lines = [_line(one, exponents[0], name, at) for one in exponents]
    powers, by = _ratios([slope for slope, _ in lines])
    letters = [(piece,) + polynomials.letter(0, 1, power, mp.exp(start))
               for piece, power, (_, start) in zip(found, powers, lines)]
    over, under = polynomials.quotient(part, letters, 1, at)
    levels = [z for z in polynomials.roots(polynomials.plus(over, under, -target)) if z != 0]
    return _turned(exponents[0], [mp.log(z) / by for z in levels], 2 * mp.pi * I / by, name, at, depth)


def _line(one, other, name, at):
    """The numbers a and b for which `one` is a times `other`, plus b."""
    ones = [_value(one, {**at, name: point}) for point in POINTS]
    others = [_value(other, {**at, name: point}) for point in POINTS]
    if others[0] == others[1]:
        raise Unread("a constant")
    slope = (ones[0] - ones[1]) / (others[0] - others[1])
    start = ones[0] - slope * others[0]
    if any(abs(slope * x + start - y) > mp.mpf(10) ** -30 * (1 + abs(y)) for x, y in zip(others, ones)):
        raise Unread("not on one line")
    return slope, start


def _value(part, at):
    try:
        return value(part, at)
    except NoValue:
        raise Unread("no value at a point") from None


def _roots(part, target, found, name, at, depth):
    """Roots of quotients in one letter, and the letter itself: each root goes
    by the product over every choice of it."""
    radicands, letter = [], []
    for piece in found:
        under, _, index = _as_root(piece)
        if index == 1:
            letter += [piece] * (piece not in letter)
        elif under not in [one for one, _ in radicands]:
            radicands.append((under, index))
        for inner in _pieces(under, name) if index > 1 else []:
            letter += [inner] * (inner not in letter)
    if len(letter) != 1 or not 1 <= len(radicands) <= 4:
        raise Unread("no roots of one letter")
    indices = [math.lcm(*(_as_root(piece)[2] for piece in found if _as_root(piece)[0] == under))
               for under, _ in radicands]
    if math.prod(indices) > 24:
        raise Unread("too many choices of roots")
    count = 1 + len(radicands)
    letters, powers = [(letter[0],) + polynomials.letter(0, count)], []
    for place, ((under, _), index) in enumerate(zip(radicands, indices), 1):
        # The root of a/b is s/b, where s to the index is a·b^(index − 1).
        top, bottom = polynomials.quotient(under, letters[:1], count, at)
        powers.append(polynomials.times(top, polynomials.raised(bottom, index - 1)))
        s = polynomials.letter(place, count)[0]
        for piece in found:
            inside, p, q = _as_root(piece)
            if inside == under and piece != letter[0]:
                raised = [polynomials.raised(part, abs(p) * index // q) for part in (s, bottom)]
                letters.append((piece,) + tuple(raised if p > 0 else raised[::-1]))
    over, below = polynomials.quotient(part, letters, count, at)
    over = polynomials.plus(over, below, -target)
    for place, (index, power) in enumerate(zip(indices, powers), 1):
        over = polynomials.norm(over, place, index, power)
    return _each(letter[0], polynomials.roots(over), name, at, depth)


def _as_root(piece):
    """A piece as (u, p, q), where it is u^(p/q)."""
    if isinstance(piece, list):
        if piece[0] == "sqrt":
            return piece[1], 1, 2
        if piece[0] == "root" and fraction(piece[2]):
            return piece[1], 1, fraction(piece[2])[0]
        if piece[0] == "pow" and fraction(piece[2]) and fraction(piece[2])[1] > 1:
            return (piece[1],) + fraction(piece[2])
    return piece, 1, 1
