"""The heights of a curve: an expression's value, as a double, at each point
asked for. A point is a value of one name, or of two, for a place in the
plane. It answers a request of its own (SampleRequest.swift), and never
gives a result: nothing it works out is exact, or checked.

The structure is made into Python functions once for each request, one for
each node, by the fixed tables HEADS and FUNCTIONS, and the outermost is
called for each point. No code is written or run from text, SymPy is not
asked, and nothing is kept between requests. A head or a function the tables
leave out, as a sum, a limit or Bessel's function, makes the whole expression
one that cannot be sampled, said by cannot-be-sampled.

A curve is over the real numbers, and reads an expression as build.py does:
an odd root of a negative number is real, `log` is the common logarithm, and
an angle in degrees is its number times π/180. A point has no value where any
part of the expression has none, or has one that is not real, so (√x)² has
none at −4. A part too large for a double is infinite, so 1/(1 + e^x) is 0 at
1000, and a point whose value is not finite has none.

What one node costs at a point does not grow with the numbers it is given: a
power and a factorial are worked out in floating point. MAXIMUM_WORK bounds
nodes times points.
"""

import json
import math

from . import coding
from .coding import Name, Refused

PREFIX = b'{"version":%d,"sample":' % coding.VERSION
KEYS = ["version", "sample", "variable", "values", "points"]
# What a request for places in the plane has as well: the second name, and its
# value at each point.
PLANE_KEYS = KEYS + ["upward", "rises"]
MAXIMUM_POINTS = 2000
MAXIMUM_WORK = 2_000_000
# The same for places in the plane, which a curve is found in by many more
# requests: 200 nodes at 2,000 places.
MAXIMUM_PLANE_WORK = 400_000
# The most bits of a whole number an exact exponent is worked out with, so
# its quotient is a double's.
_EXACT_BITS = 1000


class Unsampled(Exception):
    """An expression that has a part the tables do not."""


# Where a function has no value it raises one of these.
NO_VALUE = (ValueError, ZeroDivisionError, OverflowError)


def _nowhere(x):
    raise ValueError("no value")


def _double(number):
    """The double nearest a whole number, or an infinity."""
    try:
        return float(number)
    except OverflowError:
        return math.inf if number > 0 else -math.inf


def _decimal(digits, places):
    # 10 to the power of the places is not worked out when the value is so
    # small that it is 0.
    if places > digits.bit_length() * 30103 // 100000 + 400:
        return 0.0
    try:
        return digits / 10 ** places
    except OverflowError:
        return _double(digits)


def _is_odd(number):
    """Whether a double is an odd whole number."""
    return math.fmod(number, 2) in (1.0, -1.0)


def _power(base, exponent):
    """base to the power exponent, infinite where it is too large. It has no
    value for a negative base unless the exponent is a whole number."""
    try:
        return math.pow(base, exponent)
    except OverflowError:
        return -math.inf if base < 0 and _is_odd(exponent) else math.inf


def _root(radicand, index):
    """The root of an index that depends on the variable."""
    if radicand < 0 and _is_odd(index):
        return -_power(-radicand, 1 / index)
    return _power(radicand, 1 / index)


def _unbounded(function):
    """`function`, which grows past the largest double for large positive
    numbers alone, infinite there."""
    def value(number):
        try:
            return function(number)
        except OverflowError:
            if number > 0:
                return math.inf
            raise
    return value


def _sinh(number):
    try:
        return math.sinh(number)
    except OverflowError:
        return math.copysign(math.inf, number)


_exp, _gamma, _cosh = _unbounded(math.exp), _unbounded(math.gamma), _unbounded(math.cosh)


def _add(parts):
    if len(parts) == 2:
        first, second = parts
        return lambda x: first(x) + second(x)

    def total(x):
        value = 0.0
        for part in parts:
            value += part(x)
        return value
    return total


