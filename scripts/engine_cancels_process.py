"""One process of `make engine-cancels`, run by the interpreter python.lock
pins; scripts/engine_cancels.py starts it. As

    engine_cancels_process.py <folders> clean <request>
    engine_cancels_process.py <folders> cancel <seed> <cancels> <answers>
    engine_cancels_process.py <folders> control <seed> <cancels> <answers>

the first prints one request's answer from a process that has done nothing
else, and how long it took; the second cancels that many requests, each at a
random point of that time or its first part, and those in FILLS, and then asks for every request; the third does
the same with the state left as a cancel leaves it, the caches emptied.

A cancel here is a signal whose handler raises KeyboardInterrupt, which is
what PyErr_SetInterruptEx asks the interpreter to run.
"""

import json
import random
import signal
import sys
import time

sys.path[:0] = sys.argv[1].split(":")
import sympy  # noqa: E402
from sympy import (  # noqa: E402
    Eq, Function, I, Integral, Matrix, N, Poly, Q, Rational, S, Symbol, acos, ask, asin, atan, bell, bernoulli,
    besselj, binomial, catalan, cos, cosh, diff, dsolve, erf, euler, exp, factor, factorial, factorint, fibonacci,
    fourier_transform, gamma, gruntz, harmonic, hyper, hyperexpand, integrate, inverse_laplace_transform, isprime,
    laplace_transform, limit, log, mellin_transform, minimal_polynomial, nsimplify, nsolve, oo, pi, primepi,
    residue, rootof, rsolve, series, sieve, simplify, sin, sinh, solve, solveset, sqrt, summation, symbols, tan,
    tanh, trigsimp, zeta,
)

import trial  # noqa: E402
import trial_caches  # noqa: E402
import trial_state  # noqa: E402

# Requests that fill a table, set a mark or load a module when first made.
MORE = {
    "int x^3 e^-x": lambda x: integrate(exp(-x) * x**3, (x, 0, oo)),
    "int J0": lambda x: integrate(besselj(0, x), (x, 0, oo)),
    "int sin x/x": lambda x: integrate(sin(x) / x, (x, 0, oo)),
    "int 1/(1+x^4)": lambda x: integrate(1 / (1 + x**4), x),
    "int x^2 e^-x^2": lambda x: integrate(x**2 * exp(-x**2), (x, -oo, oo)),
    "int log x/(1+x)^2": lambda x: integrate(log(x) / (1 + x) ** 2, x),
    "int e^x/x": lambda x: integrate(exp(x) / x, x),
    "int sin x^2": lambda x: integrate(sin(x**2), x),
    "int x sin x cos x": lambda x: integrate(x * sin(x) * cos(x), x),
    "int sqrt x e^-x": lambda x: integrate(sqrt(x) * exp(-x), (x, 0, oo)),
    "int x J0": lambda x: integrate(x * besselj(0, x), x),
    "int sqrt x asin x": lambda x: integrate(sqrt(x) * asin(x), x),
    "int erf": lambda x: integrate(erf(x), x),
    "dsolve y''+y": lambda x: dsolve(Function("y")(x).diff(x, 2) + Function("y")(x), Function("y")(x)),
    "laplace sin": lambda x: laplace_transform(sin(x), x, Symbol("s"), noconds=True),
    "inverse laplace": lambda x: inverse_laplace_transform(1 / (x**2 + 1), x, Symbol("t", positive=True)),
    "fourier": lambda x: fourier_transform(exp(-x**2), x, Symbol("k")),
    "mellin": lambda x: mellin_transform(exp(-x), x, Symbol("s")),
    "sum 1/k^4": lambda x: summation(1 / x**4, (x, 1, oo)),
    "sum binomial": lambda x: summation(binomial(Symbol("n"), x), (x, 0, Symbol("n"))),
    "limit tan": lambda x: limit((tan(x) - x) / x**3, x, 0),
    "gruntz": lambda x: gruntz((exp(x) + 1) ** (1 / x), x, oo),
    "series tan": lambda x: series(tan(x), x, 0, 8),
    "residue": lambda x: residue(1 / (x**2 * sin(x)), x, 0),
    "factor x^4-y^4": lambda x: factor(x**4 - Symbol("y") ** 4),
    "solve quartic": lambda x: solve(x**4 - 3 * x**2 + 1, x),
    "solveset cos": lambda x: solveset(cos(x) - sin(x), x, S.Reals),
    "solveset sinh": lambda x: solveset(sinh(x) - 1, x, S.Reals),
    "solveset acos": lambda x: solveset(acos(x) - 1, x, S.Reals),
    "trigsimp": lambda x: trigsimp(sin(x) * cos(Symbol("y")) + cos(x) * sin(Symbol("y"))),
    "trigsimp old": lambda x: trigsimp(2 * sin(x) ** 2 + 3 * cos(x) ** 2, method="old"),
    "simplify tanh": lambda x: simplify(sinh(x) / cosh(x)),
    "hyperexpand": lambda x: hyperexpand(hyper([1, 1], [2], x)),
    "N integral": lambda x: N(Integral(exp(-x**2), (x, 0, 1)), 30),
    "5! + 19!": lambda x: factorial(5) + factorial(19),
    "19!": lambda x: factorial(19),
    "N zeta(3)": lambda x: N(zeta(3), 40),
    "N gamma(1/3)": lambda x: N(gamma(Rational(1, 3)), 40),
    "eigenvalues": lambda x: Matrix([[1, 2], [3, 4]]).eigenvals(multiple=True),
    "jordan form": lambda x: Matrix([[2, 1, 0], [0, 2, 1], [0, 0, 3]]).jordan_form()[1],
    "nsolve": lambda x: nsolve(cos(x) - x, x, 1),
    "root of x^5-x-1": lambda x: rootof(x**5 - x - 1, 0).evalf(20),
    "minimal polynomial": lambda x: minimal_polynomial(sqrt(2) + sqrt(3), x),
    "nsimplify": lambda x: nsimplify(4 / (1 + sqrt(5)), [sympy.GoldenRatio]),
    "rsolve": lambda x: rsolve(Function("f")(x + 1) - 2 * Function("f")(x), Function("f")(x), {Function("f")(0): 3}),
    "partition": lambda x: sympy.functions.combinatorial.numbers.partition(20000),
    "totients": lambda x: sum(place * value for place, value in enumerate(sieve.totientrange(1, 3000))),
    "mobius": lambda x: sum(place * value for place, value in enumerate(sieve.mobiusrange(1, 3000))),
    "primepi": lambda x: primepi(20000),
    "factorint": lambda x: sorted(factorint(2**58 - 27).items()),
    "bernoulli(60)": lambda x: bernoulli(60),
    "euler(30)": lambda x: euler(30),
    "harmonic(1/3)": lambda x: harmonic(Rational(1, 3)),
    "harmonic(9, 3)": lambda x: harmonic(9, 3),
    "fibonacci, catalan, bell": lambda x: (fibonacci(90), catalan(20), bell(15)),
    "ask": lambda x: (ask(Q.real(x**2), Q.real(x)), ask(Q.positive(exp(x)), Q.real(x)), isprime(2**61 - 1)),
    "finite field": lambda x: Poly(x**5 + 2 * x + 1, x, modulus=7).factor_list(),
    "complex": lambda x: diff(exp(I * x) * sympy.conjugate(exp(I * x)), x),
    "equation": lambda x: solve(Eq(log(x), 2), x),
}
# Requests that fill a list or an array in place, so a cancel can land
# halfway. Each process cancels each of these as well; one that takes under
# a millisecond, as 19! does, FILL_REPEATS times, as each undo makes it a
# first use again and the fill is a small part of it.
FILLS = ("19!", "totients", "mobius", "partition")
FILL_REPEATS = 20
REQUESTS = [(request["name"], lambda request=request: trial.timed(request)[1]) for request in trial.REQUESTS]
REQUESTS += [(name, lambda work=work: work(symbols("x"))) for name, work in MORE.items()]
armed = False


