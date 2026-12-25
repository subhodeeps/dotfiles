#!/usr/bin/env python3
"""Films how a program starts, and says when it was drawn.

    ./test-desktop.sh start
    ./test-desktop.sh run ./film.py 5 kate
    ./test-desktop.sh stop

The first argument is the length in seconds, the rest is the command. It takes about 12 pictures per second of the
invisible desktop and compares them with the last one. The film strip is saved in ~/.cache/film/. Needs python-numpy,
python-pillow and python-dbus. Use a copy of the program's settings if it must not change your real ones.

Measure from outside like this, not inside the program: VS Code reported its icons long before they could be seen.
Repeat each run, and alternate "before" and "after".
"""
import os, signal, subprocess, sys, time

import dbus
import numpy as np
from PIL import Image, ImageDraw

if len(sys.argv) < 3:
    sys.exit(__doc__)
seconds, command = float(sys.argv[1]), sys.argv[2:]
kwin = dbus.SessionBus().get_object("org.kde.KWin", "/org/kde/KWin/ScreenShot2")
kwin = dbus.Interface(kwin, "org.kde.KWin.ScreenShot2")

def picture():
    """The desktop in half size, as rows x columns x 3."""
    read, write = os.pipe()
    info = kwin.CaptureWorkspace({"include-cursor": False}, dbus.types.UnixFd(write))
    os.close(write)
    with os.fdopen(read, "rb") as pipe:
        data = pipe.read(int(info["stride"]) * int(info["height"]))
    return np.frombuffer(data, np.uint8).reshape(int(info["height"]), -1, 4)[::2, ::2, :3].astype(np.int16)

def same(a, b):
    return np.abs(a - b).max(-1) < 14

before, times, film = picture(), [], []
start = time.time()
program = subprocess.Popen(command, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
while time.time() - start < seconds:
    began = time.time()
    film.append(picture())
    times.append((began + time.time()) / 2 - start)
    time.sleep(max(0, 0.08 - (time.time() - began)))
os.killpg(program.pid, signal.SIGTERM)

window = ~same(before, film[-1]) # the part of the desktop that the program covers at the end
if not window.any():
    sys.exit("The program didn't show anything.")
done = [(same(frame, film[-1]) & window).sum() / window.sum() for frame in film]
changed = [1.0] + [1 - same(a, b).mean() for a, b in zip(film, film[1:])]

def since(share):
    return next(t for i, t in enumerate(times) if min(done[i:]) >= share)

first = next(t for t, frame in zip(times, film) if (~same(before, frame)).mean() > 0.005)
print(f"first picture {first:.1f} s | 80 % drawn {since(0.8):.1f} s | 95 % {since(0.95):.1f} s | 99 % {since(0.99):.1f} s")

keep = [i for i in range(1, len(film)) if changed[i] > 0.002][:14] + [len(film) - 1]
strip = Image.new("RGB", (3 * 644, (len(keep) + 2) // 3 * 380), "white")
for place, i in enumerate(keep):
    x, y = place % 3 * 644, place // 3 * 380
    strip.paste(Image.fromarray(film[i].astype(np.uint8)).resize((640, 360)), (x, y + 16))
    ImageDraw.Draw(strip).text((x + 4, y + 2), f"{times[i]:.2f} s", fill="black")
folder = os.path.expanduser("~/.cache/film")
os.makedirs(folder, exist_ok=True)
strip.save(f"{folder}/{os.path.basename(command[0])}.png")
print(f"film strip: {folder}/{os.path.basename(command[0])}.png")
