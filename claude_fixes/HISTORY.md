# History of fixes

What Claude Code and I repaired on this laptop: the problem, the cause, the fix, how it was checked, and the way back. New entries go to the end.

System: ThinkPad P15 Gen 1, Arch Linux, KDE Plasma 6.8 on Wayland with Krohnkite. **As of 25 December 2026, 12:42.**

| Tool in this folder | What it does |
|---|---|
| [`film.py`](film.py) | Films how a program starts and says when it was drawn |
| [`test-desktop.sh`](test-desktop.sh) | An invisible desktop for tests like that |
| [`reapply.sh`](reapply.sh) | Finds fixes that an update or a new installation has undone, and sets them again |
| [`preload.sh`](preload.sh) | Reads the big programs into memory at login |
| [`speakers/`](speakers/) | The filter for the built-in speakers |
| [`fingerprint-test.py`](fingerprint-test.py) | Counts how often the reader recognises your finger |
| [`window-settings.sh`](window-settings.sh) | Sets everything from "Windows and tiling" below again, for example on a new system |

## Fixes that can get lost

Run `claude_fixes/reapply.sh` after such an update, or on a new system after copying the dotfiles. It only shows what is missing. `reapply.sh fix` sets it again. `arch-maintenance.sh` also runs the check when you leave it.

| Fix | Lost after |
|---|---|
| Mathematica: start without picture, path in VS Code | a new version, because the number is in the paths |
| Mathematica in `.ipynb` | only a new installation. It finds the newest version itself |
| VS Code: theme, shades, `code-window` | a new installation, or an update that changes the menu entry |
| kitty's icon | the same |
| Tiling, virtual desktops, taskbar, window rules | a new installation. An update of Krohnkite can rename its settings |
| VS Code keeps closed windows | a new installation. If an update breaks it, windows close normally |
| Brave and Zotero in the background, PDF viewer and Meslo font in VS Code, recording of the desktops | a new installation |
| Preloading, speakers, caffeine, battery report, micro as default | a new installation |
| Boot menu order, faster login screen, fingerprint service | a new installation: `sudo claude_fixes/reapply.sh system` |

Updates of Arch packages don't touch files in the home folder, in `/etc/systemd/system` or our own boot entries.

## Still open

**After the next restart:**

- [ ] The login screen should come after about 12 s instead of 16.9 s.
- [ ] The NVIDIA card should sleep when it is idle. Then the fans should run less, and programs shouldn't start slower.
- [ ] VS Code, Brave and Zotero should be loaded in the background after the login. Is the first start still slow then?

**While working:**

- [ ] The fingerprint: store the finger again and test it. Try it after a real sleep too.
- [ ] Mathematica's window and the screenshot tool: confirmed in the test desktop only.
- [ ] On 19 and 20 December, the laptop woke up again soon after each sleep, 756 times in all. The log gives no reason. The sleep on 24 December was normal.

**Later:**

- [ ] 28 December: arrange the desktops with the recording in [`workflow/`](../workflow/README.md).
- [ ] After a good week: uninstall optimus-manager, see [`hybrid_graphics/README.md`](../hybrid_graphics/README.md).
- [ ] Clean the fans and vents, then repeat the heat test.
- [ ] `rmlint` is still 2.10.3 from the AUR. `rmlint-git` had 2.11.0. Read the package diff before building it.

**These don't start faster.** For the first two, it no longer matters much, because they are loaded before the click:

- VS Code: 1.4 to 5 s. Now 0.3 s for a window that was closed.
- Zotero: 3.5 to 5 s until the list of papers is there. Now 0.3 s.
- Mathematica opens a notebook after 6.6 s. For about 2 s of that, none of its processes works: they only wait for each other. It is the same with empty settings.
- calibre needs 2.6 s. Its 13 plugins cost 0.3 s of that.

---

## 24 December 2026, evening

### Updates

| What | Result |
|---|---|
| 14 AUR packages | Build recipes and the downloaded packages compared with the installed versions **before** the installation. Nothing malicious found |
| `lib32-imlib2` | Held back: its dependencies needed an older `libarchive`. It is no longer installed |
| Zotero | Changed from the AUR package to Arch's own (`extra`). Library checked before and after |
| Julia | 1.13.3 to 1.13.5 with the same packages |