def _mul(parts):
    if len(parts) == 2:
        first, second = parts
        return lambda x: first(x) * second(x)

    def product(x):
        value = 1.0
        for part in parts:
            value *= part(x)
        return value
    return product


def _of(function):
    """The maker of a node that is `function` of its children's values."""
    def make(parts):
        if len(parts) == 1:
            only, = parts
            return lambda x: function(only(x))
        if len(parts) == 2:
            first, second = parts
            return lambda x: function(first(x), second(x))
        raise Unsampled("the wrong count of children")
    return make


# Each head, and what makes its function from its children's. A power of an
# exact exponent, or of e, is made by _made.
HEADS = {
    "add": _add, "mul": _mul,
    "div": _of(lambda over, under: over / under),
    "pow": _of(_power), "root": _of(_root), "sqrt": _of(math.sqrt), "abs": _of(math.fabs),
    "degrees": _of(math.radians), "factorial": _of(lambda number: _gamma(number + 1)),
}
FUNCTIONS = {
    "sin": math.sin, "cos": math.cos, "tan": math.tan,
    "cot": lambda x: math.cos(x) / math.sin(x), "sec": lambda x: 1 / math.cos(x), "csc": lambda x: 1 / math.sin(x),
    "asin": math.asin, "acos": math.acos, "atan": math.atan,
    "sinh": _sinh, "cosh": lambda x: _cosh(math.fabs(x)), "tanh": math.tanh,
    "asinh": math.asinh, "acosh": math.acosh, "atanh": math.atanh,
    "exp": _exp, "ln": math.log, "log": math.log10, "gamma": _gamma, "erf": math.erf,
}
CONSTANTS = {"pi": math.pi, "e": math.e}


def _is_long(number):
    return number.bit_length() > _EXACT_BITS


def exact(structure, values):
    """The numerator and the denominator, in lowest terms, of a structure
    made of whole numbers by sums, products, quotients and whole powers, or
    None: x^(1/3) has a real root to take where x^0.333 has none."""
    if isinstance(structure, Name):
        value = values.get(structure)
        return (int(value), 1) if value is not None and value.is_integer() else None
    if isinstance(structure, int):
        found = (structure, 1)
    elif structure[0] == "decimal" and structure[2] <= _EXACT_BITS // 4:
        found = (structure[1], 10 ** structure[2])
    elif structure[0] in ("add", "mul", "div", "pow"):
        parts = [exact(child, values) for child in structure[1:]]
        if None in parts or any(_is_long(number) for part in parts for number in part):
            return None
        found = parts[0]
        for over, under in parts[1:]:
            if structure[0] == "add":
                found = (found[0] * under + over * found[1], found[1] * under)
            elif structure[0] == "mul":
                found = (found[0] * over, found[1] * under)
            elif structure[0] == "div":
                found = (found[0] * under, found[1] * over)
            elif under == 1 and abs(over) <= 16:
                top, bottom = found if over >= 0 else (found[1], found[0])
                found = (top ** abs(over), bottom ** abs(over))
            else:
                return None
            if found[1] == 0 or any(map(_is_long, found)):
                return None
    else:
        return None
    if found[1] != 1 and any(map(_is_long, found)):
        return None
    shared = math.gcd(*found) * (1 if found[1] > 0 else -1)
    return found[0] // shared, found[1] // shared


def _exact_power(base, over, under):
    """`base` to the power over/under, real for an odd `under`, as build.py
    has it: the power of the base's size, negative for a negative base where
    `over` is odd too."""
    exponent = _double(over) if under == 1 else over / under
    if under % 2 == 0:
        return lambda x: _power(base(x), exponent)

    def power(x):
        value = base(x)
        size = _power(math.fabs(value), exponent)
        return -size if value < 0 and over % 2 else size
    return power


def _by_its_size(function, otherwise, is_inside=lambda number: True):
    """`function` of a complex number that is real and inside what it is real of, and what it is `otherwise`, with a
    number just under the real line that is on it but for −0.0 taken for one on it."""
    def value(number):
        number = complex(number)
        if number.imag == 0 and is_inside(number.real):
            return complex(function(number.real))
        return otherwise(complex(number.real, number.imag + 0.0))
    return value


