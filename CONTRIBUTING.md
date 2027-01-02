# Contributing to Operand

How the app is built, tested and laid out. The [README](README.md) says what
it is, [docs/spec.md](docs/spec.md) says what it is to do, and
[docs/what-is-true-today.md](docs/what-is-true-today.md) says what it does,
claim by claim, with the test or check that keeps each true.

## Building and testing

Requires Xcode 27.1 and Swift 6.4.

```sh
make bootstrap   # the tools the checks need, at their pinned versions
make ci          # everything CI requires
```

`make ci` runs, in order: `make toolchain`, `make fmt-check`, `make lint`,
`make enforce`, `make build`, `make build-app`, `make build-trial`,
`make test`, `make test-bridge`, `make test-solve`, `make test-engine`,
`make test-ui-1`, `make test-ui-2`, `make test-ui-3`, `make test-ui-graph`,
`make test-ui-ordinary`, `make unused`, `make selftest-1`, `make selftest-2`,
`make selftest-3`. Run it before you push.
CI runs the same legs: a job for each leg after `make toolchain`, and
`make toolchain` first in each.
`make selftest` runs every self-test, and `make selftest PART=2/3` the second
of three parts of them; the last three legs are those three parts.
`make test-ui` runs the tests of touch but those of the graph in one run, and
`make test-ui-1`, `make test-ui-2` and `make test-ui-3` are three parts of
them, so that CI runs them side by side. `scripts/test_engine.sh` names the
classes of the first two parts, and the third runs every other, so a class
that is added needs no listing; its self-test fails when a class is in no leg
of `make ci`, or in two.
Each of those runs in the first iPhone of the newest runtime installed, which
is a closed iPhone Duo. `make test-ui-ordinary` runs ten of the tests of
touch again in a simulator of an iPhone that does not fold, the iPhone 17 of
the newest runtime that has one: those that go by the size of the screen, by
where the system puts the bars or by how it shows a sheet, and the one that
turns such a phone, which is skipped on an iPhone Duo.
`scripts/test_engine.sh` names the ten, and its self-test fails when
`make ci` has no such leg, or when a name there is no
test's, as xcodebuild runs nothing for such a name and passes.
`OPERAND_SIMULATOR` names another simulator for any of these, by its name or
its identifier, as in `OPERAND_SIMULATOR='iPhone 18 Pro Max' make test-ui-1`,
and each says which it runs in. xcodebuild refuses a simulator below the
app's deployment target, so `make test-ui-ordinary` needs an iPhone 17 at iOS
27.1 or later, which CI's image has.
`make build-trial` runs `make engine-bootstrap` first, which downloads the
engine trial's interpreter, SymPy and mpmath the first time, and then
`make engine-bytecode`, which compiles them in an installed iOS simulator.
`make test-bridge` runs `make engine-bootstrap` too, then the bridge's tests
on that interpreter, in a simulator, as the app will run the bridge.
`make test-solve` runs the same way the tests of `solving/`, which judges
solve's answers, and then a short run of one seed: it fails when solve
refuses more of it, answers more of it wrongly, says of more of it that an
answer holds at fewer values of the names than it does, or has its own method
decline more of it, than `solving/held.txt` says, when that method raises what it was
not written for or is not there by the names `solving/ask.py` has for it,
when a saved true "no solution" is no longer given, or when the six modules of
that method (`bridge/inner.py`, `rows.py`, `rewrites.py`, `stands.py`,
`decide.py` and `limits.py`) have more lines than it says. Where a figure
falls, the change that did it puts the lower one there; a change that raises
the count of lines says why in its pull request. It asks a short run of linear
equations in several unknowns, one of polynomial ones, one of those with no end of solutions,
and one of those with an unknown matrix, too, each held to that file for how many are refused and how many false.
`make build-app`, `make test-engine`, `make test-ui`, `make test-ui-graph` and
`make unused` run `make app-engine` first, which installs the interpreter,
SymPy and mpmath the app embeds into `.build/python`, from the same pins, downloading them the first time,
and compiles them to bytecode in an installed simulator, as `make engine-bytecode` does the trial's. The
app's build phase does so too where that is not done, and compiles the bridge in every build, so a build in
Xcode after a change to `bridge/` runs the change. A build of the app for a phone needs a simulator installed
for this as well, and one without stops and says so.
`make test-engine` runs the engine's contract against SymPy in the app, in a
simulator, and `make test-ui` runs `Tests/TouchTests`, which touch the app
from outside it, but for `GraphTouchTests`, which `make test-ui-graph` runs, and
`ReadmePictureTests`, which `make readme-pictures` runs to take the README's
pictures again. Run that by hand when the look of the app changes.
Each prints how long its tests took. A test of touch that fails is printed
with the step that did not happen, and what was on screen is in
`.build/test-ui.xcresult` or `.build/test-ui-graph.xcresult`, or for a part
in `.build/test-ui-1.xcresult` and so on.
For the tests of touch the app is installed in the simulator before the first
test, and each test opens it by its identifier.
When each of these tests begins and ends is printed as it does. A run in which
none has done either, or taken a step, for five minutes has stalled: it is
stopped, and where it stood is printed.
A run can be cut short with no check of any test failed: it stalled, the app or
the test runner did not start, before any step of a test, or the simulator could
not end the app, before a test's first step or in its tear-down. The tests then
go on in another run, which does not run again those that passed and runs the
one that was cut short from its start. An app that could not be ended allows
that three times, and the other two once, three times in all. Each is a warning
on GitHub's page of the run that names the test. A test that took a step and
failed, or whose app crashed, is not run again, and no run goes on after one.
When the app could not be ended in a tear-down, what there is to see of its
process and what the simulator logged of its end are printed, and the run is
stopped after one minute, as XCTest says nothing more. All that xcodebuild said is in
`.build/test-ui.log` or `.build/test-ui-graph.log`, or a part's own.
A second run of any of them in the same simulator, from any checkout on the
same Mac, waits for the first, as they share it.

