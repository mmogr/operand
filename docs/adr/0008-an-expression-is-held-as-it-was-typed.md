# ADR 0008: An expression is held as it was typed; its structure is read from it

- **Status:** Accepted, by the change that lands the reading of a row, issue #89.
- **Date:** 2026-12-21
- **Depends on:** [ADR 0002](0002-one-symbolic-engine-behind-one-interface.md)
- **Supersedes:** nothing
- **Superseded by:** nothing

## Context

A person builds an expression by touch, one key at a time. Part way
through, the expression is often not maths yet: `1 +`, or a fraction with
an empty denominator. The cursor stands between any two things typed, and
backspace takes away one of them.

The engine and the native arithmetic need something else: what each
operator joins, where a number ends, and where a multiplication is implied.

A tree whose operators own their operands holds the second well and the
first badly. Typing `×` after `1 + 2` has to move the `2` under a new
product, `1 +` has no right operand to hold, and backspace across an
operator has to merge two subtrees.

## Decision

**An expression is held as it was typed, and its structure is read from
it. There are two shapes, and no third.**

- The editing tree, `ExpressionTree` in `ExpressionCore`, holds rows of
  digits, names, constants and operators inside templates. Each node has an
  identity. It is the source of the layout, the cursor, the selection, every
  edit, the saved file and the spoken form. Its encoded form is canonical
  and versioned, and `fixtures/expression-trees.tsv` holds it.
- The structured expression is read from the editing tree. Its form is the
  prefix lists `fixtures/trial.json` uses, such as `["add", "x", 1]`,
  `["pow", ...]`, `["eq", ...]`, `["matrix", ...]` and `["constant", "pi"]`,
  and it has no identities. It is what crosses to the engine, the spec's
  one encoding, and what the native arithmetic works on.
- Reading is a function from an editing tree to a structured expression or
  to a refusal that says where and why, and never to a guess. Writing is the
  other way: an engine's result becomes an editing tree, with brackets where
  reading needs them and identities from the identity source.

## What it costs

There is a reading step between what is drawn and what is worked out. A
wrong reading gives a wrong answer to an expression that was drawn right,
which the app's rule that a wrong answer is not acceptable rules out. The
reading is held to that by:

- one table of rules, each with a test;
- a refusal by name where calculators differ on how a row is read, unless
  the way it is drawn settles it;
- a reading fixture: rows, each with the structure it must read to written
  beside it;
- writing then reading generated expressions, which must give back what was
  written.

Backspace at the start of a template's first slot removes the template and
keeps what its slots held, joined in one row where it was, as the spec asks.
The joined row can mean something else: a fraction of 1 over 2 becomes the
number 12, a root of index 3 over x becomes 3x, and the integral from 0 to 1
of x² with respect to x becomes a run of its parts. The result is on screen
at once, and the worksheet will have undo. A matrix is not unwrapped: its
cells joined in a row would lose its grid, so backspace at the start of its
first cell steps the cursor out to just before it unless every cell is
empty.

## What it leaves to layout

Some slots have a side the template does not draw. A power draws where its
base ends, with the raised exponent, but not where it starts: `1 + x²` could
be a power of `x` or of `1 + x`. A sum, a product, a limit and a derivative
draw where their body starts but not where it ends: `Σ(k) + 1` and
`Σ(k + 1)` are different trees that would look alike. Layout draws such a
slot in brackets whenever what it holds would otherwise read differently,
and draws the slot's cursor place on the undrawn side inside them.
`NodeKind.undrawnSides` names each such slot and its side, so layout and hit
testing take them from the model.

