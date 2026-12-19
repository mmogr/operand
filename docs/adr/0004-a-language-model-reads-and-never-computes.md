# ADR 0004: A language model reads and words, and never computes

- **Status:** Proposed. Accepted by the change that lands `scripts/check_model_never_computes.sh`.
- **Date:** 2026-12-19
- **Depends on:** [ADR 0001](0001-the-app-opens-no-network-connection.md), [ADR 0002](0002-one-symbolic-engine-behind-one-interface.md)
- **Supersedes:** nothing
- **Superseded by:** nothing

## Context

The system offers a language model that runs on the device. It can turn a
sentence into a structured request, read text from a picture, and put a
step into words. It can also produce a confident, wrong number. A
calculator that is sometimes wrong, with nothing on screen to say when, is
worse than one without the feature.

## Decision

**The model turns words and pictures into a request, and turns the engine's
steps into sentences. Every value and every expression shown as a result
comes from the engine or from the native arithmetic.**

- The model's only output types are a request (an operation from the
  operation list, an expression tree, its arguments) and prose attached to
  a step the engine supplied.
- A request from the model is checked against the operation list before it
  runs. One that names no listed operation, or does not fit the operation's
  arguments, is refused.
- What the model understood is shown as ordinary, editable maths before the
  engine works anything out.
- `Intelligence` is the only module that imports a model framework, and no
  file in it constructs a result or sets a line's value.
  `scripts/check_model_never_computes.sh` fails the build on either.
- Only the model on the device is used ([ADR 0001](0001-the-app-opens-no-network-connection.md)).
  Where there is none, the features are absent.

## Evidence and its scope

No measurement of the model has been taken for this app. The decision
rests on what kind of error each part can make: the engine fails by giving
no answer or a checked one; a language model fails by giving a plausible
one.

## Kill criterion

Two readings, and neither exists today:

1. `make intent-eval` prints the share of a fixed set of worded requests
   that the model turns into the right request. If that share is under the
   mark its issue sets, the feature is removed; the rule is not relaxed.
2. The rule itself is revisited for one class of question only when the
   engine cannot answer that class at all and the model's answers to it
   match a trusted source on every entry of a fixed set, as printed by a
   comparison run named in an issue.

Until both readings exist, the rule stands.
