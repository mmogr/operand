<!--
Title: `type(scope): what the system now does`, as a sentence.
  e.g. feat(core): a template wraps the selection it is inserted over
Scopes: core, layout, engine, ui, app, docs, ci, scripts, tests, deps
-->

## What the system now does

<!-- One or two sentences. The reader should be able to try it. -->

## How it is kept true

<!-- Which test, script or reading backs the claim above. -->

## What was not checked

<!-- A pose, a device or a case this change did not exercise. -->

## Checklist

- [ ] `make ci` passes locally
- [ ] Any README sentence this changes is still true, and its `<!-- test: -->` marker still names a real test
- [ ] A decision worth revisiting has an ADR in `docs/adr/` with a kill criterion that names a reading
- [ ] A new rule has a check that fails the build
- [ ] Nothing in the change opens a network connection
