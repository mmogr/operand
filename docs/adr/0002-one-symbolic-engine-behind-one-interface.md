# ADR 0002: One symbolic engine, behind one interface

- **Status:** Accepted, by the change that lands `OperationExampleTests` (issue #118).
- **Date:** 2026-12-19; accepted 2026-12-22
- **Depends on:** nothing
- **Supersedes:** nothing
- **Superseded by:** nothing
- **Log:** which engine it is, is [ADR 0003](0003-the-engine-is-sympy-on-embedded-cpython.md), written from [log-0003.md](log-0003.md)

## Context

A fast core for the common operations with a slower, fuller system behind
it is a common design for a calculator. It gives two systems that can
disagree about the same expression: about a branch cut, about how a result
is simplified, about whether two forms are equal. A person then sees one
answer on one line and a different form of it on the next, with no way to
tell which system produced either.

The app's rule is that a missing answer is acceptable and a wrong one is
not. Two symbolic systems make "wrong" harder to define and to test.

## Decision

**Every symbolic result comes from one engine, reached through
`EngineInterface`. No second symbolic system is added beside it.**

- `EngineInterface` carries expression trees in both directions. Nothing
  above it knows which engine is behind it, so the engine can be replaced
  whole.
- Whole numbers and fractions are worked natively in `ExpressionCore`,
  exactly. That arithmetic stops there: no symbol, no root, no function.
- Curves are sampled through the engine, by functions its Python makes from
  a tree. That is drawing, not a result. [ADR 0006](0006-curves-are-sampled-natively.md),
  which would have sampled them natively, is rejected.
- Every operation in the operation list has a worked example, and
  `OperationExampleTests` runs each one through the engine.

## As built

The interface is the module `EngineInterface` (issue #112), which imports
only `ExpressionCore` and `Operations`:

- `EngineRequest` is an operation of the table in `Operations`, the
  structure it acts on, and its arguments, each a `Structure`.
- `EngineResult` is one or more forms, each a `Structure` marked exact or
  approximate, how the engine checked it: symbolically, numerically or
  not at all, and a `Remark`, a set of kinds from a fixed table as a `Sentence`
  is: that a list of roots holds the real ones only, that the form names
  the numbers an equation every other number solves has no value at, or
  what the whole number in a family of solutions is. `EngineQueue` gives no result of solve,
  integrate or eigenvalues that was not checked. Without a result there is
  `EngineError`: a `Sentence`, or that the request was cancelled or
  superseded.
- `Sentence` is a fixed table in `EngineInterface`, each entry a key and
  the English sentence shown for it. An engine names a sentence by its key
  and supplies no text, and a key the table does not have is read as "The
  engine could not do this.", never as the key's text; so no engine's
  message or trace reaches the screen. The table starts with what the
  engine trial's requests and the seven operations need. The bridge to the
  engine maps each error it can name to a key, and adds a key to the table
  when it needs one.
- `Engine` is the protocol an engine meets: its `EngineState` (loading,
  ready, or failed with a sentence), an async `calculate`, and an async
  `forms` for a result's other forms, each of which stops when its task is
  cancelled.
- `EngineQueue` is what the rest of the app calls. It gives the engine one
  request at a time in the order submitted, refuses a request past the
  encoded form's bounds or without an argument for each of its operation's
  parameters, and lets a newer request for the same owner
  supersede the older; the engine has stopped one request before it is
  given the next.
- `EngineContract`, in `Tests/TestSupport`, holds an engine to the
  contract, and each test target with an engine runs it as its
  `EngineContractTests`: the scripted engine, `HostedEngine` over a
  scripted interpreter, and `HostedEngine` over SymPy in the embedded
  CPython, in the app on a simulator (`make test-engine`).
- `OperationExampleTests`, in `Tests/SymPyEngineTests`, runs every worked
  example of the operation table through that real engine, in the same
  leg, and holds its result to the table's, form for form.
- `HostedEngine`, in the module `EngineHost`, is the engine over an
  interpreter that holds the bridge (`PythonInterpreter`): it sends each
  request's encoded bytes and decodes the reply, one call at a time, loads
  once off the main actor, and stops a cancelled call with interrupts on a
  clock it is given, for as long as the call runs, then settles and
  restores the interpreter before the next request. While a call runs on
  past the limit, the engine is busy, and says so to each request. The
  interpreter that calls CPython is SymPyEngine, the one module that links
  Python.
- A request and a reply cross to the engine in one encoded form, version
  6, documented in `EngineCoding.swift`: JSON in one spelling, with each
  structure as `StructureCoding.swift` writes it (ADR 0008), and a
  failure as a key of the table of sentences, with no text.
  `fixtures/expressions.json` holds a case of every kind of structure,
  every worked example, requests for other forms, every kind of remark, each shape of where a result holds, an answer of each kind written by hand, replies that are none, and every key of the table in that form. `make fixtures` writes it from the
  Swift definitions, and `make check-fixtures` fails when it is stale.

## Amendment, 2026-12-22: a result's other forms on a request of their own

Issue #121. The engine gives a result's first form alone, and its other
forms (its decimal, factored and expanded forms, each where it differs) on
a second request, `FormsRequest`, which carries only that first form, so
the engine never works the first request out again. `Engine` gains
`forms`, and `EngineQueue` puts such a request in line as it does any
other, with the line as its owner, and any request for a result
supersedes it, whichever line asks. The encoded form goes to version 3, which writes the request as
`{"version":3,"forms":E}`; `fixtures/expressions.json` holds a case of it
in a section of its own. The decision is unchanged.

## Amendment, 2026-12-25: solutions have a second form

Issue #277. A request for the other forms of solutions, `x = value` or a
list of them, gives one other form: the same list, with the decimal of each
value that is a number with a real or an imaginary part not shown to be
rational, and any other value as it is: one that is rational, as 2, or whose
two parts are, as i, one that holds a letter, and one whose digits are not
shown. A form is still marked approximate as a whole, and which of its
solutions are rounded is read from the form: in one marked approximate, an
engine writes a solution with a decimal in it only where it is rounded. So
that this holds of roots given as decimals at first too, a root whose parts
are shown to be rational is given exactly beside them, as 1 is for
x⁵ + x = 2. Before this it was given as a decimal, and a worksheet saved
then shows it as `x ≈ 1` until it is solved again. Neither the encoded form nor the saved form
changes, so neither has a new version. The decision is unchanged.

## Amendment, 2026-12-27: what is said beside a result is a set

Issue #467. A result had at most one remark, one of 11, five of which were two
or three things joined by hand, so each new thing to say would have doubled the
ones it can be said with. A remark is now a set of kinds, and `EngineInterface`
makes its sentences from the set, the same for each of the 11 as before. The
encoded form goes to version 4, which writes the kinds in one order, as
`"remarks":["any-whole-number","real-solutions-only"]` where version 3 wrote
`"remark":"any-whole-number-real-solutions-only"`. The kinds are in
`EngineResult.Remark.Kind` and in `bridge/remarks.py`, and the bridge's tests hold
the second to the first through `fixtures/expressions.json`. The saved form
keeps the names it had for the 11, and writes any other set by its kinds, in
version 7. The decision is unchanged.

## Amendment, 2026-12-28: a result says where it holds

Issue #473. A result with other names in it can hold at some of their values and
not at others, which a kind of remark can say only in general, as it holds no
maths. A result can now carry a condition beside its remarks: one to three
statements that are all to hold, or, where those are too long to read, the names it
turns on (`EngineResult.Condition`). The encoded form goes to version 5, which writes
it last, as `"only-where":[["gt",["div","A","P"],0],["ne","a",0]]` or
`"only-where":["a","b"]`. A statement is an inequality as a structure writes one, a
chain is one with another on its left, and `ne` is a head of a statement alone, as no
key types it. `fixtures/expressions.json` holds each shape and what is none, and the
tests of both sides read it. The saved form writes it in the same way, in version 8. No
operation gives one yet. The decision is unchanged.

## Amendment, 2026-12-31: an answer is cases

Issue #598. A result was one list of forms, with what is said beside it, and so had no
way to say that `a·x = b` has the solution `b/a` where a ≠ 0, none where a = 0 and b ≠ 0,
and every number where both are 0, that two unknowns have a pair of values, or that one of
them may be any number. The encoded
form goes to version 6, in which a result is one case or several, each with where it
holds and what is so there, and says once whether some are left out:

    {"version":6,"cases":[{"where":[["ne","a",0]],"checked":"symbolically","forms":[...]},
     {"where":[["eq","a",0],["ne","b",0]],"failed":"no-solution"},
     {"where":[["eq","a",0],["eq","b",0]],"failed":"every-number"}]}

- **One of the ways to write a thing is taken,** where they are told apart by how they are
  written. No solution is in a list twice, nor a place in two cases. What is to hold is in
  one order, each once: a number alone is on the right of a relation, two bounds of one
  thing are a chain, and no end is at infinity. `EngineResult.init(cases:isWhole:)`,
  `EngineResult.answers(_:)` and `ConditionOrder.swift`, and `bridge/cases.py`, hold every
  answer to that as it is written and as it is read, so one that is not so is an error that
  is said, and never half an answer. What takes working out is not told: that 2a > 0 is
  a > 0, that b < a is a > b, that two cases or two solutions share a value, or which of
  them is first.
- **How many solutions there are is an answer.** That there is no solution, or that every number is one,
  is a case's and no failure. Every number is said of numbers alone: where every matrix is a solution, the
  answer is a matrix with each entry a number left free. What is said of a family's whole number is in the solution,
  as `["where",["eq","x",["mul",["whole-number",1],["constant","pi"]]],["ne",["whole-number",1],0]]`,
  and no remark says it.
- **A case with no `where` holds always, but for what its remarks say.** That a solution is
  none where it divides by 0, or where a root is negative, is its remark's to say, with
  `"others":"not-given"`. `["some","a"]` is there where an answer holds for only some values
  of a and nothing writes which, or where it is not shown which, and is always shown.
- **A list means "or", and a system "and".** Several unknowns are a system of equations,
  one for each, in the order they were asked for. The numbers an answer leaves free,
  `["free",1]`, and any whole number, `["whole-number",1]`, are counted from 1 in each
  solution.
- **Solve's argument** is a name, a list of names, or `["matrix-of","X",2,3]`. The engine
  solves for several names, or for a matrix, where the equations are linear in them (#601,
  #603), and for several names where they are polynomials or quotients of those with
  fractions for coefficients (#604), with families where they have no end of solutions
  (#605), and says of any others that it cannot solve them.
- **Whether an answer is all there is.** An answer to an equation with other letters gives
  every case of them, or says `"others":"not-given"`: where a case is not worked out, and
  where it says that it holds for only some values and not which.
- **What a name stands for below.** The answer, where it is one case that holds always and
  is all there is, and otherwise what was typed.
- **Saved worksheets.** An answer that an app of before can say is written as it was, in
  the version it was. Version 10 writes cases as a reply does. An answer saved before did
  not say whether it is all there is: one to an equation with another letter is read as
  not known to be, is shown as it was, and is not asked for again. Where it said that it
  holds is put in the order above as it is read.

The app shows an answer of one case as it always did, and says of any other that it cannot
be written as maths, until it has a way to draw it. The decision is unchanged.

## Evidence and its scope

No measurement. The argument above is the whole of it.

## Kill criterion

The reading is the count of operations whose example is skipped as
unsupported, out of the operations in the list, which `OperationExampleTests`
attaches to its result in `make test-engine` as `skipped-as-unsupported.txt`:
`xcrun xcresulttool export attachments --path .build/test-engine.xcresult
--output-path <a folder>` writes it out. The test
skips an example the engine answers with a sentence rather than fail on it.
At acceptance it is 0 of 9: no example is skipped. Since acceptance, issue
#119 added limit, sum, product and series, and the reading is 0 of 13;
issue #147 added determinant, inverse, transpose, eigenvalues and row
reduction, and it is 0 of 18. The decision is revisited when an
operation the spec lists stays in that count after the engine trial closes,
and another engine, under a licence the app can ship, passes the same
example. The first answer is to replace the one engine, not to add a second.
