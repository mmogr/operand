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
# terms. Past it, with fractions for coefficients, they are in the variable itself those that solve writes of
# the polynomial typed alone (roots.py), where each is exact, and otherwise, as in a piece, they are isolated:
# a root written by the formula for a cubic is the number of the case above, and its decimals have an
# imaginary part that is not told from 0 where the root is real. Those of one with i times fractions among its
# coefficients are among the ones of it times its conjugate.
MOST_FORMULA_DEGREE = 2

# The highest degree at which a polynomial whose coefficients are real numbers that are not all fractions has
# its roots written, by SymPy's formula for a cubic: nothing isolates the roots of such a one. e^(3x) + eˣ = π
# is answered in 1.2 s, where it was refused in 0.9 s. A root that is real and is written with roots of numbers
# that are not, as each of t³ − 3t + ln 2 is, has decimals that do not show it to be real: it is not asked
# whether it is, which took 2 s of the three of x³ − (π/2)x² − 29x = −12 and showed nothing, and the equation is
# refused in the time it was. With a coefficient that is not real the formula is not asked:
# (ln(x³ + x + 1) + 1)⁷ = 2 took 11 s to refuse with it and takes 0.2 s. Nor is the formula for a quartic: of
# 382 equations that come to a quartic of such numbers, 29 refused before were answered with it, and 10
# answered or refused in at most 5 s did not end in 10 s, π|x|⁴ + 4|x|³ + 3|x|² + 3|x| = −e² among them, which
# had no solution in 0.03 s.
MOST_WRITTEN_DEGREE = 3

# The highest degree whose roots are isolated. The thirteen candidates of (ln x)¹³ + ln x = 1 took 0.2 s,
# the thirty of (ln x)³⁰ + ln x = 1 took 0.9 s and the sixty of (ln x)⁶⁰ + ln x = 1 took 4.1 s.
MOST_DEGREE = 30

# What is eliminated by a resultant: the degree of the equation, in all it is a polynomial of, times the
# index of each root taken out. √(x + 1) + √(2x − 3) + √(x − 2) = −4 is 1 · 2 · 2 · 2, and was shown to have
# no solution in 0.03 s.
MOST_ELIMINATED = 40

# The absolute values taken by cases, each case one sign of each: the five of
# |x| + |x − 1| + |x − 2| + |x − 3| + |x − 4| = 5 make 32 equations, shown to have no real solution in under 0.03 s.
MOST_CASES = 5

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

# The rounds of points drawn for the names of an equation, at which its solutions are to be ones where what
# they ask is met (stands.py): decide.POINTS in each, from −2 to 2 in the first and farther out or nearer in
# after, each name by a power of its own. √(x − 3) = m + sinh(−3) has its solution where m is past 10.
# (|q − x| − m)·(|q − x| + 4) = c has each of its four at some point of 30 rounds and not of 15.
MOST_ROUNDS = 60

# The solutions with names held to the equation at those points in all, each of which is worked out through
# the whole of it. Whether a statement is met is looked at first, and costs far less.
# (log((ln x − c)⁵))² + c·log((ln x − c)⁵) + a + 1 = 0 is refused in 3.8 s, and answered in 4.2 s at 60.
MOST_HELD = 45

# The parts of those statements worked out at those points in all, each a number, a sum, a product, a power or
# a function. The four solutions of (|q − x| − m)·(|q − x| + 4) = c come to 1,050. To refuse
# (√(|(x + 3)/(x + 1/2)| + b) + 1/2)³ + 1/2 = b took 2.1 s with all of its 8,140, and 1.7 s with these.
MOST_PARTS = 3_000

# The statements of the names that a list of solutions asks which are compared with each other, for one that
# follows from the others to be left out. Past it, and past the statements that may be said of one result
# (coding.MAXIMUM_STATEMENTS), the names are given in their place.
MOST_JOINED = 8

# The terms of a solution to the power of how many solutions there are, for a route's to be told to be the
# method's together (stands._are_the_same): the three of (x + a + b + m + c)³ = k, of up to 6 terms, have 56.
MOST_MATCHED = 100

# The signs of a statement that is said, a quotient counted as the longer of its two parts: about what one
# line of a closed phone holds at the usual text size.
MOST_SHOWN = 20

# The candidates with other names in them of one asking, each of which is written, asked what the equation
# as typed asks and held to the equation at points. The work on them is not counted by the sizes of
# numbers, as they have none. The 30 solutions of (x² + ax + b)¹⁵ = c took 2.5 s.
MOST_NAMED = 30

# An expression in names that is not told from 0 at the points is shown to be 0 by SymPy's simplify only
# to this many operations. 2·tanh(x² − x) at a solution of 1/(2·tanh(x² − x)) = ∛c is 38 long and has
# no decimals at the points: simplify worked on it for 8.7 s and showed nothing.
MOST_SIMPLIFIED = 25

# An expression in names is factored, divided or written another way only to this degree once it is
# multiplied out, however few its operations are. −3·cosh(b³/(b + (c³ − b² − 1)⁵)³) is 12 operations long and
# of degree 45: SymPy took 4.6 s to look for what its terms share, and 13.6 s to factor what is under it.
MOST_MULTIPLIED = 30
