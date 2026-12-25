# How this system differs from the original guide

> [!IMPORTANT]
> **Check this file against the [Arch Wiki](https://wiki.archlinux.org/) every 3 months.** Last checked: 2026-12-24. [How to audit it](README.md#auditing-these-guides).

The first install, on 25 October 2025 from 02:17 to about 03:30, followed [mjkstra's guide](original_guide_mjkstra.md) ([original](https://gist.github.com/mjkstra/96ce7a5689d753e7a6bdd92cdc169bae)) almost line by line. Most differences came later. The biggest one is graphics: the guide has no NVIDIA steps at all, because its author has no NVIDIA card.

Sources: pacman log, shell history, file dates and the current settings.

## The same as in the guide

* GPT disk with a 512 MiB EFI partition at `/efi`, the rest Btrfs
* subvolumes `@` and `@home`, zstd compression
* the package list for `pacstrap`, except for the editor (`nano` instead of `vim`) and the CPU microcode (Intel instead of AMD)
* GRUB as the first boot loader
* Timeshift with `timeshift-autosnap`, `yay`, PipeWire, NetworkManager, zsh
* KDE Plasma from the short package list, SDDM as login screen

## Different

| Part | Original guide | This system | Since |
|---|---|---|---|
| Graphics | AMD or Intel; no NVIDIA steps | Intel and NVIDIA together: `nvidia-open-dkms`, `nvidia-prime`, `optimus-manager-git` | 25–27 Oct 2025 |
| Kernels | `linux` | `linux` and `linux-lts`, both with headers | 12 Jan 2026 |
| Boot loader | GRUB | systemd-boot; GRUB still installed | 12 Jul 2026 |
| Boot files | read from `/boot` | copied to `/efi/EFI/Arch` by a pacman hook | 15 Jul 2026 |
| Startup image | standard | systemd hooks, `lz4` compression | 12 Jul 2026 |
| Swap | none | zram (half of the RAM, zstd) plus a 32 GB swap file | 12 Jul 2026 |
| Memory settings | none | `vm.swappiness=180` and three more for zram | 12 Jul 2026 |
| `grub-btrfsd` | switched on | never switched on; `timeshift-autosnap` updates the GRUB menu instead | 25 Oct 2025 |
| `/etc/hosts` | `127.0.1.1 <hostname>` | `127.0.0.1 <hostname>` | 25 Oct 2025 |
| KDE extras | `pinta`, `dragon`, `xwaylandvideobridge` | left out | 25 Oct 2025 |
| KDE packages | short list only | short list, then the whole `plasma` group | 27 Oct 2025 |
| Software centre | advises against Discover | Discover installed | 4 Aug 2026 |
| Tiling | not covered | Krohnkite, 4 desktops, 5 px gaps | later |
| Shell | plain zsh | Oh My Zsh with powerlevel10k, then the Starship prompt | 25 Oct 2025, 11 Jul 2026 |
| 32-bit programs, Steam | optional | on | 10 Nov 2025 |
| CPU limits | not covered | `throttled` | 12 Jan 2026 |
| Services | not covered | printing, Avahi, ModemManager and the network wait switched off | 12 Jul 2026 |
| Second SSD | not covered | Btrfs, mounted at `/mnt/nvme0` | 26 Oct 2025 |
| Remote access | not covered | SSH, Tailscale, Sunshine, TigerVNC | Jan and Oct 2026 |

## The swap setup in steps

1. 26 October 2025: a 128 GB swap file on the second SSD, `vm.swappiness=10`.
2. 12 July 2026: that file removed, zram added, then a 32 GB swap file at `/swap/swapfile`.
3. Left over from step 1: `/etc/sysctl.d/99-swap.conf`. It still asks for `vm.swappiness=10`, against the 180 that zram needs. `utils/fix-system.sh` switches this line off.

## The graphics setup in steps

1. 25 October 2025, 03:16: `nvidia-open`. At 13:39 Bumblebee and `xf86-video-intel` were tried, and removed by 14:01.
2. 14:07: `nvidia` with `nvidia-prime`, tested with `prime-run`.
3. 27 October: `optimus-manager-git` added on top. This is the part that later caused trouble.
4. 23 December: Arch replaced `nvidia` with `nvidia-open`. Steam stopped working. Fixed with `nvidia-open-dkms` and the missing `linux-headers`.
5. 12 January 2026: [no desktop for almost 4 hours](nvidia_crash_2026-01-12.md).
6. 12 July 2026: optimus-manager set to `intel` and its service switched off. Its files stayed active.
7. 25 December 2026: its files switched off too. `prime-run` works, and the driver `nvidia_drm` loads at the start.

The [tutorial](arch_install_tutorial.md) goes straight to the simple version: `nvidia-open-dkms` and `nvidia-prime`, nothing else.

## Out of date in the original guide

Its last revision is from 3 October 2024.

| In the guide | Now |
|---|---|
| `libva-mesa-driver`, `mesa-vdpau` | gone; `mesa` contains video decoding |
| `xwaylandvideobridge` | gone from the repositories |
| `wifi-menu` | not on the ISO any more; use `iwctl` |
| EFI partition of 512 MiB | the wiki suggests 1 GiB |
| `arch-chroot /mnt` | the wiki uses `arch-chroot -S /mnt` |
| installs AUR packages without a check | [read them first](README.md#checking-an-aur-package) |

## Better than what this system does today

The tutorial marks these as *Changed*. The first two groups were done on this system on 25 December 2026.

**With [`hybrid_graphics/graphics.sh`](../hybrid_graphics/README.md):**

* no optimus-manager (switched off, the package is still installed)
* the NVIDIA card switches off when idle (set up, not checked yet)

**With `sudo bash ~/dotfiles/utils/fix-system.sh`:**

* new kernels are copied to the EFI partition in every case, with an LTS entry in the boot menu
* zswap off, so that zram does the work
* `cronie` on, so that Timeshift makes its weekly snapshots

**Only with a new installation:**

* the swap file outside `@`, so that a restored snapshot still finds it
