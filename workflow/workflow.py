#!/usr/bin/env python3
"""Shows how you work: which programs on which desktop, and how you switch between them.

    workflow.py [DAYS]     report of the last days (default 7)
    workflow.py install    record from now on
    workflow.py remove     stop recording

The recording stays on this computer, in the system journal: program, desktop, time. No titles and no contents.
"""
import collections, datetime, os, shutil, subprocess, sys

here = os.path.dirname(os.path.realpath(__file__))
NAME = "workflow-log"
target = os.path.expanduser(f"~/.local/share/kwin/scripts/{NAME}")
kwin = ["busctl", "--user", "call", "org.kde.KWin"]
run = lambda *a: subprocess.run(a, capture_output=True, text=True).stdout

def switch(on):
    run("kwriteconfig6", "--file", "kwinrc", "--group", "Plugins", "--key", NAME + "Enabled", "true" if on else "false")
    run(*kwin, "/Scripting", "org.kde.kwin.Scripting", "unloadScript", "s", NAME)
    shutil.rmtree(target, ignore_errors=True)
    if on:
        shutil.copytree(f"{here}/{NAME}", target)
        number = run(*kwin, "/Scripting", "org.kde.kwin.Scripting", "loadScript", "ss", target + "/contents/code/main.js", NAME).split()[1]
        run(*kwin, f"/Scripting/Script{number}", "org.kde.kwin.Script", "run")
    print("Recording." if on else "Stopped. The old lines disappear with the journal.")

def report(days):
    out = run("journalctl", "--user", "-q", "--no-pager", "-o", "short-unix", "-g", "WORKLOG", "-S", f"-{days}d")
    events = []
    for line in out.splitlines():
        words = line[line.index("WORKLOG"):].split()
        events.append((float(line.split()[0]), *(words[1:] + [""] * 5)[:4]))
    if len(events) < 2:
        sys.exit("Nothing recorded yet.")
    time_on, uses, switches, moves, pairs, minimized = (collections.Counter() for _ in range(6))
    program, desk, before = None, None, None
    for (t, what, name, number, more), after in zip(events, events[1:] + [events[-1]]):
        if what in ("focus", "desktop"):
            program, desk = name, number
        if what == "focus" and name != before:
            if before:
                pairs[" <-> ".join(sorted((before, name)))] += 1
            before = name
        if program:
            time_on[program, desk] += min(after[0] - t, 600) # longer without a change: you were probably away
        if what == "desktop": switches[more] += 1
        if what == "move": moves[name + " " + more] += 1
        if what == "minimize": minimized[name] += 1
    total = sum(time_on.values())
    first = datetime.datetime.fromtimestamp(events[0][0])
    print(f"Since {first:%d %b %H:%M}: {total / 3600:.1f} hours, {len(events)} changes\n\nTime by program and desktop")
    for (name, number), seconds in time_on.most_common(14):
        print(f"  {seconds / 60:6.0f} min  {100 * seconds / total:3.0f} %  desktop {number}  {name}")
    for title, data in (("You switch between these programs", pairs), ("Between these desktops", switches),
                        ("Windows you moved to another desktop", moves), ("Windows you minimised", minimized)):
        print("\n" + title)
        for name, count in data.most_common(8): print(f"  {count:6}  {name}")

arg = sys.argv[1] if len(sys.argv) > 1 else "7"
if arg in ("install", "remove"): switch(arg == "install")
elif arg.isdigit(): report(int(arg))
else: sys.exit(__doc__)