Rule since then: read the diff of an AUR package first, then install it. `arch-maintenance.sh` shows the files before it builds, and `fetch_pkgbuilds.sh` shows what changed.

### Check of the whole system

The result is [`utils/fix-system.sh`](../utils/fix-system.sh). It lists every change, asks, makes a snapshot, and undoes a step if its check fails. It ran on 25 December at 07:54. It covers:

- Timeshift's weekly snapshots and the cleaning of old package versions
- `zswap` off, because `zram` already compresses the memory
- leftover `.pacnew` files, and packages that nothing needs
- after every kernel update: copy both kernels to the EFI partition and compare the copies
- a recovery shell and keyboard drivers in the start image
- two more entries in the boot menu: the LTS kernel, and GRUB for older snapshots

Old versions of the changed files: `/var/backups/fix-system/<date>`.

### Guides and measurements

| Where | What |
|---|---|
| [`installation_guides/`](../installation_guides/README.md) | How this system was installed, differences from the guide, the NVIDIA crash of January. Compare them with the Arch Wiki from time to time |
| [`performance_analysis/`](../performance_analysis/README.md) | Heat: keep 56 W and 93 °C, start Julia with 6 threads, leave `thinkfan` off. A limit of 41 W would be 14 % slower |
| [`battery_health.md`](../performance_analysis/battery_health.md) | 87.7 % of the new battery is left. A timer repeats the check every month |
| [`hybrid_graphics/`](../hybrid_graphics/README.md) | Intel and NVIDIA together |

### kitty

**Problem:** the window could not be resized with the mouse, and its teal border stayed behind while dragging.
**Cause:** `hide_window_decorations yes` removes the edge for the mouse. And kitty waited before it drew again.
**Fix:** `titlebar-only` and `resize_debounce_time 0 0`. Shortcuts for the splits are in [`kitty/SHORTCUTS.md`](../kitty/SHORTCUTS.md).

### The screen turned off although caffeine was on

**Cause:** caffeine asks KDE's power service to keep the screen on. When that service restarts, the request is lost, and caffeine doesn't notice.
**Fix:** [`utils/keep-caffeine.sh`](../utils/keep-caffeine.sh) runs in the background and renews the request.
**Not tested:** waking up from sleep.

---

## 25 December 2026, night

### VS Code

It now comes from Arch (`code`) instead of the AUR.

| Problem | Fix |
|---|---|
| Prettier did nothing | Set as the formatter for each language. Markdown only on request (Ctrl+Shift+I), because it damages formulas |
| Fonts, line wrapping, terminal | JetBrains Mono as in kitty (since midday Meslo for the text), wrapping on, the same copy and paste keys as in kitty |
| Jupyter kernels often failed | `argv.json` unlocks the functions that the Jupyter and Python extensions need. Every kernel ran a test cell |
| Old Python environments | Replaced by `uv` environments with the same package versions and uv's own Python |
| Mathematica in `.vsnb` | Wolfram's extension. `wolfram.systemPath` in the settings names the version. After an update, `reapply.sh fix` changes it |
| Mathematica in `.ipynb` | Our own kernel: [`vscode/mathematica-kernel/`](../vscode/mathematica-kernel/) |
| Windows look alike | Spacemacs theme and 36 dark shades: [`vscode/window-colors/`](../vscode/window-colors/README.md) |

### VS Code: the text appeared after 5 seconds

**Cause:** a Markdown file was open as a preview when the window was closed. At the next start, the preview has to wait for all the Markdown extensions.
**Fix:** `code-window`, the start command of the application menu, shows the text of the file instead.
**Checked:** 1.7 to 1.8 s instead of 5.2 s, in alternating runs.

---

## 25 December 2026, morning

### Boot menu and shutdown

| Problem | Cause | Fix |
|---|---|---|
| GRUB on top of the boot menu | `fix-system.sh` added the entries without an order | `sort-key` in the entries: Arch, LTS, GRUB |
| Shutdown waited 80 seconds | The fingerprint service hung and ignored the stop signal, also on 4 and 7 December. Why it hangs: see "The fingerprint was refused" | `/etc/systemd/system/fprintd.service.d/stop.conf` with `TimeoutStopSec=5` |

