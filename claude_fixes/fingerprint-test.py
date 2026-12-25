#!/usr/bin/python3 -I
# How well does the reader recognise your finger? This test changes nothing.
#
#     fingerprint-test.py [NUMBER]     10 touches, if you give no number
#
# It compares with all stored fingers, like the lock screen. The details go to ~/.local/state/fingerprint-test.log.
import itertools, os, signal, sys, time
from gi.repository import Gio, GLib, GLibUnix

NAME = "net.reactivated.Fprint"
number = int(sys.argv[1]) if len(sys.argv) > 1 else 10
state = os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state")
os.makedirs(state, exist_ok=True)
log = open(os.path.join(state, "fingerprint-test.log"), "a", buffering=1)
loop = GLib.MainLoop()
events, start, lifting, ended = [], 0.0, False, False


def note(what):
    events.append((time.monotonic() - start, what))


def on_signal(_proxy, _sender, name, values):
    if name == "VerifyStatus":
        result, done = values.unpack()
        note(result.removeprefix("verify-"))
        if done:
            loop.quit()


def on_change(_proxy, changed, _gone):
    present = changed.unpack().get("finger-present")
    if present is not None:
        note("finger on" if present else "finger off")
        if lifting and not present:
            loop.quit()


def on_stop():
    global ended
    ended = True
    loop.quit()
    return True


def wait(seconds):
    timer = GLib.timeout_add(int(seconds * 1000), loop.quit)
    loop.run()
    if GLib.MainContext.default().find_source_by_id(timer):
        GLib.source_remove(timer)


def call(method, *text):
    device.call_sync(method, GLib.Variant("(s)", text) if text else None, Gio.DBusCallFlags.NONE, 10000, None)


def short(list_of_events):  # the same thing many times becomes one entry
    parts = []
    for what, group in itertools.groupby(list_of_events, key=lambda event: event[1]):
        times = [moment for moment, _ in group]
        parts.append(f"{times[0]:.1f} s {what}" + (f" x{len(times)} until {times[-1]:.1f} s" if len(times) > 1 else ""))
    return ", ".join(parts)


bus = Gio.bus_get_sync(Gio.BusType.SYSTEM)
try:
    manager = Gio.DBusProxy.new_sync(bus, 0, None, NAME, "/net/reactivated/Fprint/Manager", NAME + ".Manager")
    path = manager.call_sync("GetDefaultDevice", None, 0, 10000, None).unpack()[0]
    device = Gio.DBusProxy.new_sync(bus, 0, None, NAME, path, NAME + ".Device")
    call("Claim", "")
except GLib.Error as error:
    sys.exit("The reader can't be used now: " + error.message.split(": ", 1)[-1])
device.connect("g-signal", on_signal)
device.connect("g-properties-changed", on_change)
GLibUnix.signal_add(GLib.PRIORITY_DEFAULT, signal.SIGINT, on_stop)

print("Use the finger that you use on the lock screen. Touch the reader at each \"touch now\", then lift the finger.\n")
log.write(time.strftime("%F %T") + "\n")
good = refused = unclear = other = 0
for i in range(1, number + 1):
    print(f"{i:3}  touch now ... ", end="", flush=True)
    events.clear()
    start = time.monotonic()
    call("VerifyStart", "any")
    wait(20)
    if ended:
        print("ended")
        break
    results = [what for _, what in events if not what.startswith("finger o")]
    last = results[-1] if results else "no touch"
    bad = results[:-1] if last in ("match", "no-match") else results
    unclear += len(bad)
    good += last == "match"
    refused += last == "no-match"
    other += last not in ("match", "no-match")
    text = {"match": "recognised", "no-match": "NOT recognised"}.get(last, last)
    print(text + (f", after {len(bad)} unclear readings ({', '.join(sorted(set(bad)))})" if bad else ""))
    present = device.get_cached_property("finger-present")
    if present is not None and present.unpack():
        lifting = True
        wait(2)
        lifting = False
    log.write(f"{i:3}  {text}: {short(events)}\n")
    call("VerifyStop")
    time.sleep(0.8)
call("Release")

done = good + refused + other
summary = f"recognised {good} of {done}, not recognised {refused}, unclear readings {unclear}, no result {other}"
log.write("     " + summary + "\n")
print("\nResult: " + summary)
if done and good >= 0.9 * done:
    print("The reader recognises this finger well.")
elif done and unclear > 3 * done:
    print("The reader gets no clear picture. Wipe it with a soft, dry cloth, dry your finger, and test again.")
elif done:
    print("Store this finger again: System Settings > Users > Configure Fingerprint Authentication.")
