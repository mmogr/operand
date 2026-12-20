"""The engine trial's requests, run by SymPy: each is a tree and an
operation, read as data from fixtures/trial.json, with the answer it must
give. The build phase puts both files in the app's site-packages, and the
app calls `count`, `bytecode`, `cold`, `warm`, `written` and `sample`.

A tree is a whole number, a symbol's name, or a list of a head and its
children: `["pow", ["add", "x", 1], 10]`. A head not in HEADS, or an
operation not in OPERATIONS, is an error; nothing in the file is run as
code. `match` says how an answer is compared:

- form: the result is the answer's tree as SymPy writes it, so an
  unexpanded expansion is wrong;
- value: their difference, or that of each entry of a matrix, simplifies to
  zero, and the result holds no operation left undone, such as an integral
  handed back as it was given;
- roots: each root differs from one answer of its own by zero, in any order,
  `n` standing for any whole number in a family of them;
- digits: the result prints as the answer's text.
"""

import functools
import json
import os
import statistics
import sys
from array import array
from importlib.util import MAGIC_NUMBER
from time import perf_counter

import sympy
from sympy.core.cache import clear_cache

WARM_RUNS = 10

CONSTANTS = {"pi": sympy.pi, "e": sympy.E, "infinity": sympy.oo}
HEADS = {
    "add": sympy.Add,
    "mul": sympy.Mul,
    "pow": sympy.Pow,
    "div": lambda over, under: over / under,
    "sqrt": sympy.sqrt,
    "exp": sympy.exp,
    "ln": sympy.log,
    "sin": sympy.sin,
    "cos": sympy.cos,
    "asin": sympy.asin,
    "atan": sympy.atan,
    "eq": sympy.Eq,
    "list": lambda *items: list(items),
    "tuple": sympy.Tuple,
}
OPERATIONS = {
    "expand": sympy.expand,
    "factor": sympy.factor,
    "simplify": sympy.simplify,
    "solve": lambda equation, symbol: sympy.solveset(equation, symbol, sympy.S.Reals),
    "solve linear system": lambda equations, symbols: sympy.linsolve(equations, *symbols),
    "partial fractions": sympy.apart,
    "differentiate": sympy.diff,
    "integrate": sympy.integrate,
    "limit": sympy.limit,
    "sum": sympy.summation,
    # SymPy's n is the power of the first term left out.
    "series": lambda of, symbol, at, power: sympy.series(of, symbol, at, power + 1).removeO(),
    "determinant": lambda matrix: matrix.det(),
    "inverse": lambda matrix: matrix.inv(),
    "eigenvalues": lambda matrix: matrix.eigenvals(multiple=True),
    "row reduce": lambda matrix: matrix.rref()[0],
    "digits": lambda of, count: sympy.N(of, int(count)),
    "factorial": sympy.factorial,
}
UNDONE = (sympy.Integral, sympy.Derivative, sympy.Limit, sympy.Sum, sympy.Product, sympy.Subs, sympy.Determinant,
          sympy.Inverse)


def build(tree):
    if isinstance(tree, int):
        return sympy.Integer(tree)
    if isinstance(tree, str):
        return sympy.Symbol(tree)
    head, children = tree[0], tree[1:]
    if head == "constant":
        return CONSTANTS[children[0]]
    if head == "matrix":
        return sympy.Matrix([[build(entry) for entry in row] for row in children])
    return HEADS[head](*[build(child) for child in children])


def roots(result):
    """The roots a solver gave, with `n` for the whole number of a family."""
    if isinstance(result, sympy.Union):
        return [root for part in result.args for root in roots(part)]
    if isinstance(result, sympy.ImageSet) and result.base_set == sympy.S.Integers:
        return [result.lamda(sympy.Symbol("n"))]
    if isinstance(result, (list, sympy.FiniteSet)):
        return list(result)
    raise ValueError("not a set of roots: %s" % (result,))


def zero(difference):
    if isinstance(difference, sympy.MatrixBase):
        difference = difference.flat()
    entries = difference if isinstance(difference, list) else [difference]
    return all(sympy.simplify(entry) == 0 for entry in entries)


def difference(left, right):
    if isinstance(left, sympy.Tuple):
        return [one - other for one, other in zip(left, right, strict=True)]
    return left - right