def _raised(number):
    size = _exp(number.real)
    return complex(size * math.cos(number.imag), size * math.sin(number.imag)) if size else 0j


def _logarithm(number):
    return complex(math.log(abs(number)), math.atan2(number.imag, number.real))


def _to(base, exponent):
    """The principal power of a complex number."""
    base, exponent = complex(base), complex(exponent)
    if base == 0:
        if exponent.real > 0:
            return 0j
        return 1 / base if exponent else 1 + 0j
    if exponent.imag == 0:
        if base.imag == 0 and base.real > 0:
            return complex(_power(base.real, exponent.real))
        if exponent.real.is_integer() and abs(exponent.real) <= 100:
            return base ** int(exponent.real)
    return EXP(exponent * LN(base))


def _exact_to(base, over, under):
    """The power over/under of a complex number: of a real one the real one, for an odd `under`."""
    exponent = _double(over) if under == 1 else over / under
    real = _exact_power(lambda x: x, over, under)

    def power(x):
        value = complex(base(x))
        return complex(real(value.real)) if under % 2 and under > 1 and value.imag == 0 else _to(value, exponent)
    return power


def _root_of(radicand, index):
    if complex(radicand).imag == 0 and complex(index).imag == 0:
        radicand, index = complex(radicand).real, complex(index).real
        if radicand < 0 and _is_odd(index):
            return complex(_root(radicand, index))
    return _to(radicand, 1 / index)


def _over(over, under):
    # What is over one too large for a double is 0.
    return 0j if math.isinf(complex(under).real) and abs(over) < math.inf else over / under


def _sine(number):
    across, up = number.real, number.imag
    return complex(math.sin(across) * math.cosh(up), math.cos(across) * math.sinh(up))


def _cosine(number):
    across, up = number.real, number.imag
    return complex(math.cos(across) * math.cosh(up), -math.sin(across) * math.sinh(up))


def _tangent(number):
    # Past 20 up it is i to more digits than a double has.
    return math.copysign(1, number.imag) * 1j if abs(number.imag) > 20 else _sine(number) / _cosine(number)


def _root_2(number):
    return _to(number, 0.5)


def _error_function(number):
    """erf of a complex number, by the one of its two series whose terms do not cancel, or far out by its first terms there."""
    if number.real < 0:
        return -_error_function(-number)
    square = number * number
    if abs(number) > 4.5:
        rest = term = 1
        for count in range(1, 12):
            term *= (1 - 2 * count) / (2 * square)
            rest += term
        return 1 - _raised(-square) / (number * math.sqrt(math.pi)) * rest
    is_across, total, term, count = number.real > abs(number.imag), 0j, number, 0
    while abs(term) > 1e-17 * abs(total) and count < 1000:
        count += 1
        total += term if is_across else term / (2 * count - 1)
        term *= 2 * square / (2 * count + 1) if is_across else -square / count
    return 2 / math.sqrt(math.pi) * total * (_raised(-square) if is_across else 1)


def _no_more(number):
    raise Unsampled("a function that is worked out of real numbers alone")