Where no brackets are drawn, as for a body of one node, the place at the
undrawn side inside the slot and the place just outside the template are
still two places, and the model gives them as two. Hit testing and the
drawing of the caret (issue #75) tell them apart.

## Versions of the encoded form

Until the app's first release, version 1 may gain a kind, a constant or a
slot that no case of the fixture uses, in the change that adds it, and the
fixture gains cases for it. The bytes of a case already in the fixture never
change without a new version, and `ExpressionTreeTests` holds each case to a
pinned fingerprint, so the matrix kind (issue #76) is added to version 1
without changing any case before it. After the first release every change to
the form is a new version, and a reader goes on reading every earlier one.

## Evidence and its scope

At acceptance, both readings of the kill criterion are zero, on a Mac:

- `ReadingTests` reads the 333 rows of `fixtures/reading.tsv`, a case of
  every rule of `ReadingRule` and every refusal, the 64 rows a person types
  for the engine trial's requests, and 124 rows typed key by key with the
  meaning a reader expects written down before they were read; none reads
  to anything other than what the fixture states beside it. Those 124 rows
  make the first count measure meaning, and not only that reading and
  writing agree with each other.
- `ReadingRoundTripTests` writes 4,000 generated structures as trees and
  reads them back, and prints the count; none reads back otherwise.

The matrices of four trial requests wait for the matrix kind (issue #76),
and the reading refuses one row of the trial as typed, the sum's answer
`n(n + 1)(2n + 1)/6`, since a name before brackets could be a function
applied; written from the engine's structure, the same answer has a `×`
after the `n` and reads back.

Since acceptance, issue #232 gave a name before brackets a meaning where a
definition above the line does: a function is called, and a value
multiplies. A parameter in its own definition, and a template's variable in
its body, is a value there, and is refused before brackets where a function
is spelt the same. A name with no definition is refused as before, and so
now is one before a power drawn with brackets first, whatever it holds, as
`x(x + 1)²` and `x((x + 1)!)²`, which were read as products. The writer puts
`×` between the two.

Since acceptance, issue #76 added the matrix kind to version 1 as above,
with two cases of its own in the tree fixture and no pin changed. The
reading fixture then holds 348 rows, the 70 a person types for the trial
among them; the six trial matrices read as `fixtures/trial.json` writes
them, and both counts are still zero.

Since acceptance, issue #310 added the kinds `less`, `greater`, `lessOrEqual`
and `greaterOrEqual` to version 1 in the same way, with a case each in the tree
fixture, and the heads `lt`, `gt`, `le` and `ge` to version 1 of the structure's
form, with a case each in its fixture. No pin changed.

Since acceptance, issue #575 has one sign held by what it means, and not by
the key that typed it. `=` after `f(x)` is held as `defines` where no other line
of the section defines f, and as `equals` where one does. The worksheet settles
it as the sign, or what stands left of it, is edited, and it is kept in the tree
from then on. Reading is still a function of the line's tree and the names
defined above it, and no rule of it changed: were the reading to choose, a line
would change its meaning as another line was deleted or moved.

Issue #576 has both signs drawn `=` after `f(x)`, and the line say which it is.
So one drawing stands for two trees there, and what tells them apart is beside
the maths and not in it. Which lines those are is said once, by the tree
(`ExpressionTree.definableFunction`), for the worksheet and for the layout.

Since acceptance, issue #585 added the kind `system` to version 1 in the same
way, with two to ten rows, `row.0` on, and the head `system` to version 1 of the
structure's form: its rows, in order, all hold together. `list` stays what a
solution set is, any of its items, and `tuple` stays a point. A row holds one
relation and is no expression, so a brace is a whole line, and a row blank or
half typed is held as any slot is. Nor is a system that holds anything unwrapped
by backspace; a blank row is taken away, and with the last but one the brace is.

It has a line or a row with two of `<`, `≤`, `>` and `≥` that point the same way
read, where it was refused. That is no new kind, as the tree holds the signs
typed, and no new head: `1 < x ≤ 3` is `["le",["lt",1,"x"],3]`, one inequality
with another as its left side, which a result's condition was already written as
(ADR 0002). An inequality is a side nowhere else, so the form has one meaning. It
is kept the way round it was typed; a condition has the least side first. No line
that read before reads as anything else, and no pin of the tree's fixture
changed.

Since acceptance, issue #342 has an answer's fraction drawn with its minus
before it: −(2x/3) for `["div",["mul",-2,"x"],3]`, which reads back as −1
times 2x/3, the same value and another structure. What is typed reads as
before. So the second count is taken after one rule, and no other: a fraction
whose top is a negative number, −1 times something, or a product that starts
with a negative number is minus the fraction with that sign taken off its top.
It holds where the fraction is a term of a sum, a side of an equation, an
inequality or a definition, an item between commas, a matrix's cell, or alone
in the line or in a slot. It does not where the fraction is a factor or has a
factorial's or a degree mark after it, or where its bottom is a negative
number or a product that starts with one. `Structure.withSignsBeforeFractions`
is that rule. The writer writes what it gives, the test compares with it, and
an answer is compared with its line after it. Of the 4,000 generated
structures 3,965 are written, 168 of them need the rule, and none reads back
otherwise. `FractionSignTests` holds that the rule keeps the value of 1,406
generated fractions of numbers, and that applied again it changes nothing.

## Kill criterion

Two readings, both taken from the tests issue #89 adds, and both must be
zero:

1. the count of rows in the reading fixture, each of which states beside it
   the structure it must read to, that read to anything else;
2. the count of generated expressions, out of the count
   `ReadingRoundTripTests` prints, that do not read back as they were
   written, after the one rule named above that a fraction's sign is before
   it.

A count that stays above zero because no rule can fix one row without
making another ambiguous is the sign to revisit: the construct it names is
then held with its structure in the tree, and an amendment says which.
