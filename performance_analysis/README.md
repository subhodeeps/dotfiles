# CPU speed, heat and battery

The goal: 12-hour simulations as fast as this laptop can keep up. ThinkPad P15 Gen 1, Intel i7-10850H.

| File | What it is |
|---|---|
| [`cpu_heat_2026-12-24.md`](cpu_heat_2026-12-24.md) | The measurements |
| [`online_findings.md`](online_findings.md) | What others report about this chip and laptop, with links |
| [`cpu_limits.py`](cpu_limits.py) | Tests power limits and sets them ([result of 24 December](cpu_limits_2026-12-24_2338.txt)) |
| [`thread_test.jl`](thread_test.jl) | Compares thread counts |
| [`battery_health.md`](battery_health.md) | The battery compared with the day it was made, with a monthly log |
| [`battery_health.py`](battery_health.py) | Writes that report |

> [!NOTE]
> Measured on 24 December 2026. Repeat it after cleaning the fans, after a BIOS update and in the hot season.

## The answer in short

1. **Keep the limits in `throttled`: 56 W and 93 °C.** They give the most speed this cooling allows. Without them, this laptop is known to run at 99–100 °C in performance mode.
2. **Start simulations with `julia -t 6` instead of `-t 10`.** The chip has 6 cores. On a large grid, 6 threads were about 40% faster than 10. In a real simulation both were equally fast.
3. **"Slowed by heat" is the price of full speed.** At full load the chip stays at 93 °C and lowers its clock just enough for that. The highest limit without any slowdown is 41 W. It is only 3 °C cooler, but 14% slower.
4. **Clean the fans and vents.** More speed only comes from better cooling. This laptop reaches 93 °C at 45 W, while a reviewer's P15 stayed at 67–82 °C with about the same power.
5. **One hotter core is normal** for this chip family, and it doesn't point to the thermal paste.
6. **Leave `thinkfan` off.** The laptop's own control runs the fan at 4,940 rpm under load, and level 7 cools no better.

## If you want it cooler in light use

One busy thread is enough to reach 93 °C. A top clock of 4.2 GHz keeps it at 87 °C and costs about 4% speed in programs that use one thread:

```bash
sudo python3 ~/dotfiles/performance_analysis/cpu_limits.py apply 56 4.2GHz
sudo python3 ~/dotfiles/performance_analysis/cpu_limits.py apply 56 5.1GHz      # back to the full clock
```

This changes `/etc/throttled.conf` and `/etc/default/cpupower-service.conf`, and keeps a backup next to each. It also shortens the bursts at 72 W to 56 W.

## Repeat the test

On AC power, with nothing heavy running, in a real terminal (it asks for your password). It takes about 15 minutes:

```bash
sudo python3 ~/dotfiles/performance_analysis/cpu_limits.py test
```

It stops if a core reaches 98 °C, and puts all settings back at the end, also after Ctrl+C. The result is saved in this folder. Compare the first line for "All threads" with [the last one](cpu_heat_2026-12-24.md#power-limits): a higher clock means better cooling.

## Settings

| Setting | Now | Advice |
|---|---|---|
| Power limit in `/etc/throttled.conf` | 56 W, short bursts 72 W | keep |
| Temperature limit | 93 °C | keep |
| Fan | controlled by the laptop | keep |
| `thinkfan` | installed, off | keep it off |
| `power-profiles-daemon` | performance | keep |
| `/etc/default/cpupower` | `governor='performance'` | has no effect: the service reads `cpupower-service.conf` now. The performance profile already does the job |
| NVIDIA card | about 6.5 W without work. It may sleep from the next restart on | check it with `hybrid_graphics/graphics.sh check` ([guide](../hybrid_graphics/README.md)). It warms the same case |
| Programs in a terminal | a tenth of the weight of windows, in new terminals | keep. Alone, a simulation still gets everything ([why](../claude_fixes/HISTORY.md)) |
| Undervolting | off | would help most, but is probably locked on this laptop |

## Why the old thinkfan curve doesn't fit

The curve in `/etc/thinkfan.conf` is from October 2025. It isn't in use, because the service is off. Reasons to leave it that way:

* It goes to full speed at 65 °C. A single busy thread reaches 83–93 °C within a second, so the fan would roar at every click.
* It reads two SSD sensors at addresses that no longer exist.
* It reads the NVIDIA card, which would keep the card awake.
* The fan's highest regulated speed, level 7, cools no better than the automatic control.

## Check it during a long run

```bash
s-tui                                                # clock, temperature and fan; needs sudo to show watts
```

With all cores busy, the clock should stay at about 3.6 GHz. If it is clearly lower, clean the fans and vents. The counters below grow during such a run, which is expected with these limits. They show for how many milliseconds each core has been slowed by heat since the last start:

```bash
grep . /sys/devices/system/cpu/cpu[0-5]/thermal_throttle/core_throttle_total_time_ms
```