EXP, LN = _by_its_size(_exp, _raised), _by_its_size(math.log, _logarithm, lambda number: number >= 0)
SIN, COS, TAN = _by_its_size(math.sin, _sine), _by_its_size(math.cos, _cosine), _by_its_size(math.tan, _tangent)
ASIN = _by_its_size(math.asin, lambda z: -1j * LN(1j * z + _root_2(1 - z * z)), lambda number: abs(number) <= 1)
# Each function, and each head, of complex numbers: what is not real by its value in logarithms, on a cut from the side
# that SymPy takes it from.
COMPLEX_FUNCTIONS = {
    "sin": SIN, "cos": COS, "tan": TAN,
    "cot": lambda z: COS(z) / SIN(z), "sec": lambda z: 1 / COS(z), "csc": lambda z: 1 / SIN(z),
    "asin": ASIN, "acos": lambda z: math.pi / 2 - ASIN(z),
    "atan": _by_its_size(math.atan, lambda z: 0.5j * (LN(1 - 1j * z) - LN(1 + 1j * z))),
    "sinh": _by_its_size(_sinh, lambda z: -1j * _sine(1j * z)), "cosh": _by_its_size(FUNCTIONS["cosh"], lambda z: _cosine(1j * z)),
    "tanh": _by_its_size(math.tanh, lambda z: -1j * _tangent(1j * z)),
    "asinh": _by_its_size(math.asinh, lambda z: LN(z + _root_2(z * z + 1)) if z.real >= 0 else -LN(_root_2(z * z + 1) - z)),
    "acosh": _by_its_size(math.acosh, lambda z: LN(z + _root_2(z + 1) * _root_2(z - 1)), lambda number: number >= 1),
    "atanh": _by_its_size(math.atanh, lambda z: (LN(1 + z) - LN(1 - z)) / 2, lambda number: abs(number) < 1),
    "exp": EXP, "ln": LN, "log": lambda z: LN(z) / math.log(10),
    "gamma": _by_its_size(_gamma, _no_more), "erf": _by_its_size(math.erf, _error_function),
}
COMPLEX_HEADS = {
    "add": _add, "mul": _mul, "div": _of(_over), "pow": _of(_to), "root": _of(_root_of), "sqrt": _of(_root_2),
    "abs": _of(lambda z: complex(abs(z))), "degrees": _of(lambda z: z * (math.pi / 180)),
    "factorial": _of(lambda z: COMPLEX_FUNCTIONS["gamma"](z + 1)),
}
# What `_made` makes the parts with: the heads, the functions, e to a power, a power that is a fraction, and i.
REAL = HEADS, FUNCTIONS, _exp, _exact_power, _nowhere
COMPLEX = COMPLEX_HEADS, COMPLEX_FUNCTIONS, EXP, _exact_to, lambda x: 1j


def function(structure, variable, values, upward=None, tables=REAL):
    """The function of a double that `structure` is of `variable`, or, with
    `upward`, of a pair of doubles that it is of the two, with each other name
    the double `values` gives it. It gives a double, not always a finite one,
    or raises one of NO_VALUE. With the `tables` COMPLEX it gives a complex
    number, for areas.py: a curve is over the real numbers."""
    if upward is None:
        return _made(structure, {variable: lambda x: x}, values, tables)[0]
    return _made(structure, {variable: lambda place: place[0], upward: lambda place: place[1]}, values, tables)[0]


def _made(structure, variables, values, tables):
    """The function of a structure, and whether it depends on one of the
    `variables`, each with the function that gives its value: a part that does
    not is worked out once."""
    if isinstance(structure, Name):
        if structure in variables:
            return variables[structure], True
        if structure not in values:
            raise Unsampled("a name with no value")
        return _constant(values[structure]), False
    if isinstance(structure, int):
        return _constant(_double(structure)), False
    head, children = structure[0], structure[1:]
    if head == "decimal":
        return _constant(_decimal(*children)), False
    if head == "constant":
        if children[0] == "i":
            # A part that is not real, so no point of a curve has a value.
            return tables[4], False
        if children[0] not in CONSTANTS:
            raise Unsampled("a constant that is not a number")
        return _constant(CONSTANTS[children[0]]), False
    heads, functions_of, exp, exact_power, _ = tables
    if head not in heads and head not in functions_of:
        raise Unsampled("a head the tables leave out")
    parts = [_made(child, variables, values, tables) for child in children]
    functions, varies = [part for part, _ in parts], any(varies for _, varies in parts)
    ratio = None
    if head in ("pow", "root") and len(children) == 2:
        ratio = exact(children[1] if head == "pow" else ["div", 1, children[1]], values)
    if head == "pow" and children[0] == ["constant", "e"]:
        made = _of(exp)(functions[1:])
    elif ratio is not None:
        made = exact_power(functions[0], *ratio)
    elif head in heads:
        made = heads[head](functions)
    elif len(functions) == 1:
        made = _of(functions_of[head])(functions)
    else:
        raise Unsampled("a function of more than one number")
    if not varies:
        try:
            made = _constant(made(0.0))
        except NO_VALUE:
            made = _nowhere
    return made, varies


