# Installation guides

How this laptop was installed and how to do it again: ThinkPad P15 Gen 1, Arch Linux, KDE Plasma, Intel + NVIDIA graphics.

| File | What it is |
|---|---|
| [`arch_install_tutorial.md`](arch_install_tutorial.md) | **Start here to reinstall.** Every step from the USB stick to the finished desktop |
| [`nvidia_crash_2026-01-12.md`](nvidia_crash_2026-01-12.md) | The night the desktop was gone for almost 4 hours, and the quick way back |
| [`differences.md`](differences.md) | Where this system differs from the original guide, and what is out of date in it |
| [`original_guide_mjkstra.md`](original_guide_mjkstra.md) | Copy of the guide this install followed ([original](https://gist.github.com/mjkstra/96ce7a5689d753e7a6bdd92cdc169bae)) |

**To repair the running system instead:** `sudo bash ~/dotfiles/utils/fix-system.sh` for snapshots, memory, boot entries and SSH, and [hybrid_graphics](../hybrid_graphics/README.md) for the two graphics cards.

## Auditing these guides

> [!IMPORTANT]
> Arch changes all the time, so a guide nobody checks slowly becomes wrong. **Check these files against the Arch Wiki:**
>
> * every 3 months
> * before every reinstall
> * after Arch news about NVIDIA, the kernel, systemd, the boot loader or Plasma
>
> **Last checked: 2026-12-24. Next check: 2027-03-24.**

1. Read the [Arch news](https://archlinux.org/news/) published since the last check.
2. Compare each part with its wiki page:

   | Part | Wiki page |
   |---|---|
   | Base install | [Installation guide](https://wiki.archlinux.org/title/Installation_guide) |
   | Disk and snapshots | [Btrfs](https://wiki.archlinux.org/title/Btrfs), [Timeshift](https://wiki.archlinux.org/title/Timeshift) |
   | Boot | [GRUB](https://wiki.archlinux.org/title/GRUB), [systemd-boot](https://wiki.archlinux.org/title/Systemd-boot), [EFI system partition](https://wiki.archlinux.org/title/EFI_system_partition), [mkinitcpio](https://wiki.archlinux.org/title/Mkinitcpio) |
   | Graphics | [NVIDIA](https://wiki.archlinux.org/title/NVIDIA), [PRIME](https://wiki.archlinux.org/title/PRIME), [Intel graphics](https://wiki.archlinux.org/title/Intel_graphics), [DKMS](https://wiki.archlinux.org/title/Dynamic_Kernel_Module_Support) |
   | Desktop | [KDE](https://wiki.archlinux.org/title/KDE), [SDDM](https://wiki.archlinux.org/title/SDDM) |
   | Swap | [Zram](https://wiki.archlinux.org/title/Zram), [Zswap](https://wiki.archlinux.org/title/Zswap), [Swap](https://wiki.archlinux.org/title/Swap) |
   | Upkeep | [System maintenance](https://wiki.archlinux.org/title/System_maintenance), [AUR](https://wiki.archlinux.org/title/Arch_User_Repository) |

3. Check that every package in the tutorial still exists. This prints the ones that are gone:

   ```bash
   cd ~/dotfiles/installation_guides
   awk '/pacstrap -K|pacman -S /&&!/[$]/{p=1} p{print} p&&!/\\$/{p=0}' arch_install_tutorial.md |
     sed 's/#.*//' | tr -s ' \\' '\n' | grep -E '^[a-z0-9][a-z0-9+-]+$' | grep -vx pacstrap | sort -u |
     while read -r p; do pacman -Si "$p" >/dev/null 2>&1 || echo "gone: $p"; done
   ```

4. Correct what changed, then update the dates here and at the top of each file.

## Checking an AUR package

> [!CAUTION]
> **Never install or update an AUR package without reading it first.** Arch builds and signs its own packages. The AUR is different: anyone can upload there, and what you install runs with your rights, partly as root. In June 2026 attackers put malware into more than 1,500 AUR packages ([Arch's notice](https://archlinux.org/news/active-aur-malicious-packages-incident/), [Phoronix](https://www.phoronix.com/news/Arch-Linux-AUR-More-Than-1500)).

**New package**

1. Look in the official repositories first: `pacman -Ss <name>`. Use the AUR only if it isn't there.
2. Open `https://aur.archlinux.org/packages/<name>`. Check who maintains it, when it last changed and what the latest comments say.
3. Download it without installing, and read every file:

   ```bash
   git clone https://aur.archlinux.org/<name>.git && cd <name>
   less $(git ls-files)        # :n goes to the next file
   git log -p -3               # the last three changes
   ```

4. Only then build it: `makepkg -si`

**Update**

1. `~/dotfiles/fetch_pkgbuilds.sh` collects every change since your installed version in one file, `aur_pkgbuilds_to_inspect.txt`. Nothing is installed. Read it.
2. `yay -Sua` asks "Diffs to show?". Answer `A` (all) and read each change.
3. If anything looks wrong, answer `n` at the next question.

**Stop if you see**

* a download address that isn't the project's own site
* `npm install`, `pip install`, `curl ... | sh`, `eval` or `base64` that the program doesn't need
* an `.install` file that does more than refresh caches or print a message, since it runs as root
* a new maintainer together with changes that have nothing to do with a new version
* checksums changed to `SKIP` for a normal download (it is normal for `git+https` sources)

A clean read lowers the risk but doesn't remove it: the program itself can still be harmful.
