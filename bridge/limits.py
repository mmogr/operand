"""What each primitive of solve's method (inner.py) is given at most. Past its cap a primitive is not asked,
and what it would have shown is not shown, so the method declines and does not wait: a count and not a clock,
so that a request has one reply however busy the phone is. Each cap is beside the case it was measured on, on
the pinned interpreter in a simulator on a Mac.
"""

# An exact test of whether a number is 0 (surds.py, then SymPy) is given a number of at most this many
# operations, and none that holds a root of a polynomial that is only isolated, or a root of a number that
# is not real (decide.py). The value of ln x − ln(1/(x² − 3)) at the real root of x³ − 3x = 1, written by
# the formula for a cubic with cube roots of numbers that are not real, is 42 operations long and is 0:
# surds.py took 19 s over it and did not show that. The longest test asked in 6,882 saved requests was of
# a number of 60 operations, and took 0.008 s.
MOST_OPERATIONS = 80

# The roots of a polynomial are written by a formula to this degree, and of any degree where it has two
# terms. Past it one with fractions for coefficients has its roots isolated, and any other is declined. A
# root written by the formula for a cubic is the number of the case above, and its decimals have an
# imaginary part that is not told from 0 where the root is real.
MOST_FORMULA_DEGREE = 2

# The highest degree whose roots are isolated. The thirteen candidates of (ln x)¹³ + ln x = 1 took 0.2 s,
# the thirty of (ln x)³⁰ + ln x = 1 took 0.9 s and the sixty of (ln x)⁶⁰ + ln x = 1 took 4.1 s.
MOST_DEGREE = 30

# What is eliminated by a resultant: the degree of the equation, in all it is a polynomial of, times the
# index of each root taken out. √(x + 1) + √(2x − 3) + √(x − 2) = −4 is 1 · 2 · 2 · 2, and was shown to have
# no solution in 0.03 s.
MOST_ELIMINATED = 40

# The absolute values taken by cases, each case one sign of each: the four of
# |x| + |x − 1| + |x − 2| + |x − 3| = 3 make sixteen equations, shown to have no real solution in under 0.01 s.
MOST_CASES = 4

# The choices of the roots of an equation that are tried at a candidate: ∛x + ∛(x + 1) + ∛(x − 1) = −200 has
# 27 at each, and a root of it stood in 0.08 s.
MOST_CHOICES = 27

# The highest power whose roots are each followed, and the candidates of one asking. The 200 of
# (cosh⁻¹ x + 2)²⁰⁰ = 1 are each left out by the range of cosh⁻¹ and each then held to the equation, which
# took 1.7 s.
MOST_CANDIDATES = 200

# A number that is not real has its roots written with the real and the imaginary part of each, as SymPy
# writes them, up to this many operations, and those of a longer one are its principal root times each root
# of 1. Written the first way throughout, the longest solution of (ln(x² − 1) + 1)¹⁵ = 2 has 13,042
# operations and 150 s did not answer it. This way it has 60, and it takes 1 s.
MOST_PARTED = 7

# What undoes a function is written as SymPy makes it of a number of at most this many operations, and is left
# as it is of a longer one. To make e to −√(−1 − tan(2 − cos w)), w a tenth root of −2, which has 31, SymPy
# took 6 s, as it looks for a multiple of πi in it.
MOST_BUILT = 25

# The steps of the recursion in one asking. The 200 candidates of (ln x + 1)²⁰⁰ = 2 take 801.
MOST_STEPS = 1000

# The sizes of the numbers those steps come to, added up, each with what is inside a function counted twice or
# more (decimals.size_written), as SymPy works it out more than once, and a candidate counted three times. It
# is the whole of one asking for every solution, past which the equation stays refused. (ln x + 1)¹⁰⁰ = 2 comes
# to 13,232 and takes 2 s, and the 120 solutions of ln(sin⁻¹(x¹⁰ + 2) + 1)¹³ = 2 come to 30,629 and took 8 s.
# Of 240 powers of a sum of functions of polynomials, to the 30th, none within it took 5 s.
MOST_WORK = 20_000

# The largest exponent of e whose power is worked out in decimals. The candidates of
# (ln ln ln x)⁹ + ln ln ln x = 10¹¹ are e to e to e to a number near 17, and their decimals did not end in
# 60 s: e to the power e¹⁷ has ten million digits before its point, and is not raised again.
MOST_EXPONENT = 10**6

# The rounds of points drawn for the names of an equation, at which a solution that a remark says is none
# at some values is to be one (stands.py): three of them from −2 to 2, three to 16 and three to 128.
# √(x − 3) = m + sinh(−3) has its solution where m is past 10, and it was found in the third round.
MOST_ROUNDS = 3

# The candidates with other names in them of one asking, each of which is written, asked what the equation
# as typed asks and held to the equation at points. The work on them is not counted by the sizes of
# numbers, as they have none. The 30 solutions of (tanh x + b)¹⁵ = c took 4.1 s.
MOST_NAMED = 30

# An expression in names that is not told from 0 at the points is shown to be 0 by SymPy's simplify only
# to this many operations. 2·tanh(x² − x) at a solution of 1/(2·tanh(x² − x)) = ∛c is 38 long and has
# no decimals at the points: simplify worked on it for 8.7 s and showed nothing.
MOST_SIMPLIFIED = 25

# An expression in names is factored, divided or written another way only to this degree once it is
# multiplied out, however few its operations are. −3·cosh(b³/(b + (c³ − b² − 1)⁵)³) is 12 operations long and
# of degree 45: SymPy took 4.6 s to look for what its terms share, and 13.6 s to factor what is under it.
MOST_MULTIPLIED = 30
