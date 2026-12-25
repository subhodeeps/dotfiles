#!/usr/bin/env python3
"""Health of the laptop battery: compares it with the new battery and keeps a monthly log in battery_health.md.

  python3 ~/dotfiles/performance_analysis/battery_health.py             show the battery now, change nothing
  python3 ~/dotfiles/performance_analysis/battery_health.py log         the same, and write it into battery_health.md
  sudo python3 ~/dotfiles/performance_analysis/battery_health.py date   once: read the day it was made (needs root)
  python3 ~/dotfiles/performance_analysis/battery_health.py install     run "log" by itself every month
  python3 ~/dotfiles/performance_analysis/battery_health.py remove      stop the monthly run
"""
import datetime as dt
import os
import re
import shutil
import statistics
import struct
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPORT = Path(os.environ.get("BATTERY_REPORT", HERE / "battery_health.md"))
SUPPLY = Path(os.environ.get("BATTERY_SUPPLY", "/sys/class/power_supply"))
DMI = Path(os.environ.get("BATTERY_DMI", "/sys/firmware/dmi/tables/DMI"))
UNITS = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "systemd/user"
TODAY = dt.date.fromisoformat(os.environ.get("BATTERY_TODAY", dt.date.today().isoformat()))
WORN = 80  # percent of the first capacity. Below this, a battery usually counts as worn out.
LOADS = ((10, "reading, writing"), (25, "light work"), (70, "simulation"))  # watts of the whole laptop, examples


def battery():
    """The values of the battery now, energy in Wh."""
    found = sorted(SUPPLY.glob("BAT*"))
    if not found:
        sys.exit("No battery found.")

    def read(name, default=""):
        try:
            return (found[0] / name).read_text().strip()
        except OSError:
            return default

    if not read("energy_full"):
        sys.exit("This battery does not report its energy in Wh.")
    b = {
        "model": f"{read('model_name')} ({read('manufacturer')})",
        "full": int(read("energy_full")) / 1e6,
        "new": int(read("energy_full_design")) / 1e6,
        "cycles": int(read("cycle_count", "0") or 0),
        "limit": (read("charge_control_start_threshold"), read("charge_control_end_threshold")),
        "draw": None,
    }
    b["health"] = 100 * b["full"] / b["new"]
    if read("status") == "Discharging":
        watts = []
        for _ in range(int(os.environ.get("BATTERY_SECONDS", 15))):
            watts.append(int(read("power_now", "0")) / 1e6)
            time.sleep(1)
        b["draw"] = statistics.median(watts) or None
    return b


def made_on():
    """The day the battery was made, from the tables of the BIOS (SMBIOS type 22, "Portable Battery")."""
    try:
        data = DMI.read_bytes()
    except PermissionError:
        sys.exit(f"Only root can read this. Run:  sudo python3 {Path(__file__).resolve()} date")
    except OSError as error:
        sys.exit(f"The BIOS tables cannot be read: {error}")
    at = 0
    while at + 4 <= len(data):
        kind, size = data[at], data[at + 1]
        end = data.find(b"\0\0", at + size)
        if size < 4 or end < 0:
            break
        part, texts = data[at : at + size], data[at + size : end].split(b"\0")
        if kind == 22 and size > 0x14:
            text = texts[part[6] - 1].decode(errors="replace").strip() if 0 < part[6] <= len(texts) else ""
            for form in ("%Y/%m/%d", "%m/%d/%Y", "%Y-%m-%d", "%Y%m%d", "%d.%m.%Y"):
                try:
                    return dt.datetime.strptime(text, form).date()
                except ValueError:
                    pass
            packed = struct.unpack_from("<H", part, 0x12)[0]  # year since 1980, month, day in one number
            try:
                return dt.date(1980 + (packed >> 9), packed >> 5 & 15, packed & 31)
            except ValueError:
                pass
        at = end + 2
    sys.exit("The BIOS does not say when the battery was made.")


def block(text, name):
    """The part of the report that this script writes: (before, inside, after)."""
    m = re.search(rf"(.*<!-- {name} -->\n)(.*?)(<!-- /{name} -->.*)", text, re.S)
    if not m:
        sys.exit(f"{REPORT.name} has no part <!-- {name} -->.")
    return m.groups()


def load():
    """(day it was made or None, [(day, Wh, percent, cycles), ...]) from the log in the report."""
    made, rows = None, []
    if REPORT.exists():
        for line in block(REPORT.read_text(), "log")[1].splitlines():
            cell = [c.strip() for c in line.strip().strip("|").split("|")]
            day = re.search(r"\d{4}-\d{2}-\d{2}", cell[0])
            if not day:
                continue
            day = dt.date.fromisoformat(day[0])
            if "made" in cell[0]:
                made = day
            else:
                rows.append((day, float(cell[1].split()[0]), float(cell[2].split()[0]), int(cell[3])))
    return made, rows


def forecast(b, made, rows):
    """(percent lost per year, years until WORN, where the number comes from), or None."""
    if rows and (TODAY - rows[0][0]).days >= 365:
        years, lost, source = (TODAY - rows[0][0]).days / 365.25, rows[0][2] - b["health"], "your own log"
    elif made and made < TODAY:
        years, lost, source = (TODAY - made).days / 365.25, 100 - b["health"], "the time since it was made"
    else:
        return None
    rate = lost / years
    return rate, (b["health"] - WORN) / rate if rate > 0 and b["health"] > WORN else None, source


