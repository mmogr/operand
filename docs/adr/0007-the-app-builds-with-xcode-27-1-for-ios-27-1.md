# ADR 0007: The app builds with Xcode 27.1 for iOS 27.1, on the `xcode-27` runner

- **Status:** Accepted.
- **Date:** 2026-12-20
- **Depends on:** [ADR 0005](0005-layout-follows-size-classes-and-system-containers.md)
- **Supersedes:** nothing
- **Superseded by:** nothing

## Context

The layout in [ADR 0005](0005-layout-follows-size-classes-and-system-containers.md)
uses the iPhone Duo layout APIs. In the one app that already ships them,
those layouts are compiled only by Swift 6.4 or later and run only on iOS
27.1, so they need Xcode 27.1 or later: Xcode 27.0 has that compiler without
the iOS 27.1 SDK ([mmogr/ggchat `docs/contributing.md` at `bac00bb`](https://github.com/mmogr/ggchat/blob/bac00bb26b8042f8ac703553067025b0a9a44093/docs/contributing.md?plain=1#L9-L13),
lines 9 to 13). If the hosted macOS runner CI uses has no Xcode with that
SDK, the Duo layouts have to sit behind `#if compiler` and `#available`
gates, and CI never compiles them.

The same layout serves an ordinary iPhone and an iPad ([the spec](../spec.md)),
so CI also needs simulators of both at or above the deployment target.

CI and the development Mac build with the same Xcode, so the version is
named once, in `.xcode-version`.

## Decision

**The app builds with Xcode 27.1 (build 27A9275), which ships Swift 6.4.
The deployment target is iOS 27.1. Every leg of CI runs on the runner image
labelled `xcode-27` and builds every layout, with no gate on the Duo APIs.**

- `.xcode-version` holds `27.1`. CI selects
  `/Applications/Xcode_27.1.app` from that file. It does not rely on the
  image's default Xcode, which is a property of one image version.
- `27.1` names one Xcode only together with build 27A9275. The
  runner-images README says a new patch version replaces the previous one,
  and a path named for a version can then hold the patch: in the
  `macos-26-arm64` manifest cited below, the row
  `| 26.4.1 | 17E202 | /Applications/Xcode_26.4.1.app | /Applications/Xcode_26.4.app |`
  makes `Xcode_26.4.app` a link to Xcode 26.4.1. The check that enforces
  the pin (issue #7) asserts the build as well as the version.
- The compiler is the one Xcode 27.1 ships:
  `Apple Swift version 6.4 (swiftlang-6.4.0.34.1 clang-2100.3.34.1)`.
- The runner label is `xcode-27`. Not `xcode-27-xlarge`, which is a larger
  runner; not `macos-26` or `macos-latest`, whose newest Xcode is 26.6 with
  no iOS 27 SDK.
- CI Success is not a leg: it builds nothing, and reads whether the other jobs
  passed. It runs on `ubuntu-24.04`. On `xcode-27` it waited for a runner
  behind the builds of other runs: in runs 51477534156, 51468562521,
  51486728447, 51471360172 and 51487200597 it ended 1.2, 2.6, 4.1, 9.2 and 9.4
  minutes after the last of the jobs it reads, about 15 seconds of that its own.
- Xcode 27.1 is taken over 27.2 for two reasons. It is the first Xcode with
  the iOS 27.1 SDK the Duo layouts need. And one pin has to hold on both the
  development Mac and CI: on the development Mac, Xcode 27.1 is the only
  Xcode installed (read below). A second Xcode on the Mac removes this
  reason.
- The cost, weighed: the image's iOS 27.1 runtime carries only iPhone Duo.
  Its ordinary iPhones and iPads are on iOS 27.0, below the deployment
  target, and on iOS 27.2. Under Xcode 27.1, CI has an iPhone 17 and an
  iPad (A16) on the iOS 27.2 runtime, above the target, and each booted
  (run 50500715783, below). That an app runs on them has not been read.
  Each boot took about 4 to 9 minutes. The iPhone Duo on its own iOS 27.1
  runtime took 4 minutes 38 seconds, no faster than the iPhone 17 on iOS
  27.2 at 4 minutes 12 seconds, so the slow boots are a cost of the image
  and not of the pin. On the development Mac the iOS 27.1 runtime supports
  only iPhone Duo and there is no iOS 27.2 runtime, so the Mac has no
  simulator of an ordinary iPhone or iPad at or above the deployment
  target today.
- Xcode 27.2 (27B52, Swift 6.4.2) is also on the image, with its own iOS
  27.2 SDK and its own iPhone Duo simulator on an iOS 27.2 runtime. A move
  to 27.2 is a change to `.xcode-version`, an Xcode installed on the
  development Mac, and an amendment here.
- The iOS 27.1 SDK is present, so the fallback (gates, and an issue to drop
  them later) does not apply.

## Evidence and its scope

Three readings of one image, `xcode-27-arm64` version 20261216.0451.1, on
2026-12-19 (UTC), and one of the development Mac on the same day (UTC).

**The image manifest.** [`images/macos/xcode-27-arm64-Readme.md` at `f4a4cde`](https://github.com/actions/runner-images/blob/f4a4cde3482c9e05ed4015515fbce0767e404fa9/images/macos/xcode-27-arm64-Readme.md),
the commit "Updating readme file for xcode-27-arm64 version 20261216.0451.1",
also published at the image's own tag,
[`xcode-27-arm64/20261216.0451`](https://github.com/actions/runner-images/blob/xcode-27-arm64/20261216.0451/images/macos/xcode-27-arm64-Readme.md).
The [runner-images README](https://github.com/actions/runner-images/blob/693a7c7b38612637b096bdd04dd4df230c3a8e7c/README.md)
at `693a7c7` gives the label: `xcode-27` or `xcode-27-xlarge`, arm64.
Excerpted from the manifest, with unrelated rows dropped and the padding in
table cells trimmed:

```
- OS Version: macOS 27.0.1 (26A434)
- Image Version: 20261216.0451.1

| Version | Build | Path | Symlinks |
| --- | --- | --- | --- |
| 27.3 | 27C47 | /Applications/Xcode_27.3_Release_Candidate.app | /Applications/Xcode_27.3.0.app<br>/Applications/Xcode_27.3.app |
| 27.2 | 27B52 | /Applications/Xcode_27.2.app | /Applications/Xcode_27.2.0.app |
| 27.1 (default) | 27A9275 | /Applications/Xcode_27.1.app | /Applications/Xcode_27.1.0.app<br>/Applications/Xcode.app |
| 27.0 | 27A266a | /Applications/Xcode_27.app | /Applications/Xcode_27.0.0.app<br>/Applications/Xcode_27.0.app |

| SDK | SDK Name | Xcode Version |
| --- | --- | --- |
| iOS 27.1 | iphoneos27.1 | 27.1 |
| Simulator - iOS 27.1 | iphonesimulator27.1 | 27.1 |

| Name | OS | Simulators |
| --- | --- | --- |
| iOS 27.0 | 27.0 | iPhone 17<br>iPhone 17e<br>iPhone 18 Pro<br>iPhone 18 Pro Max<br>iPhone Air<br>iPad (A16)<br>iPad Air 11-inch (M4)<br>iPad Air 13-inch (M4)<br>iPad mini (A17 Pro)<br>iPad Pro 11-inch (M5)<br>iPad Pro 13-inch (M5) |
| iOS 27.1 | 27.1 | iPhone Duo |
| iOS 27.2 | 27.2 | iPhone 17<br>iPhone 17e<br>iPhone 18 Pro<br>iPhone 18 Pro Max<br>iPhone Air<br>iPad (A16)<br>iPad Air 11-inch (M4)<br>iPad Air 13-inch (M4)<br>iPad mini (A20 Pro)<br>iPad Pro 11-inch (M5)<br>iPad Pro 13-inch (M5) |
| iOS 27.2 | 27.2 | iPhone Duo |
```

For comparison, [`macos-26-arm64-Readme.md` at `392c1e8`](https://github.com/actions/runner-images/blob/392c1e873c55538dfe8e5f204d479195e9adcf1c/images/macos/macos-26-arm64-Readme.md),
image 20261207.0551.1, lists Xcode 26.0.1 to 26.6 and no iOS SDK newer
than 26.5.

**The first run.** [Run 50499230198](https://github.com/mmogr/operand/actions/runs/50499230198),
from commit `eccfe71` on a branch made for the reading and since deleted.
Its workflow is the first one under [Reproducers](#reproducers). Lines
excerpted from its log, under the name of the step that printed them, with
timestamps and trailing spaces removed:

```
[Set up job]
Image: xcode-27-arm64
Version: 20261216.0451.1

[Image]
ImageOS=macos27 ImageVersion=20261216.0451.1
ProductVersion:		27.0.1

[Default Xcode]
/Applications/Xcode_27.1.app/Contents/Developer
Xcode 27.1
Build version 27A9275
Apple Swift version 6.4 (swiftlang-6.4.0.34.1 clang-2100.3.34.1)

[Xcode 27.1]
Xcode 27.1
Build version 27A9275
Apple Swift version 6.4 (swiftlang-6.4.0.34.1 clang-2100.3.34.1)
iOS SDKs:
	iOS 27.1                      	-sdk iphoneos27.1
iOS Simulator SDKs:
	Simulator - iOS 27.1          	-sdk iphonesimulator27.1

[Simulator runtimes and device types]
== Runtimes ==
iOS 27.0 (27.0 - 24A434) - com.apple.CoreSimulator.SimRuntime.iOS-27-0
iOS 27.1 (27.1 - 24A94425) - com.apple.CoreSimulator.SimRuntime.iOS-27-1
iOS 27.2 (27.2 - 24B91016s) - com.apple.CoreSimulator.SimRuntime.iOS-27-2-iPhone19-4
iOS 27.2 (27.2 - 24B8117) - com.apple.CoreSimulator.SimRuntime.iOS-27-2
== device types matching Duo
iPhone Duo (com.apple.CoreSimulator.SimDeviceType.iPhone-Duo)
== iOS 27.1 runtime
iOS 27.1 (27.1 - 24A94425) - com.apple.CoreSimulator.SimRuntime.iOS-27-1
-- iOS 27.1 --
    iPhone Duo (02705C03-0C87-48E3-9E18-DA670F27CAE9) (Shutdown)
```

A summary assembled from the same log, not lines copied from it: the step
"Xcode apps under /Applications" ran `xcodebuild -version` and
`swift --version` under each Xcode on the image.

```
/Applications/Xcode_27.1.app       Xcode 27.1  27A9275  Apple Swift version 6.4 (swiftlang-6.4.0.34.1 clang-2100.3.34.1)
/Applications/Xcode_27.2.app       Xcode 27.2  27B52    Apple Swift version 6.4.2 (swiftlang-6.4.2.1.9 clang-2100.4.1.1)
/Applications/Xcode_27.3_Release_Candidate.app
                                   Xcode 27.3  27C47    Apple Swift version 6.4.4 (swiftlang-6.4.4.3.6 clang-2100.5.3.3)
/Applications/Xcode_27.app         Xcode 27.0  27A266a  Apple Swift version 6.4 (swiftlang-6.4.0.34.1 clang-2100.3.34.1)
/Applications/Xcode.app -> /Applications/Xcode_27.1.app
```

**The second run.** [Run 50500715783](https://github.com/mmogr/operand/actions/runs/50500715783),
from commit `0701a3a` on another branch made for the reading and since
deleted. Its workflow is the second one under [Reproducers](#reproducers).
Under Xcode 27.1 it boots an iPhone 17 and an iPad (A16) on the iOS 27.2
runtime and the iPhone Duo on iOS 27.1, waits for each with
`simctl bootstatus`, lists the booted device and shuts it down; then it
lists the simulators under Xcode 27.2. Lines excerpted from its log, as
above:

```
[Set up job]
Image: xcode-27-arm64
Version: 20261216.0451.1

[Image]
ImageOS=macos27 ImageVersion=20261216.0451.1

[Lists under Xcode 27.1]
Xcode 27.1
Build version 27A9275
== Runtimes ==
iOS 27.0 (27.0 - 24A434) - com.apple.CoreSimulator.SimRuntime.iOS-27-0
iOS 27.1 (27.1 - 24A94425) - com.apple.CoreSimulator.SimRuntime.iOS-27-1
iOS 27.2 (27.2 - 24B8117) - com.apple.CoreSimulator.SimRuntime.iOS-27-2
iOS 27.2 (27.2 - 24B91016s) - com.apple.CoreSimulator.SimRuntime.iOS-27-2-iPhone19-4
-- iOS 27.1 --
    iPhone Duo (02705C03-0C87-48E3-9E18-DA670F27CAE9) (Shutdown)
-- iOS 27.2 --
    iPhone 17 (05C22DCA-6EC8-42A1-8643-809849D2E8EC) (Shutdown)
    iPad (A16) (6B8BB7FC-886A-41FC-BC7D-EA9DDDEAA624) (Shutdown)
-- iOS 27.2 --
    iPhone Duo (76F23A9A-4125-41F1-BB30-303F85A79E46) (Shutdown)

[Boots under Xcode 27.1]
Xcode 27.1
Build version 27A9275
== iPhone 17 on com.apple.CoreSimulator.SimRuntime.iOS-27-2: 05C22DCA-6EC8-42A1-8643-809849D2E8EC
boot exit 0
Monitoring boot status for iPhone 17 (05C22DCA-6EC8-42A1-8643-809849D2E8EC).
Device already booted, nothing to do.
    iPhone 17 (05C22DCA-6EC8-42A1-8643-809849D2E8EC) (Booted)
== iPad (A16) on com.apple.CoreSimulator.SimRuntime.iOS-27-2: 6B8BB7FC-886A-41FC-BC7D-EA9DDDEAA624
boot exit 0
Monitoring boot status for iPad (A16) (6B8BB7FC-886A-41FC-BC7D-EA9DDDEAA624).
Device already booted, nothing to do.
    iPad (A16) (6B8BB7FC-886A-41FC-BC7D-EA9DDDEAA624) (Booted)
== iPhone Duo on com.apple.CoreSimulator.SimRuntime.iOS-27-1: 02705C03-0C87-48E3-9E18-DA670F27CAE9
boot exit 0
Monitoring boot status for iPhone Duo (02705C03-0C87-48E3-9E18-DA670F27CAE9).
Device already booted, nothing to do.
    iPhone Duo (02705C03-0C87-48E3-9E18-DA670F27CAE9) (Booted)

[Lists under Xcode 27.2]
Xcode 27.2
Build version 27B52
== Runtimes ==
iOS 27.0 (27.0 - 24A434) - com.apple.CoreSimulator.SimRuntime.iOS-27-0
iOS 27.1 (27.1 - 24A94425) - com.apple.CoreSimulator.SimRuntime.iOS-27-1
iOS 27.2 (27.2 - 24B8117) - com.apple.CoreSimulator.SimRuntime.iOS-27-2
iOS 27.2 (27.2 - 24B91016s) - com.apple.CoreSimulator.SimRuntime.iOS-27-2-iPhone19-4
-- iOS 27.1 --
    iPhone Duo (02705C03-0C87-48E3-9E18-DA670F27CAE9) (Shutdown)
-- iOS 27.2 --
    iPhone 17 (05C22DCA-6EC8-42A1-8643-809849D2E8EC) (Shutdown)
    iPad (A16) (6B8BB7FC-886A-41FC-BC7D-EA9DDDEAA624) (Shutdown)
-- iOS 27.2 --
    iPhone Duo (76F23A9A-4125-41F1-BB30-303F85A79E46) (Shutdown)
```

By the log's timestamps, from each device's `==` line to its `Booted`
line: iPhone 17, 4 minutes 12 seconds; iPad (A16), 8 minutes 31 seconds;
iPhone Duo, 4 minutes 38 seconds. The step took 18 minutes 42 seconds and
the job 19 minutes 41 seconds.

**The development Mac.** On 2026-12-19 (UTC):

```
$ ls /Applications | grep -i xcode
Xcode.app
$ xcodebuild -version
Xcode 27.1
Build version 27A9275
$ swift --version
swift-driver version: 1.168.6 Apple Swift version 6.4 (swiftlang-6.4.0.34.1 clang-2100.3.34.1)
Target: arm64-apple-macosx27.3.0
$ xcrun simctl list runtimes | grep iOS
iOS 18.4 (18.4 - 22E238) - com.apple.CoreSimulator.SimRuntime.iOS-18-4
iOS 26.1 (26.1 - 23B86) - com.apple.CoreSimulator.SimRuntime.iOS-26-1
iOS 26.5 (26.5 - 23F77) - com.apple.CoreSimulator.SimRuntime.iOS-26-5
iOS 27.0 (27.0 - 24A434) - com.apple.CoreSimulator.SimRuntime.iOS-27-0
iOS 27.1 (27.1 - 24A94425) - com.apple.CoreSimulator.SimRuntime.iOS-27-1
$ xcrun simctl list runtimes -j | python3 -c 'import json,sys; r=[r for r in json.load(sys.stdin)["runtimes"] if r["identifier"].endswith("iOS-27-1")][0]; print(", ".join(d["name"] for d in r["supportedDeviceTypes"]))'
iPhone Duo
```

The readings agree: the same image version in all three, the same four
Xcodes in the manifest and the first run, the iOS 27.1 SDK and the iOS
27.1 runtime with iPhone Duo under Xcode 27.1, and the same Xcode 27.1
build and Swift 6.4 on the image and on the Mac.

The scope:

- One image version. The image is replaced by newer versions (the manifest
  before this one was for 20261123.0387.2). The runner-images README says
  that a new patch version of Xcode replaces the previous one, that betas
  and release candidates are provided as they are, and that "only three
  major.minor versions of platform tools and simulator runtimes will be
  available for installed Xcode, including beta/RC versions". The image
  holds iOS runtimes 27.0, 27.1 and 27.2 and an Xcode 27.3 release
  candidate, so a later image can drop the iOS 27.1 runtime while Xcode
  27.1 stays.
- Nothing was compiled and no app was run. The repository holds no code
  yet, so the readings show that the SDK, the runtimes and the devices exist
  and that the simulators boot, not that the layouts build or that an app
  runs on them.

## Kill criterion

The reading is the following. Items 1 to 4 are taken in a job on
`xcode-27`, with
`DEVELOPER_DIR=/Applications/Xcode_$(cat .xcode-version).app/Contents/Developer`:

1. `xcodebuild -version`, which today prints Xcode 27.1, build 27A9275;
2. `xcodebuild -showsdks`, which today lists `iphoneos27.1`;
3. `xcrun simctl list runtimes` and `xcrun simctl list devices available`,
   which today list the iOS 27.1 runtime with an iPhone Duo device, and the
   iOS 27.2 runtime with ordinary iPhones and iPads;
4. `xcrun simctl boot` and `xcrun simctl bootstatus` of one iPhone and one
   iPad on a runtime at or above the deployment target, and of the iPhone
   Duo on iOS 27.1, which today all boot. The run that took this item
   finished 19 seconds inside its 20-minute timeout, so a retake allows a
   longer one.

Item 5 is taken on the development Mac:

5. `ls /Applications | grep -i xcode` and `xcodebuild -version`, which
   today print only `Xcode.app`, and Xcode 27.1, build 27A9275.

The second workflow under [Reproducers](#reproducers) takes items 1, 3 and
4; the first takes 1 and 2. Both name Xcode 27.1 by its path rather than
reading `.xcode-version`. The commands for item 5 are under "The
development Mac" above.

The decision is revisited when any item reads otherwise: the Xcode is
missing or its build is not 27A9275, `iphoneos27.1` is gone, the iOS 27.1
runtime or its iPhone Duo is gone, or no iPhone and iPad at or above iOS
27.1 boot under the pinned Xcode. It is also revisited when an API the app
needs first appears in a later SDK, and when item 5 lists a second Xcode,
which removes the reason 27.1 is taken over 27.2. The first answer is to move
`.xcode-version` to the newest Xcode 27 on the image that is not a beta or
a release candidate, keep the deployment target at iOS 27.1, and record the
move as a dated amendment here.

## Reproducers

The two workflows the runs above came from, as they were run. Each ran from
a push to its own branch.

The first, `.github/workflows/runner-reading.yml` at `eccfe71`:

```yaml
# Prints the toolchain on the xcode-27 runner image, for the reading behind
# the Xcode and iOS versions the app builds with. Runs on a push to its own
# branch only.
name: Runner reading

on:
  push:
    branches:
      - 'ci(ci)/read-xcode-27-runner'

permissions:
  contents: read

jobs:
  read:
    name: Read the xcode-27 image
    runs-on: xcode-27
    timeout-minutes: 15
    steps:
      - name: Image
        run: |
          echo "ImageOS=${ImageOS:-unset} ImageVersion=${ImageVersion:-unset}"
          sw_vers
          uname -a
      - name: Default Xcode
        if: ${{ !cancelled() }}
        run: |
          xcode-select -p
          xcodebuild -version
          swift --version
      - name: Xcode 27.1
        if: ${{ !cancelled() }}
        run: |
          export DEVELOPER_DIR=/Applications/Xcode_27.1.app/Contents/Developer
          xcodebuild -version
          swift --version
          xcodebuild -showsdks
      - name: Simulator runtimes and device types
        if: ${{ !cancelled() }}
        run: |
          xcrun simctl list runtimes
          echo "== device types matching Duo"
          xcrun simctl list devicetypes | grep -i duo || echo "no iPhone Duo device type"
          echo "== iOS 27.1 runtime"
          xcrun simctl list runtimes | grep -E 'iOS 27\.1' || echo "no iOS 27.1 runtime"
          echo "== available devices"
          xcrun simctl list devices available
          echo "== all device types"
          xcrun simctl list devicetypes
      - name: SDKs of the default Xcode
        if: ${{ !cancelled() }}
        run: xcodebuild -showsdks
      - name: Xcode apps under /Applications
        if: ${{ !cancelled() }}
        run: |
          for app in /Applications/Xcode*.app; do ls -ld "$app"; done
          for app in /Applications/Xcode_*.app; do
            if [ -L "$app" ]; then continue; fi
            echo "== $app"
            DEVELOPER_DIR="$app/Contents/Developer" xcodebuild -version || echo "xcodebuild failed for $app"
            DEVELOPER_DIR="$app/Contents/Developer" swift --version || echo "swift failed for $app"
          done
```

The second, `.github/workflows/simulator-reading.yml` at `0701a3a`. Its
job took 19 minutes 41 seconds against its `timeout-minutes: 20`, so a
retake should allow a longer timeout:

```yaml
# Lists the simulators on the xcode-27 runner image under Xcode 27.1 and
# Xcode 27.2, and boots an iPhone and an iPad on the iOS 27.2 runtime and
# the iPhone Duo on iOS 27.1 under Xcode 27.1. Runs on a push to its own
# branch only.
name: Simulator reading

on:
  push:
    branches:
      - 'ci(ci)/read-simulators-under-xcode-27-1'

permissions:
  contents: read

jobs:
  read:
    name: Read the simulators on the xcode-27 image
    runs-on: xcode-27
    timeout-minutes: 20
    steps:
      - name: Image
        run: echo "ImageOS=${ImageOS:-unset} ImageVersion=${ImageVersion:-unset}"
      - name: Lists under Xcode 27.1
        if: ${{ !cancelled() }}
        env:
          DEVELOPER_DIR: /Applications/Xcode_27.1.app/Contents/Developer
        run: |
          xcodebuild -version
          xcrun simctl list runtimes
          xcrun simctl list devices available
      - name: Boots under Xcode 27.1
        if: ${{ !cancelled() }}
        env:
          DEVELOPER_DIR: /Applications/Xcode_27.1.app/Contents/Developer
        run: |
          udid_of() {
            xcrun simctl list devices available -j | python3 -I -c '
          import json, sys
          devices = json.load(sys.stdin)["devices"].get(sys.argv[1], [])
          print(next((d["udid"] for d in devices if d["name"] == sys.argv[2]), ""))
          ' "$1" "$2"
          }
          try_boot() {
            runtime="$1"
            name="$2"
            udid="$(udid_of "$runtime" "$name")"
            echo "== $name on $runtime: ${udid:-no such device}"
            if [ -z "$udid" ]; then return 0; fi
            if xcrun simctl boot "$udid"; then
              echo "boot exit 0"
              xcrun simctl bootstatus "$udid" || echo "bootstatus exit $?"
              xcrun simctl list devices | grep Booted || echo "nothing Booted"
              xcrun simctl shutdown "$udid" || echo "shutdown exit $?"
            else
              echo "boot exit $?"
            fi
          }
          xcodebuild -version
          try_boot com.apple.CoreSimulator.SimRuntime.iOS-27-2 "iPhone 17"
          try_boot com.apple.CoreSimulator.SimRuntime.iOS-27-2 "iPad (A16)"
          try_boot com.apple.CoreSimulator.SimRuntime.iOS-27-1 "iPhone Duo"
      - name: Lists under Xcode 27.2
        if: ${{ !cancelled() }}
        env:
          DEVELOPER_DIR: /Applications/Xcode_27.2.app/Contents/Developer
        run: |
          xcodebuild -version
          xcrun simctl list runtimes
          xcrun simctl list devices available
```

## Amendment, 2026-12-29: the app is for iPhone alone for now

The context says the same layout serves an ordinary iPhone and an iPad, so CI
needs simulators of both. The app is now for iPhone alone, iPhone Duo and
ordinary iPhones, and iPad is left until it is as it should be on those. The
deployment target, the Xcode and the runner are as they were.

- The app's spec sets `TARGETED_DEVICE_FAMILY` to `1`, where it was `1,2`, so
  the built app's `UIDeviceFamily` holds 1 alone.
  `scripts/check_app_device_family.sh`, in `make build-app`, fails on a built
  app that holds anything else.
- Items 3 and 4 of the kill criterion are read of an iPhone and of the iPhone
  Duo. That no iPad boots at or above the deployment target no longer brings
  the decision back.
- Why now: Xcode's check of a built app asks one that is for iPad, and does
  not require the full screen, to list all four orientations. The app listed
  none, and a build for a phone warned "All interface orientations must be
  supported unless the app requires full screen". With the family at `1` the
  same build from nothing does not: `xcodebuild build -project
  App/Operand.xcodeproj -scheme Operand -destination 'generic/platform=iOS'
  CODE_SIGNING_ALLOWED=NO`, with `EXPANDED_CODE_SIGN_IDENTITY=-` and
  `EXPANDED_CODE_SIGN_IDENTITY_NAME=-` for the script that installs the
  engine, read once before and once after, on a Mac. No upload was made.
- This does not say that an iPad cannot run the app. Whether one runs it as
  it runs an app made for iPhone has not been tried.

It is revisited when the app is taken up for iPad: the family is `1,2` again,
the app then lists the four orientations for iPad, the check above is changed
with it, and CI again needs a simulator of an iPad at or above the deployment
target.
