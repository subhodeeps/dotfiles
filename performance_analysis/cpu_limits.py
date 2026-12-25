#!/usr/bin/env python3
"""Find out what heat costs this ThinkPad under full load, and set power limits.

    cd ~/dotfiles/performance_analysis
    sudo python3 cpu_limits.py test              about 15 minutes, on AC power, with nothing heavy running
    sudo python3 cpu_limits.py apply 50          50 W limit in /etc/throttled.conf
    sudo python3 cpu_limits.py apply 50 4.4GHz   the same, plus a 4.4 GHz limit on the clock

"test" stops throttled, tries several limits and puts every setting back at the end, also after Ctrl+C.
"apply" keeps a dated backup next to every file it changes.
"""
import glob, os, re, shutil, signal, subprocess, sys, time

ROOT = ""                                   # only changed when this script itself is tested
RAPL = ["/sys/class/powercap/intel-rapl:0", "/sys/class/powercap/intel-rapl-mmio:0"]
FAN = "/proc/acpi/ibm/fan"
THROTTLED = "/etc/throttled.conf"
CPUPOWER = "/etc/default/cpupower-service.conf"
CPU = "/sys/devices/system/cpu/cpu%d/"
HOT_CORE = 2                                # the core that reaches the temperature limit first
MARGIN = 2                                  # stay this many degrees below the temperature limit


def rd(path):
    with open(ROOT + path) as f:
        return f.read().strip()


def wr(path, value):
    with open(ROOT + path, "w") as f:
        f.write(str(value))


def run(*cmd):
    return subprocess.run(cmd, capture_output=True, text=True)


def cpus():
    return range(len(glob.glob(ROOT + "/sys/devices/system/cpu/cpu[0-9]*/cpufreq")))


def core_sensors():
    for h in glob.glob(ROOT + "/sys/class/hwmon/hwmon*"):
        h = h[len(ROOT):]
        if rd(h + "/name") == "coretemp":
            labels = {rd(t[len(ROOT):]): t[len(ROOT):].replace("_label", "_input")
                      for t in glob.glob(ROOT + h + "/temp*_label")}
            return [labels[k] for k in sorted(labels) if k.startswith("Core")]
    sys.exit("No CPU temperature sensor found.")


def rapl():
    return [d for d in RAPL if os.path.exists(ROOT + d + "/constraint_1_power_limit_uw")]


def set_power(watts):
    for d in rapl():
        for i in (0, 1):
            p = f"{d}/constraint_{i}_power_limit_uw"
            if int(rd(p)) != watts * 1_000_000:
                wr(p, watts * 1_000_000)


def set_clock(khz):
    for c in cpus():
        wr(CPU % c + "cpufreq/scaling_max_freq", khz)


def fan_rpm():
    return next(int(l.split()[1]) for l in rd(FAN).splitlines() if l.startswith("speed"))


def trip_temp():
    m = re.search(r"(?ms)^\[AC\].*?^Trip_Temp_C:\s*([\d.]+)", rd(THROTTLED))
    return float(m[1]) if m else 95.0


def load(threads, cpu_list, seconds):
    return subprocess.Popen(["taskset", "-c", cpu_list, "stress-ng", "--cpu", str(threads),
                             "--cpu-method", "matrixprod", "-t", str(seconds), "-q"])


def measure(sensors, seconds, watts=None, level=None, skip=0):
    """Watch the running load; average everything after the first `skip` seconds."""
    throttle = [CPU % c + "thermal_throttle/core_throttle_total_time_ms" for c in range(len(sensors))]
    energy = RAPL[0] + "/energy_uj"
    t0 = time.time(); begun = None; mhz = []; temps = []; last = 0
    while time.time() - t0 < seconds:
        now = time.time()
        if now - last > 5:                  # the firmware may reset both, so set them again
            if watts: set_power(watts)
            if level: wr(FAN, f"level {level}")
            last = now
        t = [int(rd(s)) / 1000 for s in sensors]
        if max(t) >= 98:
            raise RuntimeError("A core reached 98 C, so the test stopped.")
        if now - t0 >= skip:
            if begun is None:
                begun = (now, int(rd(energy)), [int(rd(p)) for p in throttle])
            mhz.append(max(int(rd(CPU % c + "cpufreq/scaling_cur_freq")) for c in cpus()) / 1000)
            temps.append(t)
        time.sleep(0.5)
    dt = time.time() - begun[0]
    used = int(rd(energy)) - begun[1]
    if used < 0:
        used += int(rd(RAPL[0] + "/max_energy_range_uj"))
    hot = [(int(rd(p)) - a) / 10 / dt for p, a in zip(throttle, begun[2])]
    avg = [sum(t[c] for t in temps) / len(temps) for c in range(len(sensors))]
    return dict(mhz=sum(mhz) / len(mhz), watts=used / dt / 1e6, temps=avg, hottest=max(avg),
                peak=max(max(t) for t in temps), throttled=max(hot), rpm=fan_rpm())