def verdict(health):
    for limit, text in ((90, "very good"), (WORN, "good, normal wear"), (60, "worn, plan a new one"), (0, "replace it")):
        if health >= limit:
            return text


def table(b, made, rows):
    """The comparison with the new battery, as Markdown."""
    age = f"{(TODAY - made).days / 365.25:.1f} years" if made else "not known yet"
    out = [
        f"**{b['health']:.1f} % of the new battery is left: {verdict(b['health'])}.**",
        "",
        f"| {b['model']} | New ({made or 'date not read yet'}) | Now ({TODAY}) | Change |",
        "| --- | --- | --- | --- |",
        f"| Full charge | {b['new']:.1f} Wh | {b['full']:.1f} Wh | {b['full'] - b['new']:+.1f} Wh |",
        f"| Age | 0 | {age} | |",
        f"| Charge cycles | 0 | {b['cycles']} | +{b['cycles']} |",
    ]
    loads = [(b["draw"], "measured just now, on battery")] if b["draw"] else []
    for watts, what in loads + list(LOADS):
        out.append(f"| Runtime at {watts:.0f} W ({what}) | {b['new'] / watts:.1f} h | {b['full'] / watts:.1f} h |"
                   f" {(b['full'] - b['new']) / watts * 60:+.0f} min |")
    out.append("")
    f = forecast(b, made, rows)
    if f:
        rate, years, source = f
        out.append(f"- Loss: {rate:.1f} % per year, from {source}." if rate > 0 else f"- No loss, from {source}.")
        if years is not None:
            out.append(f"- At this rate it reaches {WORN} % around {TODAY.year + (TODAY.month - 1) / 12 + years:.0f}. "
                       "This is an estimate.")
    else:
        out.append("- Loss per year: not known yet, because it needs the day the battery was made. Read it once with "
                   "`sudo python3 ~/dotfiles/performance_analysis/battery_health.py date`.")
    if all(b["limit"]):
        out.append(f"- Charge limit: charging starts below {b['limit'][0]} % and stops at {b['limit'][1]} %.")
    return "\n".join(out) + "\n"


def write(b, made, rows):
    """Put the comparison and the log into the report. The text around them stays as it is."""
    lines = ["| Date | Full charge | Health | Cycles | Since the check before |", "| --- | --- | --- | --- | --- |",
             f"| {f'{made} (made)' if made else 'made: date not read yet'} | {b['new']:.1f} Wh | 100.0 % | 0 | |"]
    before = None
    for day, full, health, cycles in rows:
        change = f" {health - before:+.1f} %" if before is not None else ""
        lines.append(f"| {day} | {full:.1f} Wh | {health:.1f} % | {cycles} |{change} |")
        before = health
    text = REPORT.read_text()
    for name, new in (("now", table(b, made, rows)), ("log", "\n".join(lines) + "\n")):
        first, _, last = block(text, name)
        text = first + "\n" + new + "\n" + last
    REPORT.write_text(text)


def main():
    what = sys.argv[1] if len(sys.argv) == 2 else "show" if len(sys.argv) == 1 else "help"
    made, rows = load()
    if what == "show":
        print(re.sub(r"\*\*|`", "", table(battery(), made, rows)))
    elif what in ("log", "monthly"):  # "monthly" is for the timer: it also shows a notification
        b = battery()
        old = [r for r in rows if (r[0].year, r[0].month) != (TODAY.year, TODAY.month)]  # one line per month
        write(b, made, old + [(TODAY, b["full"], b["health"], b["cycles"])])
        short = f"{b['health']:.1f} % of the new battery ({b['full']:.1f} of {b['new']:.1f} Wh), {b['cycles']} cycles"
        if old:
            short += f", {b['health'] - old[-1][2]:+.1f} % since {old[-1][0]}"
        print(f"{short}. Written to {REPORT}")
        if what == "monthly" and shutil.which("notify-send"):
            subprocess.run(["notify-send", "-i", "battery", "Monthly battery check", short], check=False)
    elif what == "date":
        made = made_on()
        write(battery(), made, rows)
        print(f"The battery was made on {made}. Written to {REPORT}")
    elif what == "install":
        UNITS.mkdir(parents=True, exist_ok=True)
        (UNITS / "battery-health.service").write_text(
            "[Unit]\nDescription=Monthly check of the battery\n\n[Service]\nType=oneshot\n"
            f'ExecStart=/usr/bin/python3 "{Path(__file__).resolve()}" monthly\n')
        (UNITS / "battery-health.timer").write_text(
            "[Unit]\nDescription=Monthly check of the battery\n\n[Timer]\nOnCalendar=monthly\n"
            "# If the laptop was off on that day, run it at the next start\nPersistent=true\n\n"
            "[Install]\nWantedBy=timers.target\n")
        subprocess.run(["systemctl", "--user", "daemon-reload"], check=True)
        subprocess.run(["systemctl", "--user", "enable", "--now", "battery-health.timer"], check=True)
    elif what == "remove":
        subprocess.run(["systemctl", "--user", "disable", "--now", "battery-health.timer"], check=False)
        for name in ("battery-health.service", "battery-health.timer"):
            (UNITS / name).unlink(missing_ok=True)
        subprocess.run(["systemctl", "--user", "daemon-reload"], check=True)
    else:
        print(__doc__)
        sys.exit(what != "help" and 2)


main()
