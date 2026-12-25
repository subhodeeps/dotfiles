# Using Intel and NVIDIA together

This laptop has two graphics cards: Intel, inside the processor, and an NVIDIA Quadro RTX 3000. **Intel draws the desktop. The NVIDIA card only runs the programs you send to it.** That saves heat and battery, and it is the way NVIDIA itself describes for such laptops (PRIME render offload).

> [!IMPORTANT]
> **Check this guide every 3 months** against the Arch Wiki pages on [PRIME](https://wiki.archlinux.org/title/PRIME) and [NVIDIA](https://wiki.archlinux.org/title/NVIDIA). Written on 2026-12-25 from checks on this laptop and NVIDIA's manual for driver 620.85. **Next check: 2027-03-24.** [How to audit it](../installation_guides/README.md#auditing-these-guides).

## Every day

| You want to | Do this |
|---|---|
| run a program on the NVIDIA card | `prime-run <program>` |
| play a Steam game on it | launch options of the game: `prime-run %command%` |
| use CUDA in Julia or PyTorch | nothing special, they find the card themselves |
| see what the card is doing | `nvidia-smi` or `nvtop` |
| check everything at once | `~/dotfiles/hybrid_graphics/graphics.sh check` |

**Reboot after every NVIDIA or kernel update** before you use the card. Until then the old driver is still loaded, and new NVIDIA programs can fail.

## State on 25 December 2026

This is what `graphics.sh check` finds, with the kernel 7.3.10 and the driver 620.85.02:

| Part | State |
|---|---|
| Desktop | works, on Intel |
| `prime-run` | works, on the Quadro |
| Driver for the NVIDIA card's ports (`nvidia_drm`) | loaded |
| Normal programs | choose their card themselves, so Intel |
| optimus-manager | off. The package is still installed |
| NVIDIA card without work | still on, about 6.5 W. It may sleep from the next restart on |

**How it was before:** optimus-manager's service was off, but four of its files still acted. They kept the driver from loading, told every program to use the NVIDIA card, and ran scripts on the login screen:

| File | What it did |
|---|---|
| `/usr/lib/modprobe.d/optimus-manager.conf` | kept the NVIDIA drivers from loading at the start |
| `/etc/profile.d/optimus-manager.sh` | set the variables of `prime-run` for every program |
| `/etc/sddm.conf.d/20-optimus-manager.conf` | ran its scripts on the login screen |
| `/etc/X11/xorg.conf.d/10-optimus-manager.conf` | old settings for X11 |

It is also the likely cause of [the crash of 12 January 2026](../installation_guides/nvidia_crash_2026-01-12.md). The update to Python 3.15 will break the package again, so finish step 6 before that.

## Leave optimus-manager

> [!WARNING]
> Steps 1 to 4 were done on this laptop on 25 December 2026 and worked. Step 5 is done, but its restart hasn't happened yet. **Step 6 hasn't been tried.** Go one step at a time, and open [the way back](#if-the-desktop-doesnt-come-back) on your phone first.

1. **Prepare.** Run `sudo bash ~/dotfiles/utils/fix-system.sh`, then reboot. It makes a snapshot and adds the LTS kernel and GRUB to the boot menu, so that you have more than one way to start.

2. **Try it for one session.** Save your work, then load the missing driver by hand. A restart undoes it:

   ```bash
   sudo modprobe nvidia_drm
   prime-run glxinfo -B | grep renderer               # NVIDIA Quadro RTX 3000
   ```

3. **Switch.** This moves the three files in `/etc` to `/var/lib/optimus-manager-off` and hides the fourth. The package stays installed.

   ```bash
   sudo ~/dotfiles/hybrid_graphics/graphics.sh switch
   sudo reboot
   ```

4. **Check.** Every line should say `OK`. Only "Card asleep when idle" still shows `--`. Then use the laptop for a few days, with Steam, the lock screen, sleep and an external monitor.

   ```bash
   ~/dotfiles/hybrid_graphics/graphics.sh check
   ```

5. **Let the card sleep** when nothing uses it:

   ```bash
   sudo ~/dotfiles/hybrid_graphics/graphics.sh sleep
   sudo reboot
   ```

   After a minute without use, `check` should say "it is asleep now". If not, `sudo lsof +c0 /dev/nvidia*` shows which program holds the card.

6. **Uninstall it** after a good week:

   ```bash
   sudo ~/dotfiles/hybrid_graphics/graphics.sh remove
   sudo reboot
   ```

**To go back only after step 5:** `sudo rm /etc/udev/rules.d/80-nvidia-pm.rules /etc/modprobe.d/nvidia-pm.conf && sudo systemctl disable nvidia-persistenced`, then reboot.

**To go back after steps 3 to 5:** `sudo ~/dotfiles/hybrid_graphics/graphics.sh undo`, then reboot. After step 6 only a Timeshift snapshot brings optimus-manager back.

## If the desktop doesn't come back

1. Press **Ctrl+Alt+F3** and log in. Then:

   ```bash
   sudo ~/dotfiles/hybrid_graphics/graphics.sh undo
   sudo reboot
   ```

2. No text console either? Hold the **space bar** while the laptop starts, until the boot menu appears. Select Arch Linux, press **e**, and add this at the end of the line:

   ```
   module_blacklist=nvidia,nvidia_modeset,nvidia_drm,nvidia_uvm
   ```

   Press Enter. This one start uses only Intel. Run the two commands from step 1.

3. Still nothing? Choose the LTS kernel or a GRUB snapshot in the same menu, and follow [the quick way back](../installation_guides/nvidia_crash_2026-01-12.md#no-desktop-the-quick-way-back) from January.

## Good to know

* **What keeps the card awake:** a running CUDA program, `nvtop`, or a monitor connected to it. The card's sound, USB and USB-C parts already sleep by themselves.
* **The NVIDIA card has ports of its own:** one HDMI and three DisplayPort connectors. They only work while `nvidia_drm` is loaded. Most likely the HDMI socket is one of them. No monitor has been tried yet.
* **The Intel connectors `DP-3` and `DP-2` are switched off** with `video=DP-3:d video=DP-2:d` in the boot entry. The driver waited 1 to 2 seconds at each of them, again and again, which delayed the login screen ([history](../claude_fixes/HISTORY.md)). The sockets of the laptop belong to the NVIDIA card. If a monitor isn't found, take these options out first.
* **Sunshine** is set to the Intel card by its position (`/dev/dri/by-path/pci-0000:00:02.0-render`). The short names like `renderD128` can change places when the second driver loads.
* **One tool only.** No Bumblebee, no `xf86-video-intel`, no files in `/etc/X11/xorg.conf.d/`. `nvidia-prime` is enough.

## Sources

* NVIDIA's manual, installed with the driver: `/usr/share/doc/nvidia/html/primerenderoffload.html` and `dynamicpowermanagement.html`
* Arch Wiki: [PRIME](https://wiki.archlinux.org/title/PRIME), [NVIDIA](https://wiki.archlinux.org/title/NVIDIA), [NVIDIA Optimus](https://wiki.archlinux.org/title/NVIDIA_Optimus)
* [optimus-manager](https://github.com/Askannz/optimus-manager)
