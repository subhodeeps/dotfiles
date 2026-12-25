# The NVIDIA crash of 12 January 2026

> [!IMPORTANT]
> **Check the recovery steps against the Arch Wiki pages on [NVIDIA](https://wiki.archlinux.org/title/NVIDIA) and [PRIME](https://wiki.archlinux.org/title/PRIME) every 3 months.** Last checked: 2026-12-24. [How to audit it](README.md#auditing-these-guides).

**What happened:** after a reboot at 19:57 the desktop didn't come back. It returned at about 23:46, almost 4 hours later.

**What fixed it:** removing every NVIDIA package together with `optimus-manager-git` and the leftover graphics settings, starting on Intel graphics alone, then installing NVIDIA again.

**Most likely cause:** `optimus-manager-git`, broken by the update from Python 3.13 to 3.14. The system log of that night is gone, so this is a conclusion from the evidence below, not a proven fact.

---

## No desktop? The quick way back

1. **Get a text console:** press **Ctrl+Alt+F3** and log in. If that fails, hold the space bar at startup and choose GRUB, then an LTS or snapshot entry.

2. **Look before changing anything:**

   ```bash
   systemctl --failed
   journalctl -b -p err --no-pager | tail -40
   dkms status                                       # nvidia must be "installed" for your kernel
   lsmod | grep nvidia                               # nvidia_drm should be listed
   findmnt -no OPTIONS /                             # "ro" means you are in a read-only snapshot
   ```

3. **Start with Intel graphics only.** This keeps the NVIDIA packages and removes only what gets in the way:

   ```bash
   sudo pacman -Rns optimus-manager-git              # if it is installed
   sudo mkdir -p /root/xorg-old
   sudo mv /etc/X11/xorg.conf /etc/X11/xorg.conf.d /root/xorg-old/
   sudo reboot
   ```

   `mv` complains if `xorg.conf` doesn't exist. That is fine.

4. **Still no desktop?** Remove the driver as well. This is what worked that night:

   ```bash
   sudo pacman -Rns nvidia-open-dkms nvidia-utils lib32-nvidia-utils nvidia-settings nvidia-prime steam
   sudo mkinitcpio -P
   sudo reboot
   ```

   If pacman refuses because another package needs one of these, add that package to the command.

5. **Desktop back? Install NVIDIA again**, and watch the output for DKMS errors:

   ```bash
   sudo pacman -Syu linux-headers linux-lts-headers nvidia-open-dkms nvidia-utils lib32-nvidia-utils nvidia-settings nvidia-prime steam
   dkms status
   sudo reboot
   ```

6. **Nothing helps?** Restore the last Timeshift snapshot: `sudo timeshift --restore`. Before rebooting, copy the matching kernels as described [in the tutorial](arch_install_tutorial.md#keeping-it-working).

---

## What happened

All times are from the pacman log and the shell history.

**The trigger, 12 January 00:18.** One update changed 285 packages, among them:

| Package | From | To |
|---|---|---|
| `python` | 3.13.11 | 3.14.2 |
| `linux` | 6.18.3 | 6.18.4 |
| `nvidia-open-dkms`, `nvidia-utils` | 590.48.01-1 | 590.48.01-2 |
| `kwin` | 6.5.4-3 | 6.5.4-5 |

`optimus-manager-git` comes from the AUR, so this update didn't rebuild it. It was still made for Python 3.13.

At 01:10 `throttled` was installed, and at 19:55 its settings were changed. Two minutes later came the reboot. That made `throttled` look guilty, but it wasn't.

**The evening**

| Time | What was tried | Result |
|---|---|---|
| 19:57 | reboot | no desktop |
| 20:10–20:21 | system was read-only: remounted, stale pacman lock removed, default subvolume set to 256 | could write again |
| 20:40–20:48 | `cpupower-gui` removed, `throttled` switched off | no change |
| 20:50–20:56 | NVIDIA packages reinstalled, `nvidia-persistenced` and `nvidia-powerd` switched on | no change |
| 21:12 | NVIDIA blacklist written to `/etc/modeprobe.d` | no effect: the folder is misspelt, the right one is `modprobe.d` |
| 21:39–21:40 | default subvolume set to a snapshot (286) | no change |
| 21:43 | `linux-lts` installed | no change |
| 21:51–22:40 | many changes to GRUB, `mkinitcpio.conf` and `nvidia-drm.conf` | no change |
| 22:23 | SDDM reinstalled | no change |
| 22:32–23:09 | graphics card assigned by hand, `simpledrm` removed | no change |
| 23:05 | `lsmod` checked, then `nvidia_drm` loaded by hand | the module had not been loaded |
| **23:30** | **removed `nvidia-utils`, `nvidia-settings`, `nvidia-prime`, `nvidia-open-dkms`, `lib32-nvidia-utils`, `steam` and `optimus-manager-git`** | |
| **23:32** | **deleted `/etc/X11/xorg.conf` and everything in `xorg.conf.d`** | |
| 23:34–23:35 | Mesa and Intel drivers reinstalled, new startup image, reboot | Intel only |
| 23:42 | `plasma-x11-session` installed, SDDM restarted | **desktop back by 23:46** |
| 23:49 | NVIDIA packages installed again | works |
| 00:00 | Steam and `optimus-manager-git` installed again, now built for Python 3.14 | `nvidia-smi` works |

## Why optimus-manager is the likely cause

* It is written in Python, and its code sits in a folder named after the Python version. After the update to 3.14, its commands could no longer find that code.
* It blacklists all NVIDIA modules (`/usr/lib/modprobe.d/optimus-manager.conf`), so that only its own service loads them. With the service broken, nothing did. That fits `nvidia_drm` missing at 23:05.
* It writes the graphics settings for the login screen (`/etc/X11/xorg.conf.d/10-optimus-manager.conf`) and adds its own scripts to SDDM. Those files stayed and still pointed to the NVIDIA driver.
* Reinstalling the NVIDIA packages alone didn't help at 20:52. It worked once optimus-manager and its files were gone.

**What isn't proven:** the packages and the settings were removed in one go, so which of them was decisive can't be said. The read-only system at 20:10 was probably a Timeshift snapshot started from the GRUB menu. The stale pacman lock fits that, because snapshots are made while pacman is running.

## It can happen again

`optimus-manager-git` is still installed. Its service has been off since 12 July 2026, but on 24 December 2026:

* its blacklist still applies, and `nvidia_drm` wasn't loaded in any of the 11 starts in the log since 21 October
* its scripts are still part of the login screen
* it is built for Python 3.14, so **the update to Python 3.15 will break it in the same way**

Remove it **before** that update, in small steps that each have a way back: [Leave optimus-manager](../hybrid_graphics/README.md#leave-optimus-manager).

`nvidia-prime` stays and does the same job with `prime-run <program>`.

## The earlier warning, 23 December 2025

An update of 325 packages replaced `nvidia` with `nvidia-open`, because the 590 driver dropped older cards ([Arch news](https://archlinux.org/news/nvidia-590-driver-drops-pascal-support-main-packages-switch-to-open-kernel-modules/)). Steam stopped starting. `nvidia-open-dkms` was then installed without `linux-headers`, so the driver couldn't be built. Installing the headers, running `sudo dkms autoinstall` and rebooting solved it within half an hour.

## How to prevent it

1. **One graphics tool only:** `nvidia-prime`.
2. **Headers for every kernel:** `linux-headers` and `linux-lts-headers`.
3. **Read pacman's output before rebooting.** A line with `ERROR` or `Missing ... kernel headers` means: don't reboot yet.
4. **After a new Python version**, rebuild the AUR packages that use it. `checkrebuild` from the `rebuild-detector` package lists them. [Read each package before you build it](README.md#checking-an-aur-package).
5. **Keep a second way in:** the LTS kernel and recent snapshots.
6. **Change one thing at a time and note it.** That evening several fixes overlapped, which hid what worked.
7. **Check spelling in `/etc`.** `modeprobe.d` and `DisplaySever` were both ignored without an error.
