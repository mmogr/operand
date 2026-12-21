# ADR 0002: One symbolic engine, behind one interface

- **Status:** Proposed. Accepted by the change that lands `OperationExampleTests`.
- **Date:** 2026-12-19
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
- Curves are sampled through the engine, by a function it writes once for
  a tree. That is drawing, not a result. [ADR 0006](0006-curves-are-sampled-natively.md),
  which would have sampled them natively, is rejected.
- Every operation in the operation list has a worked example, and
  `OperationExampleTests` runs each one through the engine.

## Evidence and its scope

No measurement. The argument above is the whole of it.

## Kill criterion

The reading is the count `OperationExampleTests` prints of operations whose
example is skipped as unsupported, out of the operations in the list. Today
it is 0 of 0: the list does not exist yet. The decision is revisited when an
operation the spec lists stays in that count after the engine trial closes,
and another engine, under a licence the app can ship, passes the same
example. The first answer is to replace the one engine, not to add a second.