`make measure-solve` is not a check. It asks the bridge for equations drawn
at random from the class [ADR 0012](docs/adr/0012-solve-is-one-method-with-rows.md)
gives and judges the answers, in a minute or two, and prints how many are
refused and how many false, by kind, why, and the time. `SEED` and `COUNT` say
which and how many, `SET=written` takes the forms people write, `SET=systems`
linear equations in several unknowns, `SET=curves` polynomial ones, `SET=families`
those with no end of solutions and `SET=matrices` those with an unknown matrix, each with a judge of their own, and
`BESIDE=<checkout>` asks that checkout's bridge for the same equations beside
this one's, one after the other, so the two times compare. Run it so for a
change to how solve works, on a seed not used before, and add the seed to
`solving/seeds.txt`: a seed measures once. Such a change also adds its line to
`solving/mended.txt`, which says whether a row, a rewrite or something other
mended the miss, or that it is a step ADR 0012 names.
`make measure-solve SET=saved` asks for the saved equations and lists each
reply that changed, apart from the same answer written another way, in about
two minutes. With `WRITE=1` it puts the replies in `solving/saved.txt`, in the
change that makes them and with each one read.
`make engine-trial DEVICE=<name>` is not a check. It takes the engine
trial's readings on a simulator or a paired iPhone and prints them beside
the marks in [docs/adr/log-0003.md](docs/adr/log-0003.md). A phone also needs
`TEAM=<identifier>`, the team to sign with, which goes in no tracked file.
`make phone-readings LOG=<file>` is not a check. It reads the signposted
intervals a debug build of the app wrote to its log as each ended, from the
console of an app started on a phone or in a simulator, and prints how many of
each there were, their median, their 95th percentile and the longest.
`scripts/phone_readings.py` says how the app is started so.
`make engine-cancels` is not a check either, as it takes some minutes: it
cancels requests at random in fresh processes of the trial's interpreter on
the Mac, and fails when a later answer is spoilt. Run it after a change to
`Trial/Python`, or to a version in `python.lock`. It measures the trial's
own restore, not `bridge/state.py`, which has no committed reading. `make engine-sympy-tests` is not a check either: it runs SymPy's own tests
with pytest on the pinned interpreter on the Mac, one subpackage to a
process, and prints the counts that [docs/adr/log-0003.md](docs/adr/log-0003.md)
records. Run it after a change to a version in `python.lock`.

The app target is generated from `App/project.yml` by xcodegen
(`make project`) and committed. It names the folders of its targets and none
of the files in them, so a file added to one changes nothing in it. The
engine trial is generated too, from `Trial/project.yml`, and names its files.
`make enforce` fails when either committed project is not what `make project`
writes.