def correct(request, result):
    match, answer = request["match"], request["answer"]
    if match == "digits":
        return str(result) == answer
    if match == "form":
        return result == build(answer)
    if match == "value":
        return not result.has(*UNDONE) and zero(result - build(answer))
    if match == "roots":
        left = roots(result)
        for expected in map(build, answer):
            found = next((root for root in left if zero(difference(root, expected))), None)
            if found is None:
                return False
            left.remove(found)
        return not left
    raise ValueError("no such match: %s" % match)


def timed(request):
    """The time to build the request's trees and work it out, and the result."""
    start = perf_counter()
    result = OPERATIONS[request["operation"]](*[build(tree) for tree in request["arguments"]])
    return perf_counter() - start, result


def clear_caches():
    """Empties what SymPy and mpmath keep of the results they have worked out:
    every cache SymPy registers, every functools cache at the top level of a
    module of either, and mpmath's top-level dictionaries and remembered
    digits of pi and the like. What they build once for any request, such as
    the modules and tables an operation loads when it first runs, is kept."""
    clear_cache()
    for name, module in list(sys.modules.items()):
        if name.split(".")[0] not in ("sympy", "mpmath"):
            continue
        for key, value in list(vars(module).items()):
            if type(value).__name__ == "_lru_cache_wrapper":
                value.cache_clear()
            elif name.startswith("mpmath.") and key.endswith("_cache") and isinstance(value, dict):
                value.clear()
            for cell in getattr(value, "__closure__", None) or () if name.startswith("mpmath.") else ():
                if hasattr(cell.cell_contents, "memo_prec"):
                    cell.cell_contents.memo_prec = -1


def count():
    return str(len(REQUESTS))


def bytecode():
    """How many of the modules loaded from a source file have bytecode beside
    it that this interpreter takes without reading the source. A launch
    compiles the rest."""
    specs = [module.__spec__ for module in list(sys.modules.values()) if getattr(module, "__spec__", None)]
    cached = [spec.cached for spec in specs if spec.origin and spec.origin.endswith(".py")]
    compiled = 0
    for path in cached:
        if path and os.path.exists(path):
            with open(path, "rb") as handle:
                # The interpreter's magic number, then the flags: 1 is a hash
                # that is not to be checked.
                compiled += handle.read(8) == MAGIC_NUMBER + b"\1\0\0\0"
    return json.dumps({"modules": len(cached), "compiled": compiled})


def cold(index):
    """The request's time as the first this process is given."""
    request = REQUESTS[index]
    seconds, result = timed(request)
    return json.dumps({"name": request["name"], "cold": seconds, "correct": correct(request, result),
                       "answer": str(result)})


def warm(index):
    """The medians of ten runs that each start with the caches cleared, and
    of ten that keep them, after one run that is not timed."""
    request = REQUESTS[index]
    _, first = timed(request)
    cleared, kept = [], []
    for _ in range(WARM_RUNS):
        clear_caches()
        cleared.append(timed(request))
    for _ in range(WARM_RUNS):
        kept.append(timed(request))
    right = all(correct(request, result) for _, result in [(0, first)] + cleared + kept)
    return json.dumps({"name": request["name"], "correct": right, "answer": str(first),
                       "cleared": statistics.median(seconds for seconds, _ in cleared),
                       "kept": statistics.median(seconds for seconds, _ in kept)})


def sample(step, compiled):
    """1,000 points of sin(a*x) for the <step>th value of a, as doubles: by
    the function SymPy writes once for the tree, or by evaluating the tree."""
    a = 1 + step / 10
    places = [-10 + 20 * place / 999 for place in range(1000)]
    if compiled:
        function = sine_function()
        return array("d", [function(x, a) for x in places]).tobytes()
    x = sympy.Symbol("x")
    tree = sympy.sin(a * x)
    return array("d", [tree.evalf(subs={x: place}) for place in places]).tobytes()


def written():
    """What writing the function `sample` calls takes: the first time, and
    the median of ten more, the caches cleared before each."""
    times = []
    for _ in range(WARM_RUNS + 1):
        sine_function.cache_clear()
        clear_caches()
        start = perf_counter()
        sine_function()
        times.append(perf_counter() - start)
    return json.dumps({"writtenFirst": times[0], "writtenLater": statistics.median(times[1:])})


@functools.cache
def sine_function():
    """Written when first asked for, not when this file is imported, so a cold
    request is the first work SymPy does in its process."""
    x, a = sympy.symbols("x a")
    return sympy.lambdify([x, a], sympy.sin(a * x), "math")


with open(os.path.join(os.path.dirname(__file__), "trial.json"), encoding="utf-8") as fixture:
    REQUESTS = json.load(fixture)["requests"]