def busy_percent():
    a = [int(x) for x in rd("/proc/stat").splitlines()[0].split()[1:9]]; time.sleep(3)
    b = [int(x) for x in rd("/proc/stat").splitlines()[0].split()[1:9]]
    d = [y - x for x, y in zip(a, b)]
    return 100 * (1 - (d[3] + d[4]) / max(1, sum(d)))


def test():
    if rd("/sys/class/power_supply/AC/online") != "1":
        sys.exit("Connect the charger first.")
    if not shutil.which("stress-ng"):
        sys.exit("Install stress-ng first: sudo pacman -S stress-ng")
    if busy_percent() > 15:
        sys.exit("Something else is using the CPU. Close it first, otherwise the numbers are wrong.")
    sensors = core_sensors(); n = len(cpus()); trip = trip_temp(); lines = []

    def say(text):
        print(text, flush=True); lines.append(text)

    old_power = {f"{d}/constraint_{i}_power_limit_uw": rd(f"{d}/constraint_{i}_power_limit_uw")
                 for d in rapl() for i in (0, 1)}
    old_clock = {CPU % c + "cpufreq/scaling_max_freq": rd(CPU % c + "cpufreq/scaling_max_freq") for c in cpus()}
    was_active = run("systemctl", "is-active", "throttled").stdout.strip() == "active"
    top = int(rd(CPU % 0 + "cpufreq/cpuinfo_max_freq")); job = None

    def stop(*_):
        raise KeyboardInterrupt
    for s in (signal.SIGTERM, signal.SIGHUP):
        signal.signal(s, stop)

    row = lambda name, r: say(f"{name:<34} {r['mhz']:5.0f} MHz  {r['watts']:5.1f} W  hottest core {r['hottest']:3.0f} C  "
                              f"slowed by heat {r['throttled']:3.0f}%  fan {r['rpm']} rpm  cores " + "/".join("%.0f" % t for t in r["temps"]))
    try:
        run("systemctl", "stop", "throttled")
        say(f"{time.strftime('%Y-%m-%d %H:%M')}  temperature limit {trip:.0f} C")
        say(f"\n1. One busy thread on core {HOT_CORE}: does a lower top clock keep it cool?")
        for ghz in (top / 1e6, 4.6, 4.4, 4.2):
            set_clock(int(ghz * 1e6))
            job = load(1, str(HOT_CORE), 9); row(f"   up to {ghz:.1f} GHz", measure(sensors, 8, skip=3)); job.wait()
            t0 = time.time()
            while int(rd(sensors[HOT_CORE])) > 52000 and time.time() - t0 < 20:
                time.sleep(1)
        set_clock(top)

        say("\n2. All threads: does fan level 7 cool better than automatic?")
        job = load(n, f"0-{n - 1}", 1500); old = max(int(v) for k, v in old_power.items() if "constraint_0" in k) // 1_000_000
        auto = measure(sensors, 240, watts=old, skip=180); row(f"   {old} W, fan automatic", auto)
        wr(FAN, "watchdog 120")
        seven = measure(sensors, 120, watts=old, level=7, skip=70); row(f"   {old} W, fan level 7", seven)
        level = 7 if seven["watts"] > auto["watts"] * 1.02 or seven["hottest"] < auto["hottest"] - 1.5 else None
        if level is None:
            wr(FAN, "level auto")

        say(f"\n3. All threads, fan {'level 7' if level else 'automatic'}: the highest limit without heat throttling")
        best = None; w = min(old, int(max(auto["watts"], seven["watts"])) + 1)
        while w >= 36:
            r = measure(sensors, 100, watts=w, level=level, skip=60); row(f"   {w} W", r)
            if r["throttled"] < 1 and r["hottest"] <= trip - MARGIN:
                best = (w, r); break
            w -= 2
        if best:
            w, r = best
            loss = 100 * (1 - r["mhz"] / auto["mhz"])
            say(f"\nHighest limit without any slowdown by heat: {w} W, at {r['mhz']:.0f} MHz.")
            say(f"With the {old} W limit, heat holds the hottest core at {auto['hottest']:.0f} C and the clock at {auto['mhz']:.0f} MHz.")
            if loss > 2:
                say(f"So {w} W is cooler, but {loss:.0f}% slower. For the highest speed, change nothing.")
                say(f"For a cooler laptop: sudo python3 {os.path.abspath(__file__)} apply {w}")
            else:
                say(f"Both are equally fast, so use the cooler one: sudo python3 {os.path.abspath(__file__)} apply {w}")
            if level:
                say("This needs the fan at level 7 during the run.")
        else:
            say("\nEven 36 W was slowed by heat. Clean the fans and vents, then test again.")
    except KeyboardInterrupt:
        say("\nStopped early.")
    except (RuntimeError, OSError) as e:
        say(f"\nStopped: {e}")
    finally:
        if job and job.poll() is None:
            job.terminate(); job.wait()
        failed = []
        for p, v in [(FAN, "level auto"), (FAN, "watchdog 0"), *old_power.items(), *old_clock.items()]:
            try:
                wr(p, v)
            except OSError as e:            # keep going, so that one failure doesn't leave the rest changed
                failed.append(f"{p}: {e.strerror}")
        if was_active:
            run("systemctl", "start", "throttled")
        print("\n".join(["Could not be put back, please restart the laptop:", *failed]) if failed
              else "All settings are back to what they were.")
        out = os.path.join(os.path.dirname(os.path.abspath(__file__)), time.strftime("cpu_limits_%Y-%m-%d_%H%M.txt"))
        with open(out, "w") as f:
            f.write("\n".join(lines) + "\n")
        if "SUDO_UID" in os.environ:
            os.chown(out, int(os.environ["SUDO_UID"]), int(os.environ["SUDO_GID"]))
        print("Saved:", out)


