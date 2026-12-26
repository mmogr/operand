# Releasing the app: privacy

What App Store Connect asks about privacy, what the answers are, and what holds
each. Apple's words are quoted from the pages linked, as they were on 26
December 2026.

## The App Store's questions

| It asks | The answer | What holds it |
| --- | --- | --- |
| Whether "you or your third-party partners collect data from your app" ([Manage app privacy](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy)) | "No, we do not collect data from this app". The label is then "Data Not Collected", and there is no further question | [ADR 0001](adr/0001-the-app-opens-no-network-connection.md): the app opens no network connection |
| Whether data is used to track | No. It is not asked once the answer above is no | The same, and `NSPrivacyTracking` is false |

Apple says what collecting is: "“Collect” refers to transmitting data off the
device in a way that allows you and/or your third-party partners to access it
for a period longer than what is necessary to service the transmitted request in
real time" ([App privacy details](https://developer.apple.com/app-store/app-privacy-details/)).
The app sends nothing. `scripts/check_no_network.sh`, in `make enforce`, fails on
the network APIs ADR 0001 lists in the app's Swift and in `bridge/`, and
`scripts/check_engine_bundle.sh` fails the build on an app that has Python's
`_socket` or `_ssl`. ADR 0001 says what the first of them does not see.

Two things leave the app and are not it sending data. The address of its source,
on the Licences screen, is opened in the browser when it is tapped. The system
backs up the saved worksheet with the rest of the phone, if the phone is backed up.

## The manifests

Apple asks for a manifest beside each program or library, not one for the whole:
"For each executable or dynamic library in an app that uses a required reason
API, the bundle that includes the executable or dynamic library needs to include
a privacy manifest file that reports the API"
([Describing use of required reason API](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api)).
A library from elsewhere "can’t rely on the privacy manifest files for apps that
link" it. So the app has three:

| Manifest | In the app | Of |
| --- | --- | --- |
| `App/PrivacyInfo.xcprivacy` | `PrivacyInfo.xcprivacy` | The app's own code, and `SymPyEngine`'s, which is linked into the same program |
| `App/Python.xcprivacy` | `Frameworks/Python.framework/PrivacyInfo.xcprivacy` | The interpreter. Its archive has no manifest for it, so `scripts/embed_engine.sh` puts this one there |
| In the interpreter's archive, as `_hashlib.xcprivacy` | `Frameworks/_hashlib.framework/PrivacyInfo.xcprivacy` | OpenSSL, built into `_hashlib` |

Each says that nothing is collected and nothing is tracked, and names no domain.

## The APIs that need a reason

| In | It imports | What calls it | Reason |
| --- | --- | --- | --- |
| The app's own code | None of Apple's list | | None is given |
| `Python.framework` | `stat`, `fstat`, `lstat`, `fstatat` | The interpreter, as it looks for a module in the app and opens its file: `Lib/importlib/_bootstrap_external.py` through `Modules/posixmodule.c`, and `Modules/_io/fileio.c` | `C617.1`: "access the timestamps, size, or other metadata of files inside the app container, app group container, or the app’s CloudKit container" |
| `Python.framework` | `mach_absolute_time` | `Python/pytime.c`, its monotonic clock, which times a wait for a lock and a pass of the garbage collector | `35F9.1`: "access the system boot time in order to measure the amount of time that has elapsed between events that occurred within the app or to perform calculations to enable timers" |
| `Python.framework` | `statfs`, `fstatfs` | Nothing: see below | None is given |
| `_hashlib.framework` | `stat`, `fstat` | OpenSSL | `C617.1`, as the archive has it |

The reasons and their words are from
[NSPrivacyAccessedAPIType](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype).
The interpreter's `_remote_debugging`, which profiles another process, imports
`fstat` too, to read a saved profile. The app has no use for the module and never
calls it, so it is left out of the app and needs no reason.

### Disk space: an API that is imported and not called

`Python.framework` imports `statfs` and `fstatfs` for `os.statvfs` and
`os.fstatvfs` alone. In the app only `shutil.disk_usage` and `multiprocessing`'s
heap call those, and neither SymPy, mpmath nor the bridge calls either. Apple's
reasons for disk space are to show it to a person, to check that there is room to
write, to put it in a bug report, and health research. None is true here, so none
is given, and the check fails once another file of Python in the app names
`statvfs`, `fstatvfs` or `disk_usage`.

This can stop an upload: Apple says that an app that does not "describe their use
of required reason API" is not accepted, and App Store Connect may take the import
for a use. No build has been uploaded, so what it says is not known. The way out
would then be an interpreter built without `os.statvfs`, and not a reason that is
not so.

## How it was found, and what holds it

- **By the symbols.** `scripts/privacy.py` reads what each program and library
  in the built app imports, with `nm`, and the Objective-C methods it calls, with
  `otool`, and looks for each name of Apple's list. On the interpreter's
  `ios-arm64` half and on its simulator half it finds the same.
- **By what runs.** In an iPhone Duo simulator on iOS 27.1 a library loaded with
  `DYLD_INSERT_LIBRARIES` stood in for each of those functions and wrote down
  each call that came from the app or a library in it, as the app opened a saved
  worksheet and the engine worked it out. `Python.framework` called `stat` 2,922
  times, `fstat` 634 times and `mach_absolute_time` 200 times, where the count of
  that one stopped. No other library in the app, nor its own code, read a file's
  metadata by any of them, and nothing called `statfs`, `fstatfs`, `lstat` or
  `fstatat`. Every file was in the app, but for `/dev/null` and `/dev/urandom`,
  which the interpreter had open, and `pyvenv.cfg`, the settings of a Python
  environment, looked for beside the app and not there. This was one run, by hand.
- **In every build.** `scripts/check_engine_bundle.sh` runs `scripts/privacy.py`
  on the built app, and the build fails on an API of Apple's list with no reason in
  the manifest beside it, and on a reason for one that is not used.
- **In `make enforce`.** `scripts/check_privacy.sh` fails on a manifest that says
  data is collected or tracked, on a key Apple does not list, and on a reason that
  is not one Apple lists for its API.

Neither sees an API reached by a name made as the app runs, and Apple's list is
the one of the date above: it is read again before each release.