def leave(whole):
    """What the control does in place of trial_state.finished."""
    if not whole:
        trial_caches.clear_caches()


def interrupt(_number, _frame):
    if armed:
        raise KeyboardInterrupt


def ask_for(index):
    """The answer as text, or the error, as the app would run it."""
    try:
        answer = str(REQUESTS[index][1]())
    except Exception as error:
        trial_state.finished(False)
        return "raised %s: %s" % (type(error).__name__, str(error)[:80])
    trial_state.finished(True)
    return answer


def cancel(index, delay):
    """Whether a cancel sent <delay> into the request landed in it."""
    global armed
    landed = failed = False
    try:
        try:
            armed = True
            # And again every 50 ms, as Cancellable.swift sends it.
            signal.setitimer(signal.ITIMER_REAL, max(delay, 1e-5), 0.05)
            REQUESTS[index][1]()
        finally:
            armed = False
            signal.setitimer(signal.ITIMER_REAL, 0)
    except KeyboardInterrupt:
        landed = True
    except Exception:
        # Spoilt by an earlier cancel, in the control; undone like a cancel.
        failed = True
    start = time.perf_counter()
    trial_state.finished(not (landed or failed))
    return landed, time.perf_counter() - start


def main():
    signal.signal(signal.SIGALRM, interrupt)
    trial_state.record()
    if sys.argv[2] == "clean":
        start = time.perf_counter()
        answer = ask_for(int(sys.argv[3]))
        print(json.dumps([answer, time.perf_counter() - start, len(REQUESTS), REQUESTS[int(sys.argv[3])][0]]))
        return
    if sys.argv[2] == "control":
        trial_state.finished = leave
    seed, cancels = int(sys.argv[3]), int(sys.argv[4])
    with open(sys.argv[5], encoding="utf-8") as handle:
        clean = json.load(handle)
    choose = random.Random(seed)
    sent = []
    for _ in range(cancels):
        index = choose.randrange(len(REQUESTS))
        # A request is quicker once others have loaded what it needs, so half
        # of the cancels are aimed at the first part of its time.
        landed, putting_right = cancel(index, choose.random() * choose.choice((0.3, 1)) * clean[index][1])
        sent.append([REQUESTS[index][0], landed, putting_right])
    names = [name for name, _ in REQUESTS]
    for fill in map(names.index, FILLS):
        for _ in range(FILL_REPEATS if clean[fill][1] < 1e-3 else 1):
            landed, putting_right = cancel(fill, choose.random() * clean[fill][1])
            sent.append([REQUESTS[fill][0], landed, putting_right])
    order = list(range(len(REQUESTS)))
    choose.shuffle(order)
    wrong = []
    for index in order:
        answer = ask_for(index)
        if answer != clean[index][0]:
            wrong.append([REQUESTS[index][0], answer[:200], clean[index][0][:200]])
    print(json.dumps({"sent": sent, "asked": len(order), "wrong": wrong}))


main()