def change(path, edit):
    with open(ROOT + path) as f:
        text = f.read()
    new = edit(text)
    if new == text:
        print(f"{path}: already set"); return
    backup = path + time.strftime(".bak-%Y%m%d-%H%M%S")
    shutil.copy2(ROOT + path, ROOT + backup); wr(path, new)
    print(f"{path}: changed (backup: {backup})")


def with_power(text, watts):
    out = []; section = None; found = 0
    for line in text.splitlines():
        m = re.match(r"\s*\[(.+?)\]", line)
        if m:
            section = m[1]
        if section == "AC" and re.match(r"PL[12]_Tdp_W\s*:", line):
            line = f"{line.split(':')[0].rstrip()}: {watts}"; found += 1
        out.append(line)
    if found != 2:
        sys.exit(f"{THROTTLED}: expected PL1_Tdp_W and PL2_Tdp_W once each under [AC], found {found}. Nothing changed.")
    return "\n".join(out) + "\n"


def with_clock(text, ghz):
    line = f'MAX_FREQ="{ghz}"'
    new, n = re.subn(r'(?m)^#?\s*MAX_FREQ=.*$', line, text, count=1)
    return new if n else text + line + "\n"


def apply(args):
    if not re.fullmatch(r"\d\d", args[0]) or not 30 <= int(args[0]) <= 75:
        sys.exit("Give the power in watts, from 30 to 75.")
    if len(args) > 1 and not re.fullmatch(r"[2-5]\.\dGHz", args[1]):
        sys.exit("Give the clock like this: 4.4GHz")
    change(THROTTLED, lambda t: with_power(t, int(args[0])))
    run("systemctl", "restart", "throttled")
    if len(args) > 1:
        change(CPUPOWER, lambda t: with_clock(t, args[1]))
        run("systemctl", "restart", "cpupower")
    time.sleep(6)
    print("Now active: power limits", "/".join(str(int(rd(f"{RAPL[0]}/constraint_{i}_power_limit_uw")) // 1_000_000) for i in (0, 1)),
          "W, top clock", int(rd(CPU % 0 + "cpufreq/scaling_max_freq")) / 1e6, "GHz")


if __name__ == "__main__":
    a = sys.argv[1:]
    if not (a == ["test"] or (a[:1] == ["apply"] and len(a) in (2, 3))):
        sys.exit(__doc__)
    if os.geteuid() != 0:
        sys.exit("This needs sudo, because it changes power limits.")
    test() if a[0] == "test" else apply(a[1:])