`App/AppIcon.icon` is the app's icon, in the form of Icon Composer: three
pictures, laid over each other on a ground, and `icon.json`, which says how in
the light, dark, clear and tinted looks. `make icon` writes it from the drawing
in `Tests/IconWriter`, so change it there and not in Icon Composer. It writes a
picture only where the pixels differ, as another macOS may pack the same pixels
into other bytes.

## Layout

```
Sources/ExpressionCore/   the first module of the table in docs/spec.md
Sources/MathLayout/       the second: a tree and font metrics in, positioned boxes out
Sources/Operations/       the operation table: what can be done to a selection
Sources/EngineInterface/  the engine protocol, the queue requests go through, and their encoded form
Sources/EngineHost/       the engine over an interpreter it is given: loading, requests and their replies, cancelling
Sources/Worksheet/        lines in sections, each worked out again after every change; no UI
Sources/WorksheetStore/   the saved worksheet's file: read at launch, saved as it changes; no UI
Sources/Intervals/        the signposted intervals, which a debug build also writes to the app's log; no UI
Sources/Plotting/         a curve's points for a window, from a sampler it is given, and where it breaks; the grid's steps and labels; no UI
Sources/Keypad/           the key table, the keys' places and actions
Sources/Editor/           the expression view, and the maths font it draws with, in Resources
Sources/Graph/            the graph view: its window, its gestures, and when each curve is sampled
Sources/AppUI/            the composition the app shows: the worksheet above the keypad
SymPyEngine/              the interpreter the engine runs SymPy in, built by App/project.yml: its Swift, the C of the CPython API it uses, and the notices the app carries
Tests/TestSupport/        what the tests share, such as the scripted engine; only a test target imports it
Tests/FixtureWriter/      the program `make fixtures` runs to write fixtures/expressions.json
Tests/IconWriter/         the program `make icon` runs to draw App/AppIcon.icon
Tests/SymPyEngineTests/   the engine's contract against SymPy, run in the app
Tests/TouchTests/         what a touch does in the app, driven from outside it
App/                      the xcodegen spec, the generated project, the icon, one @main file
Trial/                    the engine trial: a scratch app of its own that embeds CPython
bridge/                   the engine's Python: a request's tree built into SymPy's objects, and the reply
solving/                  what measures solve: random equations, a judge of the answers that shares no code with the bridge, and the saved answers; not shipped
fixtures/                 data a check or a test reads: the engine trial's requests, expression trees, requests and replies in their encoded form, and a saved worksheet of each version
docs/adr/                 decisions, each with a kill criterion that names a reading
scripts/                  the checks, their self-tests, and CI Success's verdict
```

