# What others report about this CPU and laptop

Looked up on 24 December 2026, to find out whether one hot core and 99–100 °C are normal for a ThinkPad P15 Gen 1 with an i7-10850H.

**In short**

* Uneven cores are **normal for this chip family**. Two owners of the closely related i7-10750H report the same pattern, with differences of the same size as here.
* 99–100 °C is **how this laptop behaves in performance mode** without your limits. Lenovo allows 75 W for long loads, while the chip is rated for 45 W.
* A reviewer replaced the thermal paste on the same model. It helped only "ever so slightly".
* **Not found:** any source that shows where core 2 sits on the chip. That its position makes it hotter is plausible, but not proven.

## One core hotter than the others

| Source | What it says | Read |
|---|---|---|
| [Intel Community: i7-10750H uneven core temperatures](https://community.intel.com/t5/Processors/i7-10750H-uneven-core-temperatures/m-p/1204043) | At full load and about 4.0 GHz, cores 0, 2 and 4 run at 97–99 °C, cores 1, 3 and 5 at 82–85 °C | the owner's post; Intel's answer wasn't in the text I got |
| [Dell Community: Alienware m17 R3 uneven core temperatures](https://www.dell.com/community/en/conversations/alienware/m17-r3-uneven-core-temperatures/647f8b8ef4ccf8a8deba74e8) | Same chip, about 3.9 GHz: up to 17 °C between cores. Counted from 1, cores 1 and 3 reach 97–99 °C, core 5 94–98 °C, cores 2, 4 and 6 82–85 °C | page; new paste was suggested, but nobody reported trying it |
| [Tom's Hardware: Intel temperature guide](https://forums.tomshardware.com/threads/intel-cpu-temperature-guide.1488337/) | Inner cores usually run warmer, because the outer ones surround them | search summary only |

**Compared with this laptop:** cores 0 and 2 are the hottest here too, and core 1 is the coolest. The i7-10850H and the i7-10750H are both 6-core chips of the same generation. The gap at full load is 17 °C (core 2 at 93 °C, core 1 at 76 °C), the same as in the Dell report.

## The laptop: ThinkPad P15 Gen 1

| Source | What it says | Read |
|---|---|---|
| [Notebookcheck review](https://www.notebookcheck.net/Lenovo-ThinkPad-P15-Gen-1-laptop-review-Mobile-workstation-with-a-weak-spot-in-the-keyboard.526237.0.html) (i7-10750H) | Lenovo's limits: 75 W sustained, 130 W for short bursts. In an hour of CPU and graphics load together: 65 W for the CPU plus 50 W for the graphics, without throttling | page, partly as a summary |
| [LenardGunda benchmarks](https://www.lenardgunda.com/thinkpad-p15-gen-1-benchmarks/) (i7-10875H, 8 cores) | see below | page |

LenardGunda's full-load results in the three power modes:

| Mode | Power | Temperature | Clock | Slowed by heat |
|---|---|---|---|---|
| Balanced | 42–54 W | 67–82 °C | 3.05–3.2 GHz | no |
| Performance | 89–100 W | 93–100 °C, "stable around 99C" | 3.95–4.05 GHz | yes |
| Ultra Performance | 95–100 W | 100 °C | | |

* New thermal paste "improved these values ever so slightly".
* Undervolting is "no longer an option with Intel CPUs".

> [!NOTE]
> **Those laptops got rid of more heat than this one.** They handled 65–100 W. This one is limited to 56 W and still reaches 93 °C. Part of the gap has harmless reasons: an 8-core chip spreads the heat over a larger area, and the reviewer let it reach 100 °C instead of 93 °C. Dust in the fans would look the same.
>
> **Measured since then:** [45 W at 93 °C](cpu_heat_2026-12-24.md#power-limits). In balanced mode, LenardGunda's laptop stayed at 67–82 °C with 42–54 W. So clean the fans and vents first.

## Top speed: 5.1 GHz, not 5.3

| Source | What it says |
|---|---|
| [Notebookcheck: i7-10850H](https://www.notebookcheck.net/Intel-Core-i7-10850H-Processor-Benchmarks-and-Specs.459130.0.html) | One core up to 4.9 GHz, or 5.1 GHz with Thermal Velocity Boost. All six cores up to 4.4 GHz. Rated power 45 W |
| [Intel: i7-10850H](https://www.intel.com/content/www/us/en/products/sku/201897/intel-core-i710850h-processor-12m-cache-up-to-5-10-ghz/specifications.html) | Up to 5.10 GHz |

* Thermal Velocity Boost only works while the chip is cool. A search summary names 65 °C; the page I read doesn't state the number.
* 5.3 GHz belongs to the i9-10980HK, not to this chip.
* Measured here: 4.8–4.9 GHz with one busy core. That is normal.

## Lowering the voltage

[`throttled`](https://github.com/erpalma/throttled) says undervolting is "disabled by firmware or microcode on many newer Intel systems. `throttled` cannot bypass a locked voltage interface". It also warns that `thermald` can conflict with it.

Together with LenardGunda's remark, it is probably locked on this laptop. Not tested here.

## Fan control

[Linux kernel: ThinkPad ACPI driver](https://docs.kernel.org/admin-guide/laptops/thinkpad-acpi.html)

* Level `7` is the highest regulated speed. `full-speed` runs the fan without regulation, "which might exceed hardware limits, so use this level with caution".
* Level `auto` leaves the choice to the laptop. This is what is in use now.
* This driver can't control a second fan separately; it follows the main one.
* A watchdog can hand the fan back to the laptop after at most 120 seconds. `cpu_limits.py` uses it.

## Not usable

An Acer forum thread about the same chip refused access (error 403), so nothing from it is included.