`fix-system.sh` doesn't contain these, so on a new system run `sudo claude_fixes/reapply.sh system` after it. Way back for the second one: delete the folder `fprintd.service.d` and run `sudo systemctl daemon-reload`.

### Windows and tiling

Everything here is in [`window-settings.sh`](window-settings.sh). Each problem was first reproduced in the test desktop.

| Problem | Cause | Fix |
|---|---|---|
| Windows opened and minimised themselves | The add-on "Remember Window Positions" restored the last state, also "minimised" | Add-on off. Krohnkite sets the positions anyway |
| Apps opened on another desktop | The same add-on restored the last desktop | The same |
| A click in the taskbar pulled the window onto the current desktop, where the tiling enlarged it | KDE's setting "bring the window to the current desktop" | `SwitchToOtherDesktop`: the click goes to the desktop of the window. An icon with several windows shows a preview of each (changed at midday) |
| A folder opened behind the screenshot window | Krohnkite keeps tiled windows below all others | `tiledWindowsLayer=1` (normal) |
| Mathematica: black area below the welcome window | Tiling stretches it, but its content has a fixed size | No tiling for Mathematica |
| xpad notes and Steam's small windows were tiled | The same | No tiling for xpad and Steam |
| A message of a Zotero extension took half of the screen | It is a normal window for KWin | Window rule for this message |
| calibre's start picture was stretched | The same | Window rule for this picture |

Meta+F tiles a single window anyway, or takes it out of the tiling.

**Don't reload Krohnkite while it runs.** The old copy stays active with the old settings, and both move the windows. Log out instead.

**Way back:** `~/.config/kwinrc.before-2026-12-25` and `~/.config/kwinrulesrc.before-2026-12-25`.

### Why do all apps take so long to open?

Measured with `film.py`, in seconds from the start command. Small programs are there at once. The big ones have two shared brakes, the disk after a boot and the heat, see below. The rest is their own loading time.

| Program | First picture | Complete | Now |
|---|---|---|---|
| Kate, Dolphin | 0.2 to 0.3 | 0.5 | unchanged |
| VS Code, empty window | 0.7 | 4.0 | **1.4** |
| VS Code, window with files | 0.7 | text and icons 1.6, file list 1.8 | **0.3** after closing, see "VS Code: content at once" |
| calibre | 1.9 | 2.6 | unchanged |
| Zotero | 1.2 | usable 1.7, list of papers 3.5 | **0.3**, see "Brave and Zotero: already loaded" |
| Mathematica, welcome window | 1.9 (start picture) | 4.0 | **3.0** |
| Mathematica, notebook | 1.9 (start picture) | 7.6 | **6.6** |

Ruled out:

- **NVIDIA:** `optimus-manager`, now switched off, told every program to use the NVIDIA card. That cost up to 0.1 s in Kate and Dolphin and nothing measurable in the others.
- **Processor, fonts, desktop services:** fast.

Two shared brakes, found only later:

- **The disk, at the first start after a boot.** The first test hid most of this, because a part of the system was still in memory. The log of 11 boots shows it, in seconds from the click to the first window:

  | Program | Later starts, typical | First start, typical | First start, worst |
  |---|---|---|---|
  | Brave | 0.9 | 2.0 | 5.4 |
  | calibre | 1.8 | 2.1 | 5.4 |
  | Mathematica | 1.9 | 2.2 | 4.6 |
  | Kate | 0.4 | 0.4 | 2.9 |

  **Fix:** [`preload.sh`](preload.sh) reads the files of the big programs into memory at each login, about 7 GB in 6 s. No program keeps running. **Checked** with calibre: 95 % drawn after 2.5 s instead of 3.4 s, and 2.6 instead of 2.7 s in a second run. Not yet checked after a real boot.
- **Heat.** One busy core reaches 90 °C within two seconds, so it runs at 4.2 to 4.7 GHz instead of 5.1. That costs about 10 to 15 %. Only better cooling helps: clean the fans and vents.

Fixes:

