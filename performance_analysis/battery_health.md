# Battery health

How much of the new battery is left, how fast it ages, and how long it will probably last. The two tables come from
[`battery_health.py`](battery_health.py). The first compares the battery now with the new one, the second keeps one line
per month.

> [!IMPORTANT]
> **Run this check every month.** A timer does it by itself on the first day of the month, or at the next start if the
> laptop was off. If the last date in the [log](#log) is older than two months, the timer doesn't work.

<!-- now -->

**87.7 % of the new battery is left: good, normal wear.**

| 5B10W13958 (LGC) | New (2021-08-03) | Now (2026-12-25) | Change |
| --- | --- | --- | --- |
| Full charge | 94.0 Wh | 82.5 Wh | -11.5 Wh |
| Age | 0 | 5.4 years | |
| Charge cycles | 0 | 76 | +76 |
| Runtime at 10 W (reading, writing) | 9.4 h | 8.2 h | -69 min |
| Runtime at 25 W (light work) | 3.8 h | 3.3 h | -28 min |
| Runtime at 70 W (simulation) | 1.3 h | 1.2 h | -10 min |

- Loss: 2.3 % per year, from the time since it was made.
- At this rate it reaches 80 % around 2030. This is an estimate.
- Charge limit: charging starts below 75 % and stops at 85 %.

<!-- /now -->

"New" is the capacity the maker gives for this battery. "Now" is the estimate of the chip in the battery. It can jump a
little from month to month, so only the trend over several months counts. The runtimes are calculated from the capacity.
For a measured one, unplug the laptop, wait a minute and run the script: it measures the power for 15 seconds.

## What makes it age

- **Few charge cycles so far.** At full discharges, a lithium-ion battery lasts about 300 cycles until 70 % capacity, and
  far more with small ones ([Battery University][bu], table 2). So here, age, heat and a high charge matter more.
- **A high charge.** After one year of storage at 25 °C, 96 % of the capacity is left at 40 % charge, but only 80 % at
  full charge ([Battery University][bu], table 3).
- **Heat.** At 40 °C, the same table gives 85 % and 65 %. Long simulations warm the whole laptop. Linux doesn't show the
  temperature of this battery, so its share isn't measured.

## What helps

- **Keep the charge limit.** It is on already and is the most useful setting for a laptop that is mostly plugged in.
  Battery University suggests about 80 %. In KDE: open System Settings and search for `charge limit`.
- **For a trip,** set the limit to 100 % the evening before, and back afterwards.
- **During long simulations,** keep the laptop plugged in and the vents free ([heat notes](README.md)).

## Commands

| What | Command |
| --- | --- |
| Look now, change nothing | `python3 ~/dotfiles/performance_analysis/battery_health.py` |
| Check and add to the log | `python3 ~/dotfiles/performance_analysis/battery_health.py log` |
| Read the day it was made (once) | `sudo python3 ~/dotfiles/performance_analysis/battery_health.py date` |
| When does the timer run next? | `systemctl --user list-timers battery-health.timer` |
| Start the monthly timer | `python3 ~/dotfiles/performance_analysis/battery_health.py install` |
| Stop the monthly timer | `python3 ~/dotfiles/performance_analysis/battery_health.py remove` |

After a change of the battery, delete the lines in the log and read the day again.

## Log

<!-- log -->

| Date | Full charge | Health | Cycles | Since the check before |
| --- | --- | --- | --- | --- |
| 2021-08-03 (made) | 94.0 Wh | 100.0 % | 0 | |
| 2026-12-25 | 82.5 Wh | 87.7 % | 76 | |

<!-- /log -->

[bu]: https://batteryuniversity.com/article/bu-808-how-to-prolong-lithium-based-batteries