def _constant(value):
    return lambda x: value


def heights(structure, variable, values, points, upward=None):
    """The value at each point, or None where there is none. With `upward`, a
    second name, each point is a pair."""
    height = function(structure, variable, values, upward)
    found = []
    for point in points:
        try:
            value = height(point)
        except NO_VALUE:
            value = None
        found.append(value if value is not None and math.isfinite(value) else None)
    return found


def _nodes(structure):
    count, pending = 0, [structure]
    while pending:
        item = pending.pop()
        count += 1
        if isinstance(item, list) and item[0] not in ("constant", "decimal", "matrix"):
            pending += item[1:]
    return count


def finite(value):
    return type(value) is float and math.isfinite(value)


def request(data):
    """The expression, the variable, the other names' values, the points and
    the second name, or None, that `data` encodes. With one the points are
    pairs."""
    if len(data) > coding.MAXIMUM_BYTES:
        raise Refused("too many bytes")
    try:
        found = json.loads(data.decode("utf-8"), parse_int=coding.whole, parse_constant=_refused)
    except (ValueError, RecursionError) as error:
        raise Refused(str(error)) from None
    if not isinstance(found, dict) or list(found) not in (KEYS, PLANE_KEYS):
        raise Refused("not a request to sample")
    variable, pairs, points = found["variable"], found["values"], found["points"]
    upward, rises = found.get("upward"), found.get("rises")
    names = [variable] if "upward" not in found else [variable, upward]
    if not all(isinstance(name, str) and coding.is_name(name) for name in names) or len(set(names)) < len(names) \
            or not isinstance(pairs, list) or not isinstance(points, list):
        raise Refused("not a request to sample")
    values = {}
    for pair in pairs:
        if not isinstance(pair, list) or len(pair) != 2 or not isinstance(pair[0], str) \
                or not coding.is_name(pair[0]) or not finite(pair[1]) or pair[0] in values or pair[0] in names:
            raise Refused("not a name and its value")
        values[pair[0]] = pair[1]
    if len(points) > MAXIMUM_POINTS or not all(map(finite, points)):
        raise Refused("not points to sample")
    if len(names) > 1:
        if not isinstance(rises, list) or len(rises) != len(points) or not all(map(finite, rises)):
            raise Refused("not places to sample")
        points = list(zip(points, rises))
    structure = coding.structure(found["sample"])
    if not data.startswith(PREFIX + coding.encoded_structure(structure).encode("utf-8") + b',"variable":"'):
        raise Refused("not the one spelling")
    return structure, variable, values, points, upward


def _refused(text):
    raise Refused("not a number: " + text)


def reply(data):
    """The encoded reply to the encoded request `data`, one that starts with
    PREFIX. SymPy is not run, so its state is neither kept nor put back."""
    try:
        structure, variable, values, points, upward = request(data)
        if _nodes(structure) * len(points) > (MAXIMUM_WORK if upward is None else MAXIMUM_PLANE_WORK):
            return coding.failure("too-large")
        found = heights(structure, variable, values, points, upward)
    except Refused as refused:
        return coding.failure(refused.key)
    except Unsampled:
        return coding.failure("cannot-be-sampled")
    except Exception:  # noqa: BLE001 - every failure leaves as a key
        return coding.failure("could-not-do-this")
    return ('{"version":%d,"heights":%s}' % (coding.VERSION, json.dumps(
        found, separators=(",", ":"), allow_nan=False))).encode("utf-8")