- **VS Code loaded an empty window twice.** This was a mistake in our own `window-colors` extension of the night before: it opened the window again to give it a shade. Now `code-window` and Ctrl+Shift+N choose the shade first.
- **Mathematica starts without its picture** (`-nosplash` in `~/.local/share/applications/com.wolfram.Wolfram.15.0.desktop`). After an update to a new version, `reapply.sh fix` makes this file again.
- **Zotero:** no single extension is slow, but eight together cost about 1.6 s. Removing unused ones helps.

### Muffled speakers

**Cause:** nothing is broken. Lenovo corrects these small speakers with Dolby software, which only exists for Windows. Without it, the range around 630 Hz is too strong and the clear range at 4 to 6 kHz too weak.
**Fix:** [`speakers/install.sh`](speakers/install.sh) adds the output "Speakers (clear)". PipeWire applies the same filter there. It was recorded from the Dolby software on this laptop model by users of [linux-thinkpad-speaker-improvements](https://github.com/shuhaowu/linux-thinkpad-speaker-improvements). Headphones get no filter: the output changes by itself when they are plugged in.
**Checked:** the curve was measured on a silent output. How it sounds can only be judged by ear, and real headphones have not been tried.
**First version too quiet:** it had 3 dB less, so that loud music isn't distorted. Now the bass below 120 Hz, which these speakers can't play, is cut first. That leaves room for 5 dB more.
**Other sound:** `speakers/install.sh music_balanced` (more bass), `music_warm`, or `voice`.
**Way back:** choose "Built-in Audio" in the volume menu, or `speakers/install.sh remove`.

### Smaller things

- **micro** opens config files (plain text, INI, TOML, YAML, JSON, systemd). Markdown stays with Kate.
- **kitty's icon** is the winking cat from the macOS dotfiles: [`kitty/kitty.app.png`](../kitty/kitty.app.png)

---

## 25 December 2026, from 9 o'clock on

### The login screen came late

**Seen:** the system was ready 5 s after the start of the kernel, but the login screen only after 18 to 25 s. It was the same in 8 boots, with the kernels 6.18 and 7.3.
**Cause:** the Intel driver looks for an adapter chip (LSPCON) at port D, the connector `DP-3`, and never finds it. Each attempt takes 2 s, and every search for screens repeats it.
**Fix:** `video=DP-3:d` in the boot entry. The driver then leaves this connector alone. The built-in screen is `eDP-1`.
**Checked with real boots:**

| Boot | Failed attempts | Login screen ready after |
|---|---|---|
| before | 10 | 20.5 s |
| after the switch away from optimus-manager | 12 | 25.3 s |
| with `video=DP-3:d` | 1 | **16.3 s** |

**Not checked:** a monitor at the HDMI socket. It should belong to the NVIDIA card, which has an HDMI port of its own (`HDMI-A-3`).

**The second connector, `DP-2`.** 16.3 s was still slow. The log of the X server shows that the driver also waits at `DP-2`, about 1 s each time. This happens about five times during a start: once in the kernel, twice when the X server starts, and about twice for the login window. No socket is behind it either. The NVIDIA card has one HDMI and three DisplayPort outputs (`HDMI-A-3`, `DP-4` to `DP-6`), which fits the HDMI and USB-C sockets of the laptop.
**Fix:** `sudo claude_fixes/reapply.sh system` adds `video=DP-2:d`. Done at 12:17, it counts from the next restart. **Expected:** 4 to 5 s less. **Not checked yet.** This shows the seconds from the start of the kernel to the login window (16.9 before):

```bash
journalctl -b -o short-monotonic -t sddm-greeter-qt6 | grep 'Adding view'
```

**Ollama started at the same moment.** From second 4.5 to 12.3, it looked for graphics cards. That took 3.3 s of processor time and about 0.8 GB from the disk, at every start. The log has no request to it since 22 October. So its automatic start is off now (`sudo systemctl disable ollama`). When it is needed: `sudo systemctl start ollama`. How much this helps the login screen isn't measured.
**If that isn't enough:** the login screen also waits 2.6 s for the Intel driver. It could be loaded earlier, from the initramfs (`MODULES=(i915 ...)`).
**Way back, for both connectors:** `sudo sed -i 's/ video=DP-[23]:d//g' /efi/loader/entries/arch.conf`. The LTS entry doesn't have these options.

### optimus-manager switched off

Done with [`hybrid_graphics/graphics.sh switch`](../hybrid_graphics/README.md) at 09:13. After the restart, all checks are OK: the desktop runs on Intel, `prime-run` on the Quadro, the driver for the NVIDIA card's ports loads, and normal programs are no longer sent to that card. The card still stayed on (about 6.5 W).

### Let the NVIDIA card sleep

**Why:** the card gives off about 6.5 W of heat, also when nothing uses it.
**Done** on 25 December at 09:30 with `hybrid_graphics/graphics.sh sleep`. It counts from the next restart, so its effect is **not checked yet**:

| Change | What it does |
|---|---|
| `/etc/udev/rules.d/80-nvidia-pm.rules` | the system may switch the card off when it is idle |
| `/etc/modprobe.d/nvidia-pm.conf` | the driver does that too (`NVreg_DynamicPowerManagement=0x02`) |
| `nvidia-persistenced` | service switched on |

**Check after the restart:** `hybrid_graphics/graphics.sh check` should say "it is asleep now" after a minute without use.
**Possible price:** the card needs a moment to wake up, so a program that uses it can start later.
**Way back, only for this step:** `sudo rm /etc/udev/rules.d/80-nvidia-pm.rules /etc/modprobe.d/nvidia-pm.conf && sudo systemctl disable nvidia-persistenced`, then restart. `graphics.sh undo` also brings optimus-manager back.
**Corrected on the way:** `undo` had left the service `nvidia-persistenced` on.

### Fans, and VS Code once more

**Fans:** when nothing starts, the processor sleeps 95 % of the time at 53 °C. Program starts drive it to 92 °C within seconds. VS Code alone uses about 14 s of processor time in its first 6 s, 9.5 s of that without any extension. The NVIDIA card adds a steady 6.5 W. **Not done:** clean the fans.

### VS Code: how fast can it start?

Measured with a copy of the real settings, drawn on the Intel card. Seconds from the click:

| | Files and side bar | All extensions active |
|---|---|---|
| one or two windows, as now | 1.4 | 4.0 to 4.3 |
| three windows at once | 1.5 | 5.3 |
| no extensions at all | 1.4 | 2.7 |

Tried one at a time, without a gain worth having: a direct start without the `code` script (0.05 s), hiding the NVIDIA card, leaving out Mermaid, Catppuccin, GitLens, githd and Foam. VS Code's cache of translated code works: without it, loading its code takes 0.69 s instead of 0.34 s.

**So no setting is left that makes a single window start faster.** The rest is VS Code's own code. Others report the same since summer 2026: [issue 334020](https://github.com/microsoft/vscode/issues/334020). What remains: fewer windows at once, or not closing it. The second is what happens now, see "VS Code: content at once".

**Correction:** the times measured between 09:20 and 09:30 (1.2 s for the first picture, and "slower without NVIDIA") were wrong. After the switch from optimus-manager, the test desktop drew on the NVIDIA card, but the real desktop draws on Intel. `test-desktop.sh` now chooses the Intel card itself.

### Slower while a calculation runs

**This does not explain the earlier complaints about VS Code.** They began in the night, long before this calculation. It only explains the slow minutes after about 09:24.

**Seen:** VS Code's content came after 1.5 s in one minute and after 5 s in the next.
**Cause:** a calculation (Julia) was running in a terminal at the same time. The processor was at 92 to 94 °C and slowed down by heat 75 to 93 % of the time, and windows shared it equally with the calculation. This is also why the fans run often.
**Fix:** [`terminal-weight.conf`](terminal-weight.conf) gives programs in a terminal a tenth of the weight of windows. Alone, they still get everything. It counts for terminals opened from now on.
**Checked** with 12 busy threads: VS Code's frame after 1.3 s instead of 1.7 to 2.6 s, its icons after 3.4 s instead of 4.5 to 6.7 s. That is still slower than without a calculation, because of the heat.
**Way back:** delete `~/.config/systemd/user/kitty-.scope.d`, then `systemctl --user daemon-reload`.

### VS Code: the content comes late, also without a calculation

**Partly fixed.** What was on top when VS Code was closed decides how long it takes. A normal text file is the fastest case, and even there the window stays empty for 0.7 to 0.9 s. No setting shortened that.

Without a calculation, in seconds from the click:

| Tab on top | Its content |
|---|---|
| normal text file | 1.6 |
| Jupyter notebook | 2.9, colours 3.1 to 3.4 |
| git comparison | more than 4 |
| rendered Markdown | 5.2 |

The last two wait for the extensions and git. `code-window` now shows the normal text of the file instead of a git comparison too. A notebook can't be replaced like that. About 0.45 s of its time are the extensions.

### Brave: only a part of the window is drawn after a resize

**Not reproduced.** Chrome, which has the same engine, was resized 30 times by the tiling and compared picture by picture. It never got stuck. While the processor was busy, the correct picture came up to 1.65 s late (typically 0.5 s), which looks like a partial window. **Open:** whether it also happens without a calculation.

### VS Code: content at once

1. **The slowest extensions.** Timed one by one in a real project, while the processor was busy: LaTeX Workshop 1.0 s, Julia 0.4 s, GitLens 0.4 s, all others under 0.15 s. [`extensions-off.py`](../vscode/extensions-off.py) switches GitLens off. Julia is needed. LaTeX Workshop is uninstalled, see below.
2. **VS Code is loaded before the first click.** [`ready-window/`](../vscode/ready-window/) starts it at login, hidden. The click only shows the window. **Checked** in the test desktop with a calculation at full load: first picture after 0.1 s, content after 0.3 to 0.5 s. Other windows keep their size and the keyboard. `code FOLDER` in a terminal shows it too.
3. **The window that you close stays loaded.** The second step alone didn't help: the log showed that the click came 1 to 5 seconds after closing, or that only one of several windows was closed. Loading again needed about 10 seconds. So now the window only leaves the screen, and the click brings it back. **Checked** in the test desktop: first picture after 0.1 s, all of it after 0.3 s. Also with unsaved text, several windows, `code FOLDER`, and when VS Code ends.

**An error in the second step:** it should have noticed an update of VS Code by the date of its files. But pacman keeps the date of the build, so it would never have noticed one. Now it looks for a new file.

**Not checked:** a real login and logout. **Costs:** 1 to 1.6 GB of memory. Programs in the terminal of a closed window go on running. **Off for a long simulation:** `code-ready off`. **Way back:** `vscode/ready-window/install.sh remove` and `extensions-off.py undo`.

### LaTeX: build in the terminal, jump in VS Code

The explanation is in [`tex_stuff/`](../tex_stuff/README.md).

**Wanted:** the text on one side, the built PDF beside it, and jumps between both (SyncTeX). The build runs in the terminal.
**Found:** LaTeX Workshop also built the paper by itself on every save. And `latexmk` made no SyncTeX data, so jumping could not work.
**Fix:** `~/.latexmkrc` adds `-synctex=1`. LaTeX Workshop is uninstalled. Our own extension [`simpletex/`](../simpletex/) takes its place, with about 400 lines: it shows the PDF beside the text, reloads it after a build, and jumps in both directions.
**Checked** in the test desktop: PDF beside the text after 0.5 s, line 20 to page 10, Ctrl+click on page 5 back to line 10, new text 0.4 s after a build at the same place, a real paper with 25 pages. **Not checked:** papers with several files.
**Papers built before** need one new build: `latexmk -pdf -g main.tex`. **Way back:** `code --uninstall-extension dotfiles.simpletex`, then install LaTeX Workshop again.

### PDFs in VS Code: white pages

**Seen:** journal articles stayed white in the new viewer. Papers from LaTeX and plots were fine, and only those had been tested.
**Cause:** the articles use printing colours (CMYK). pdf.js loads a colour table for these from inside its worker, and VS Code lets nothing be loaded there.
**Fix:** the page loads these files instead of the worker.

Three more errors came up with that:

- **Search and links:** a function that pdf.js no longer has stopped the viewer at the first page with a link. After that page, search found nothing, and no link worked.
- **Tall plots** were cut off. A single page is now shown whole.
- **Raw text instead of pages,** if a PDF was opened while VS Code was still starting. The viewer now turns such tabs into pages, about 3 s later.

**Checked:** 73 PDFs of a real project and a book with 316 pages. The first and the last page of each match the picture of another program.

### Brave and Zotero: already loaded

[`ready_apps/`](../ready_apps/) loads both at login, hidden, and again after you close them. **Checked** in the test desktop with separate profiles, during a calculation: Zotero shows its papers 0.3 s after the click instead of 5 s, Brave its page after 0.3 s instead of 1.1 s. On the real desktop, both are loaded and hidden. **Before a long simulation:** `app-ready off`. **Way back:** `ready_apps/install.sh remove`.

### Old files deleted

| What | Size |
|---|---|
| `~/.vscode`: 30 extensions of the former VS Code from Microsoft. Their names are in `~/.config/Code/User/old-extensions.txt` | 0.9 GB |
| `~/.config/Code`: its caches, and an old index of the Julia extension | 2.2 GB |
| Flatpak: two packages for NVIDIA drivers that are no longer installed (615.78.08 and 620.73.04) | 2 GB |

**Kept** in `~/.config/Code` (66 MB): the settings, old versions of 76 files, and the chats.
**The space isn't free yet,** because Timeshift's snapshots still hold these files. It keeps 3 weekly snapshots, and 3 from before updates. So this should end by itself after about three weeks.

### The fingerprint was refused

**Seen in the log since 1 December:** the reader works, 7 fingers are stored, and there is no newer firmware. Often the finger wasn't even read:

| What happened | When |
|---|---|
| The lock screen couldn't use the reader: "already claimed" | 66 times, on 3, 4, 17 and 24 December |
| The account was locked for 10 minutes after wrong passwords. Then the lock screen refuses fingers too | 24 December, 21:02 |

**Cause of the first:** the fingerprint service gets stuck when the laptop sleeps while it waits for a finger. Without a sleep, it ended by itself within about a minute, 17 times out of 18, and once a shutdown came first. With a sleep, it never did, 3 times out of 3. One of these lasted from 14 to 25 December. This is also why the shutdown had to wait.
**Fix:** [`fingerprint-sleep.service`](fingerprint-sleep.service) ends the service before each sleep and once more after it. It starts again when a program asks for a finger. `sudo claude_fixes/reapply.sh system` installs it.
**Checked:** the order, with a pretended sleep. **Not checked yet:** a real sleep.
**The finger itself:** [`fingerprint-test.py`](fingerprint-test.py) counts how often it is recognised. On 25 December it was 3 of 10, with clear pictures. So the stored finger is the problem: store it again, and place it a little differently for each touch.
**Way back:** `sudo systemctl disable fingerprint-sleep.service`, then delete the file in `/etc/systemd/system`.

### `sudo` refused the right password

**Cause:** Arch locks an account for 10 minutes after 3 failed logins. Claude had started `backup.sh` in the background several times. There, `sudo` can't ask for a password, and each time counts as a failed login. On 25 December this locked the account at 08:50 and 10:25. At 12:14 it needed only two typing errors more.
**Fix:** `backup.sh` asks for `sudo` only in a terminal. `faillock --user "$USER" --reset` ends a lock at once, without a password.

### Workflow

[`workflow/workflow.py`](../workflow/workflow.py) records which program is used on which desktop, and shows a report. No titles, no contents, only on this computer. New keys: Ctrl+Shift+F1 to F4 send a window to a desktop, like Ctrl+F1 to F4 switch to it. The third desktop was named "Desktop 4" and is now "Desktop 3".

---

## What we learned about finding causes

- **Take pictures.** VS Code's own numbers said that the icons were there after 1.4 s. In the pictures they came later.
- **Test the real situation.** The first tests used an empty window, so they missed the slow Markdown preview.
- **Use the real log.** It has weeks of real starts, and it showed the slow first start that the test had hidden.
- **Test with real files.** The PDF viewer was only tested with LaTeX papers, and most journal articles stayed white.
- **Look at how it is really used.** The preloaded VS Code worked in every test, but each test waited 10 seconds before the click.
- **End your own tests.** A test process that was left over started copies of Zotero for about 15 minutes, and made everything slower.
- **No `sudo` in the background.** Each time counts as a failed login, see above.
- **Look at good results too.** calibre "started" in 0.5 s without plugins, but it was only the setup assistant.
- **Change one thing at a time**, and alternate "before" and "after".