Dependencies run one way, down the table in [docs/spec.md](docs/spec.md#modules).
A module is added by the change that first needs it, with its row in
`scripts/check_boundaries.sh`. The check reads imports: a dependency
declared in `Package.swift` or `App/project.yml` and never imported is not
seen.

## Architecture

- **Layers depend in one direction.** The views are thin: a view draws
  state and sends an action, and holds no rule about maths, variables or
  layout.
- **A file holds one concept.** Logic is extracted on its second use, not
  its first. No option, protocol or generic is added for a need that does
  not exist yet. Internal APIs carry no compatibility promise: change the
  API and fix the callers.
- **Time and randomness are arguments.** Nothing in a module without a UI
  reads the clock or draws a random number; both are passed in, so the same
  input gives the same output in a test.
- **One source of truth.** Each thing in the table in
  [docs/spec.md](docs/spec.md#one-source-of-truth) has one definition.
- **A rule that matters is a check that fails the build**, not a sentence
  here. A change that adds a rule adds its check, and the script's header
  says what failure it exists for.

## The rules and their checks

| Rule | Check |
| --- | --- |
| The Xcode is the version and build ADR 0007 pins | `make toolchain` |
| Each tool is the version and archive `tools.lock` pins | `make toolchain` |
| A pin is written only from a verified archive | `scripts/pin_tool_selftest.sh`, in `make selftest` |
| The engine trial is built from the archives `python.lock` pins | `make engine-bootstrap`, in `make build-trial` |
| A pin in `python.lock` is written only from a verified archive | `scripts/pin_python_selftest.sh`, in `make selftest` |
| The app's spec, its project, `Package.swift` and `Config/` do not name the trial or its interpreter, and name the app's own interpreter only by its one path, `../.build/python/python/Python.xcframework`, in exactly one file reference, used only to embed it in the app; nothing of the app's links Python itself, writes a variable in a path into `.build`, or refers to a folder there; its `FRAMEWORK_SEARCH_PATHS` hold only `$(inherited)`, the package's framework folder and the framework's own, and its `OTHER_LDFLAGS` no `-framework`, `-F`, `-l` or variable, and no committed link points into `.build`; the bundle identifiers in the two specs and projects are readable and the trial's are not the app's; every configuration of the trial's target makes a warning an error; `build-trial` installs the interpreter first. `scripts/check_trial.py` lists what it does not see | `scripts/check_trial.sh`, in `make lint` |
| Formatting | `make fmt-check` |
| Lint, warnings as errors; workflows | `make lint` |
| Shell scripts pass shellcheck | `make lint` |
| No `@ScaledMetric` starts from 1, as the system rounds one to whole pixels: how far maths is scaled is `TextScale`, in `Sources/Editor` | `scale_of_one` in `.swiftlint.yml`, in `make lint`; `scripts/gates_selftest.sh`, in `make selftest` |
| The compiler warns of nothing in the package, its tests, the app target or `SymPyEngine`: each is told to make a warning an error, and a warning it makes no error of even so, such as a main-actor value of a view read off that actor, fails the build. The tests of the app's project and the trial are not read for such a one | `scripts/build_warnings.sh`, in `make build`, `make build-app` and `make test`; `scripts/gates_selftest.sh`, in `make selftest` |
| A module imports only what its row of the module table allows, and only a test target, or the program that writes a fixture, imports `Tests/TestSupport`. `Trial/` is outside the table; `scripts/check_trial.py` holds it apart from the app | `scripts/check_boundaries.sh`, in `make enforce` |
| Outside `Trial/`, only `SymPyEngine` imports Python or the CPython API; only `Intelligence` imports a model framework | `scripts/check_boundaries.sh`, in `make enforce` |
| `SymPyEngine` holds only its Swift, its C and its notices. Every C file and module map outside `Trial/` is one the check names, including only what it lists once comments are taken out, so only `shim.h` and `scripts/engine_python.c` include `Python.h`; nothing of `SymPyEngine`'s names `PyRun_` or `Py_CompileString`. `SymPyEngine` is the one module that links Python; the app target only embeds the framework | `scripts/check_boundaries.sh`, in `make enforce` |
| The app's bundle carries no development tool; no test code by name (`_test*`, `_xxtest*` or `*_test` modules and frameworks, folders named `test`, `tests`, `Tests`, `testing` or `idle_test`, `conftest.py`, `isympy.py`); no `idlelib`, `tkinter`, `ensurepip`, `_remote_debugging`, `_socket` or `_ssl`; carries for each source of Python its bytecode, made from that source by the pinned version and marked `unchecked-hash`, and no other bytecode; and carries the app's own licence and those of CPython, SymPy and mpmath whole, as installed, and each notice of `SymPyEngine/Notices` as fetched. Each licence, package, font and framework in it is in the list the Licences screen shows, at its pinned version (`scripts/carried.py`) | `scripts/check_engine_bundle.sh`, in the app's build; `scripts/check_engine_bundle_selftest.sh`, in `make selftest` |
| The engine keeps its contract with SymPy in the embedded interpreter | `make test-engine` |
| In the app, a line reads as it is typed, a drag up or down on it scrolls and one sideways selects, Plot and a drag to the graph each plot it, and a closed iPhone Duo turns the app | `make test-ui`, `make test-ui-graph` |
| In an iPhone that does not fold, the keypad's tabs, the edited line, the tools of a line, the bar's menu, Variables, Plot, the graph in the keypad's place and a slider do at a touch what they do in a closed iPhone Duo, and the app stays upright as the phone is turned | `make test-ui-ordinary` |
| The app target holds one Swift file, and every file in the folders the package and the app compile is Swift, but the data files the check lists by path | `scripts/check_boundaries.sh`, in `make enforce` |
| Swift under `Sources`, `App` and `SymPyEngine`, and Python in `bridge/`, use none of the network APIs [ADR 0001](docs/adr/0001-the-app-opens-no-network-connection.md) lists | `scripts/check_no_network.sh`, in `make enforce` |
| A privacy manifest says that no data is collected and nothing is tracked, and gives only reasons Apple lists for each API ([docs/release.md](docs/release.md)) | `scripts/check_privacy.sh`, in `make enforce` |
| Each program and library in the app that imports an API Apple asks a reason for has the reason in the manifest beside it, and no manifest gives one for an API that is not used (`scripts/privacy.py`) | `scripts/check_engine_bundle.sh`, in the app's build; `scripts/check_engine_bundle_selftest.sh`, in `make selftest` |
| No free or `Swift.` `print` or `debugPrint` in `Sources`, `App` or `SymPyEngine` | `scripts/check_no_print.sh`, in `make enforce` |
| What the app reads in its environment for a test, each name beginning `OPERAND_`, is in debug builds alone: in `Sources`, `App` and `SymPyEngine` it is between `#if DEBUG` and its end or its `#else` | `scripts/check_test_switches.sh`, in `make enforce` |
| No text file holds a marker of an unresolved merge as git writes one | `scripts/check_conflict_markers.sh`, in `make enforce` |
| A Swift file under `Sources`, `App` or `SymPyEngine` that imports neither SwiftUI nor UIKit reads no clock and draws no random number, in the forms the script lists | `scripts/check_time_is_an_argument.sh`, in `make enforce` |
| No Swift file in `Sources/Keypad` but `KeyTable.swift` holds a string literal, so a key's label is written only in the table | `scripts/check_one_key_table.sh`, in `make enforce` |
| A Swift file holds at most 250 lines of code and 400 lines in all, comments not counted as code | `scripts/check_file_size.sh`, in `make enforce` |
| The two Xcode projects are what `make project` writes | `scripts/check_project_is_current.sh`, in `make enforce` |
| A folder a project names holds no file Xcode would copy into a bundle and not compile, unless the spec excludes it | `scripts/check_project_folders.sh`, in `make enforce` |
| `fixtures/expressions.json` is what `make fixtures` writes from the Swift definitions | `scripts/check_fixtures_are_current.sh`, in `make enforce` |
| `App/AppIcon.icon` is what `make icon` draws: its description byte for byte, its pictures pixel for pixel, and nothing else in it | `scripts/check_icon_is_current.sh`, in `make enforce` |
| The built app names its icon and holds its light, dark and tinted looks | `scripts/check_app_icon.sh`, in `make build-app`; `scripts/check_app_icon_selftest.sh`, in `make selftest` |
| The built app is for iPhone alone: its `UIDeviceFamily` holds 1 and nothing else | `scripts/check_app_device_family.sh`, in `make build-app`; `scripts/check_app_device_family_selftest.sh`, in `make selftest` |
| The bridge reads no string as an expression or as code: no sympify, parser, `S("…")`, symbols, lambdify, getattr or its kin named at all, `__dict__`, `__getattribute__` or `.sys`, and no import it does not list. `bridge/state.py`, which puts SymPy's state back, is held instead to an allowlist of the imports, names, attributes, calls, subscripts and strings it may use, and reads the table of modules only in the two functions the check pins | `scripts/check_bridge.sh`, in `make enforce` |
| The bridge answers every request of `fixtures/expressions.json` with its reply, byte for byte, and a failure only by a sentence's key, has the app's kinds of remark, and writes where a result holds as the app reads it, on the pinned interpreter | `make test-bridge` |
| Of what measures solve, `solving/`, one file imports the bridge and none SymPy; its files import only what the check lists, and none runs code by a string | `scripts/check_bridge.sh`, in `make enforce` |
| The judge of solve's answers knows right ones from wrong ones; and on one seed solve refuses no more equations, gives no more wrong answers, says of no more that they hold at fewer values of the names than they do and has its own method decline no more than `solving/held.txt` says, meets nothing that method was not written for, and loses no saved true "no solution"; and the modules of that method have no more lines than it says. The same is so of linear and of polynomial equations in several unknowns, and of those with an unknown matrix, of how many are refused and how many false | `make test-solve` |
| Every claim in `docs/what-is-true-today.md` and in a list of the README, and every marker in either, names a test that exists or a check `make enforce` runs | `scripts/check_readme_claims.sh`, in `make enforce` |
| Every example in the README is one of the operation table's, which `make test-engine` asks the engine | `ReadmeExampleTests`, in `make test` |
| `docs/adr/README.md` lists every decision and log by its title | `scripts/check_adr_index.sh`, in `make enforce` |
| The app's version is the last one released, on the line release-please rewrites | `scripts/check_version.sh`, in `make enforce` |
| No source check takes code for a comment or a literal, or misreads an import | `scripts/check_swift_reads.sh`, in `make enforce` |
| `ci.yml` and the toolchain action are what `make workflow` writes | `scripts/check_workflows.sh`, in `make lint` |
| A job that can write runs nothing of a pull request; `scripts/workflow_trust.py` lists the rules and what it does not see | `scripts/check_workflows.sh`, in `make lint` |
| An issue or a pull request is given only labels the issue form lists, or `needs-triage`; every file has a component | `scripts/labels_selftest.sh`, in `make selftest` |
| Workflows keep the CI rules below | `scripts/check_workflows.sh`, in `make lint` |
| No unused code in the package, its tests, the app or `SymPyEngine`; code only a test uses is used, and `Trial/` is not scanned; it fails if the scan left a file out, as it does all of them in a checkout inside a folder named `.build` | `scripts/check_unused.sh`, in `make unused` |
| A check refuses the violation it exists for | `make selftest` |
| `make selftest` fails on a failing or silent self-test, on a part with none in it, and on a `PART` that is no part | `scripts/selftest_loop_selftest.sh`, in `make selftest` |
| The parts of the self-tests that `make ci` runs are together all of them, each once | `scripts/selftest_loop_selftest.sh`, in `make selftest` |

An exception to a lint sits on the one item it covers, with its reason. For
`make unused` it is the comment `// periphery:ignore - <reason>`, and one over
code that is used fails.

`make lint` runs SwiftLint, shellcheck and actionlint, then
`make check-workflows` and `make check-trial`, and runs every one even when
one before it fails.

`make enforce` runs the checks on the source, the projects and the docs, each
a target of its own, such as `make check-reads`, and runs every one even when
one before it fails. They read the files git lists, tracked or untracked and
not ignored. A file git ignores, a repository inside the tree and what a link
leads to are not read. `make check-reads` and `make check-size` read every Swift file among
them, the tests' and the engine trial's included. `make check-network`,
`make check-print` and `make check-clock` read only the source that ships:
`Sources` and `App`, and `bridge/` for the network.

The checks on Swift stand on one reader, `scripts/swift_source.py`.
`make check-reads` fails a file in which it takes code for a comment or a
literal, or reads the imports other than as the compiler's parser does. It
refuses some valid Swift too, among it a file that holds:

- an import in a form `scripts/swift_imports.py` does not list: two
  statements on one line, an attribute other than `@testable`,
  `@preconcurrency` and `@_implementationOnly`, a module path on the next
  line, a module name in backticks that is not a plain identifier, or
  `@_exported`;
- a parameter whose outer name is `import`;
- `#if` branches that do not parse together as Swift, such as text for a
  later compiler under `#if compiler(>=...)`, or an `#error` over several
  lines in one;
- a `/` the reader takes for the start of a regular expression and the
  compiler for an operator, or the other way round: an unspaced division of
  a name that ends in an emoji or is `each`, `some` or `any`, or the
  operator passed twice on a line, as in `g(/, g(/, a))`;
- a carriage return.

## Toolchains and dependencies

- The Xcode version is pinned in `.xcode-version` and CI selects exactly
  that.
- The tools the checks run are pinned in `tools.lock`: each tool, its
  exact version, the SHA-256 of the release archive it is installed from,
  and its licence. They are run as programs and are not shipped in the
  app. `make bootstrap` installs exactly those into `.build/tools`, on a
  Mac and on the runner alike, and installs nothing from a download that
  failed or whose checksum differs.
  `make toolchain` fails when a tool reports another version or was
  installed from an archive with another checksum, and when `tools.lock`
  and the list in `scripts/tools.sh` differ.
- `scripts/pin_tool.sh <tool> <version> [licence]` is the one writer of a
  tool's line. It writes the line only once it has the archive and has
  found the tool in it. A tool joins `tools.lock` in the change that adds
  it, with its licence, and a checksum of zeros is refused.
- The engine trial is built from the archives pinned in `python.lock`, in
  the same form: python.org's iOS XCframework of CPython, and the wheels of
  SymPy and mpmath. `make engine-bootstrap` installs them into
  `.build/engine`, which is not committed. It verifies each checksum before
  it unpacks the archive, installs nothing from a download that failed or
  whose checksum differs, and leaves out CPython's testbed, the standard
  library's test suite, and its `_socket` and `_ssl` modules, failing if
  any of those is not where it expects it. `python.lock` gives each
  archive's own licence; the other projects' code built into the
  interpreter's modules, and its licences, are listed in
  [docs/python-licences.md](docs/python-licences.md).
  `python.lock` also pins, in the same form, the development tools
  `make engine-sympy-tests` runs SymPy's tests with: pytest, hypothesis, and
  the wheels each imports, each with its licence. `scripts/embed_python.sh`
  copies only SymPy and mpmath into a build, so none is built into an app.
  `scripts/pin_python.sh <name> <version> [licence]` is the one writer of
  those lines, as `scripts/pin_tool.sh` is of `tools.lock`'s, and a
  checksum of zeros is refused.
- The editor's maths font is STIX Two Math 2.13 b171, the last release of
  STIX Two with built fonts, committed at
  `Sources/Editor/Resources/STIXTwoMath-Regular.otf` (838,652 bytes,
  SHA-256 `3a5f3f26f40d5698b3c62dd085d48d6663696a3f80825aab8b553d5097518e8c`)
  from `fonts/static_otf` at the tag `v2.13b171` of
  github.com/stipub/stixfonts, with that tag's `OFL.txt`, the SIL Open Font
  License 1.1, beside it. The licence lets the font be bundled with the app
  unchanged with its licence, and the font is small, so it is committed
  rather than downloaded by `make bootstrap`; `EditorTests` holds its
  version. A newer font is a change of its own.
- periphery, which `make unused` runs, gets no further releases: its
  repository is archived at 3.8.0, and its author made the project
  commercial. It reads the index the pinned Xcode writes. If an Xcode's index
  is one it cannot read, a tool that reads the same index, or a check of our
  own, replaces it. SwiftLint's `unused_declaration` rule was tried in its
  place, and with the build logs Swift 6.4's package build writes it analysed
  no file and passed.
- Dependabot proposes updates to the Swift packages and the GitHub Actions
  once a week, each kind in one pull request. `tools.lock` and `python.lock`
  are moved by hand, with the scripts above. A pull request that moves
  `actions/checkout` fails `make lint` until `CHECKOUT` in
  `scripts/render_workflow.py` is moved to match and `make workflow` is run.
- Generated files are committed, and a check fails when one is not what
  writes it: `make lint` for the workflow and the toolchain action, and
  `make enforce` for the two Xcode projects.

## Comments and prose

- A code comment says what is true now and why. A comment on a check, a
  workflow or a config line says what it is for, and may cite the incident
  behind it.
- Plain declarative prose, Australian spelling, no emoji, no marketing.

## Commits, branches and pull requests

- A commit subject is a sentence saying what the system now does, because
  it becomes the changelog line:
  `feat(core): a template wraps the selection it is inserted over`.
- Types: `feat`, `fix`, `docs`, `test`, `ci`, `chore`, `refactor`, `perf`.
  Scopes: `core`, `layout`, `engine`, `ui`, `app`, `docs`, `ci`, `scripts`,
  `tests`, `deps`.
- A branch is named `type(scope)/kebab-summary`.
- One concern per pull request, squash-merged, with the squash title and
  message written out.
- A pull request's body says what the system now does, how it is kept
  true and what was not checked, then `Closes #N`.
- Issues are filed through the form, which labels them by component and kind;
  one that names no component is labelled `needs-triage`. A pull request is
  labelled by the paths it touches, from the table in
  `scripts/label_pull_request.py`, and its Label Pull Request check fails
  while it carries no component label. That check is not a required one.
  Only a pull request from a branch of this repository, not one Dependabot
  opened, is labelled. Any other is only checked, by a job that cannot write,
  whoever starts the run: the check names the labels a maintainer adds, and
  passes once one is on. Dependabot's pull requests carry their component
  label from `.github/dependabot.yml`, and the release pull request carries
  `app`.

### Stacked pull requests

A change that splits into several concerns goes up as a stack: one pull
request per concern, one commit per pull request, each based on the branch
of the one below it, and the bottom one on `main`.

- Join the chain into a GitHub stack when its pull requests are opened:
  `gh stack submit`, or `gh stack link <bottom> … <top>` for pull requests
  that already exist.
- Keep the stack one line: a pull request has at most one on top of it.
- Fix a pull request in the middle by amending its commit, then
  `gh stack rebase --upstack` and `gh stack push`.
- Merge once every pull request to land is green, with squash, from the
  highest of them: `gh stack merge <number> --squash`.
- Never pass `--delete-branch` to `gh pr merge` when another pull request
  is based on that branch.

## CI

- `.github/workflows/ci.yml` and the toolchain action are generated.
  `make workflow` writes them from the legs of `ci`, as make resolves them,
  and `make lint` fails when either differs from what
  `scripts/render_workflow.py` writes. A job, a step or a name changes there,
  not in the files. Each job checks out the commit, runs the toolchain
  action, and runs its leg; CI Success checks out the commit and runs the
  verdict.
- In every workflow: top-level permissions are exactly
  `permissions: contents: read`, and a job may widen its own. Every job runs
  on a named image, never `-latest`: `xcode-27` for the legs in `ci.yml`, and
  `ubuntu-24.04` for CI Success and every other workflow, which build nothing
  and so do not wait for a runner that builds. Every job has
  a timeout. An action from outside the repository is
  pinned to a full commit SHA. No job or step continues on error. No job but
  `ci.yml`'s verdict job is named `CI Success`.
- No workflow runs on `pull_request_target`, which GitHub's default event
  policy blocks in public repositories. A job that can write, or that runs
  on `issues`, `issue_comment` or `workflow_run`, uses only the actions
  `scripts/workflow_trust.py` lists, checks out only the commit its event
  runs on, and runs only the scripts it lists. On `pull_request` that commit
  is the pull request's own, script included, so a job that can write there
  runs only for a branch of this repository not opened by Dependabot, under
  the condition the script names, and writes only `pull-requests` and
  `issues`: at most it labels, comments, edits a title or a body, closes and
  approves, which no rule on main requires. By GitHub's documentation, not
  observed here, a fork's token only reads, as does Dependabot's in a run
  Dependabot starts. No `run:`, in a
  workflow or an action of the repository, holds an expression: text from an
  issue or a pull request is never part of a command.
- A workflow that runs on a push or a pull request has a concurrency group
  named for the workflow, which cancels a superseded run on a pull request
  and never a run on `main` that has started. Of the runs on `main` waiting
  to start only the newest is kept.
- One aggregate job, **CI Success**, needs every other job and fails unless
  each succeeded or was skipped. A run cancelled because a newer one
  superseded it reports a failed CI Success; if that is the latest on a
  head, re-run it.
- These checks stop a workflow from drifting by accident. They do not stop
  a change made to get past them; review does.

## Decisions

`docs/adr/NNNN-kebab-title.md`, numbered in order and never renumbered.

- A header block: `Status`, `Date`, `Depends on`, `Supersedes`,
  `Superseded by`.
- State the scope of the evidence, and cite the reproducer.
- A kill criterion names a reading that exists: a test, a script, a
  command, with where it is taken from.
- Record zeros with their denominators.
- An accepted ADR keeps the text it was accepted with, and changes by a
  dated amendment.
- An open arc keeps a log, `docs/adr/log-NNNN.md`, and its ADR is written
  from the log when the arc closes.

## Releases

Versions come from [release-please](https://github.com/googleapis/release-please).
The conventional commit subjects on `main` since the last release accumulate
in one release pull request, titled `chore(app): release <version>`, which
carries the next version, the changelog and `Config/Version.xcconfig`. A
`feat` raises the minor version and a `fix` the patch; before 1.0.0 a
breaking change raises the minor too. Merging the
pull request tags the version and makes the GitHub release. That pull request
and `CHANGELOG.md` are never edited by hand.

The workflow needs the repository setting "Allow GitHub Actions to create and
approve pull requests". It opens and updates the pull request with its own
token, and GitHub creates the CI run for it waiting for approval. Before
merging, someone with write access chooses "Approve workflows to run" on it,
and the required checks report. A later push to `main` updates it, and its
new run waits again.

release-please reads each commit's message, which a squash merge here makes
the pull request's title alone. It is set to ignore a `BEGIN_COMMIT_OVERRIDE`
section in a merged pull request's body, which its author could edit after
the merge to rewrite the changelog and the version.

## House rules

- Every sentence in the README and in `docs/what-is-true-today.md` is true,
  and where a claim can be tested a test keeps it.
- A result on screen came from the engine or from the native arithmetic,
  never from a language model.
- Nothing a person types, plots or photographs leaves the device.
