"""A request has one reply, whatever process answers it.

To settle a fact of a number, such as whether it is above 0, SymPy asks
the facts that would settle it, and shuffles them first
(`sympy/core/assumptions.py`). The order is drawn from a generator it
seeds from the system as it is loaded, so it is new in every process.
What it finds first decides which of its rules it then takes, and they do
not all come to the same thing: of 8 processes, 3 gave
atanh(1.0000000001) for √(x²) with that number for x, 2 left it as it
was, and 3 gave minus the number. How long a request takes turned on it
too: whether a whole number of thousands of digits is below 0 took 49 s
in the processes that asked first whether it is prime.

So the facts are asked in one order (`ordered`), which stands in for the
shuffle: by name, with those in LAST, the ones that cost most to settle,
after the rest. It is put in place before any other file of the bridge is
loaded (bridge/__init__.py), so SymPy's shuffle is never drawn from, and
the order does not move when a request before it asks one question more. That does not make an answer right; it makes it the same
each time, so that a wrong one can be found and a test can hold a right
one.

What SymPy has found of a number it keeps with the number, in its cache,
so a reply could turn on the requests before it too. With the one order,
and a sign held to the number's decimals (signs.py), none of 2,061
requests asked forward and backward did, so the cache is kept: emptying
it as each request starts costs a line's other forms 1.7 ms and simplify
2.7 ms. Without signs.py 5 of 61 did, each of a number SymPy took for 0
from 2 digits.

Three more things differ between processes, and are fixed with it:

- SymPy tries points drawn from a second generator, as where it asks
  whether an expression is constant and where it factors a polynomial:
  it is seeded as each request starts (`fix`). By the points drawn a
  factoring takes hundredths of a second or does not end, so the seed
  settles time as well as replies: of 368 requests that lean on it, the
  same 12 are slow at each of seeds 0 to 7 and no other moves, and one
  shape that did turn on it is no longer factored (reals.may_be_short).
- A name SymPy makes for its own working (a `Dummy`) is numbered from a
  number drawn as SymPy is loaded, and sets are ordered by it: the
  numbering starts at FIRST.
- Sets of names are ordered by the seed strings are hashed with: the
  interpreter the app starts and the one the scripts start are both given
  the hash seed 0.
"""

import sympy

# The facts that cost most to settle, and are seldom what settles another.
# Whether a whole number is prime or composite is a test for primes of it.
# Whether a number is below 0 or above it, where no rule says, SymPy takes
# from 2 digits of it, worked out each time it asks: by name alone that
# was the third fact asked, and simplify of log(2^3000000) asked it 67
# times at 0.2 s each, 14 s where it takes 0.1 s with these last.
LAST = ("composite", "extended_negative", "extended_positive", "prime")
SEED = 0
# Above every number SymPy draws for the names it made as it was loaded,
# which are below 9,000,000 and the count of them.
FIRST = 10**7
# What "prime" hashes to where strings are hashed with the seed 0.
HASHED = -1221827637576758176


def ordered(facts):
    """Puts the facts SymPy will ask in order, in place, as its shuffle
    did: by name, those in LAST after the rest."""
    facts.sort(key=_place)


def _place(fact):
    return (fact in LAST, fact)


def fix():
    """Seeds the generator SymPy draws its points from, as a request
    starts."""
    sympy.core.random.seed(SEED)


if hash("prime") != HASHED:
    # Neither interpreter is to load the bridge otherwise: replies would
    # differ between processes again, unseen. The tests of each fail at
    # the first request.
    raise ImportError("this interpreter does not hash strings with the seed 0: its PyConfig is to have "
                      "use_hash_seed = 1 and hash_seed = 0, as SymPyEngine/Sources/CPythonInterpreter.swift "
                      "and scripts/engine_python.c set them")
# `sympy.core.assumptions` is a function, which SymPy's package puts over
# the name of the module it is defined in: the module's names are the
# function's globals, and `shuffle` among them is what SymPy calls.
sympy.core.assumptions.__globals__["shuffle"] = ordered
sympy.Dummy._base_dummy_index = FIRST
