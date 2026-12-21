"""The device the engine trial runs on: a simulator, or an iPhone this Mac is
paired with. Each can be built for, installed on and launched, and gives the
trial's records of a launch. Used by scripts/engine_trial.py.

A team to sign with is passed on xcodebuild's command line alone, so it is
in no tracked file. Signing for a phone asks Apple for a provisioning
profile, through the account Xcode is signed in to. Whatever a tool prints
has these taken out before it is passed on: the team, the signer's name, the
phone's name, identifiers and network host name, and the home folder's path.
Anything else that names the person or the Mac is not, so the output is to be
read before it is posted.
"""

import json
import os
import re
import subprocess
import tempfile
import time

PROJECT = ["-project", "Trial/EngineTrial.xcodeproj", "-scheme", "EngineTrial", "-configuration", "Release"]
BUNDLE = "com.mattogrady.operand-trial"
PREFIX = "engine-trial: "
LOCKED_FOR, LOCKED_EVERY = 120, 5
STAYED_LOCKED = "the phone stayed locked for %d s" % LOCKED_FOR
# What is taken out of a tool's output, and what stands for it.
hidden = {}


class Failure(Exception):
    pass


def hide(output):
    text = re.sub(r"(Apple Develop(?:ment|er)|iPhone Developer): [^\n\"']*", r"\1: <signer>", output.decode("utf-8", "replace"))
    text = re.sub(r"[\w.-]+\.coredevice\.local\b", "<host>", text)
    text = text.replace(os.path.expanduser("~"), "~")
    for value, placeholder in hidden.items():
        text = re.sub(r"(?<!\w)%s(?!\w)" % re.escape(value), placeholder, text)
    return text


def attempt(command, timeout=None):
    """What went wrong with the command, or None, and what it printed."""
    try:
        done = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout)
    except subprocess.TimeoutExpired as error:
        return "gave no answer in %d s" % timeout, hide(error.stdout or b"")
    wrong = "exited with status %d" % done.returncode if done.returncode != 0 else None
    return wrong, hide(done.stdout)


def run(command, timeout=None):
    """The command's output, or a Failure that holds what it printed."""
    wrong, output = attempt(command, timeout)
    if wrong:
        raise Failure("%s %s\n%s" % (" ".join(command[:3]), wrong, output))
    return output


class Simulator:
    derived, products = ".build/xcode-trial", "Release-iphonesimulator"
    advice, can_lock = "", False

    def __init__(self, listed):
        self.id, self.shut = listed["udid"], listed["state"] == "Shutdown"
        self.destination = ["-destination", "generic/platform=iOS Simulator"]

    def open(self):
        run(["xcrun", "simctl", "bootstatus", self.id, "-b"], timeout=300)

    def install(self, app):
        run(["xcrun", "simctl", "install", self.id, app], timeout=300)

    def launch(self, arguments, timeout):
        return attempt(["xcrun", "simctl", "launch", "--console", "--terminate-running-process", self.id, BUNDLE]
                       + arguments, timeout)

    def close(self):
        if self.shut:
            run(["xcrun", "simctl", "shutdown", self.id], timeout=120)


class Phone:
    derived, products = ".build/xcode-trial-device", "Release-iphoneos"
    advice = "\nUnlock the phone and run this again: a locked phone refuses to open the app."
    can_lock = True

    def __init__(self, listed, team):
        if not team:
            raise Failure("a build for a phone is signed: give the team's identifier, as TEAM=<identifier>")
        self.id = listed["identifier"]
        hardware = listed["properties"]["hardware"]
        for value in (self.id, *(str(hardware.get(key) or "") for key in ("udid", "serialNumber", "ecid"))):
            hidden[value] = "<device>"
        hidden.update({listed["properties"]["state"].get("name") or "": "<phone>", team: "<team>"})
        hidden.pop("", None)
        self.destination = ["-destination", "platform=iOS,id=%s" % hardware["udid"],
                            "-allowProvisioningUpdates", "DEVELOPMENT_TEAM=%s" % team]

    def open(self):
        pass

    def install(self, app):
        run(["xcrun", "devicectl", "device", "install", "app", "--device", self.id, app], timeout=600)

    def launch(self, arguments, timeout):
        return attempt(["xcrun", "devicectl", "device", "process", "launch", "--console", "--terminate-existing",
                        "--device", self.id, BUNDLE] + arguments, timeout)

    def close(self):
        pass


def find(name, team):
    """The one available simulator or paired iPhone called <name>, or with it
    for an identifier."""
    if not name:
        raise Failure("name the device to run on, as DEVICE='iPhone Duo'; a phone also needs TEAM=<identifier>")
    runtimes = json.loads(run(["xcrun", "simctl", "list", "devices", "available", "-j"]))["devices"]
    found = [Simulator(one) for listed in runtimes.values() for one in listed if name in (one["name"], one["udid"])]
    with tempfile.TemporaryDirectory() as folder:
        path = os.path.join(folder, "devices.json")
        run(["xcrun", "devicectl", "list", "devices", "--omit-deprecated-fields-in-json", "--json-output", path])
        with open(path, encoding="utf-8") as handle:
            listed = json.load(handle)["result"]["devices"]
    for one in listed:
        hardware = one["properties"]["hardware"]
        names = (one["properties"]["state"].get("name"), one["identifier"], hardware.get("udid"))
        if hardware.get("reality") == "physical" and hardware.get("platform") == "iOS" and name in names:
            found.append(Phone(one, team))
    if len(found) != 1:
        raise Failure("%d simulators and paired iPhones are called %r, not one; an identifier names one"
                      % (len(found), name))
    return found[0]


def build(device):
    """The built app's path."""
    run(["xcodebuild", "build"] + PROJECT + ["-derivedDataPath", device.derived, "-quiet"] + device.destination)
    return "%s/Build/Products/%s/EngineTrial.app" % (device.derived, device.products)


def records(output):
    """The records in what a launch printed, whole ones only."""
    found = []
    for piece in output.split(PREFIX)[1:]:
        try:
            found.append(json.JSONDecoder().raw_decode(piece)[0])
        except ValueError:
            pass
    return found


def launch(device, arguments, timeout):
    """The records one launch with <arguments> printed, and what went wrong
    with it or None. The app's last record says it ended, and it then exits by
    itself. A launch refused because a phone is locked is tried again until it
    is unlocked, for LOCKED_FOR seconds."""
    deadline = time.monotonic() + LOCKED_FOR
    asked = False
    while True:
        wrong, output = device.launch(arguments, timeout)
        found = records(output)
        if found or not device.can_lock or not re.search(r"\b(un)?locked\b", output, re.I):
            break
        if time.monotonic() > deadline:
            return [], STAYED_LOCKED
        if not asked:
            print("The phone is locked. Unlock it and keep it unlocked: this tries again for %d s." % LOCKED_FOR,
                  flush=True)
            asked = True
        time.sleep(LOCKED_EVERY)
    failed = [record["failed"] for record in found if "failed" in record]
    if failed:
        return found, "the app says: %s" % failed[0]
    if any("ended" in record for record in found):
        return found, None
    reason = "the launch %s" % (wrong or "ended before its last record")
    return found, reason if found else "%s\n%s%s" % (reason, output, device.advice)
