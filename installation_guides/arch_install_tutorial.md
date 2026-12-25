# Reinstall Arch Linux on this ThinkPad

> [!IMPORTANT]
> **Check this guide against the [Arch Wiki](https://wiki.archlinux.org/title/Installation_guide) every 3 months and before using it.** Last checked: 2026-12-24. [How to audit it](README.md#auditing-these-guides).

This rebuilds the system as it is today on a ThinkPad P15 Gen 1: Intel i7-10850H, Intel graphics plus an NVIDIA Quadro RTX 3000, two SSDs, KDE Plasma on Wayland.

The steps follow the real install of 25 October 2025, with later changes put where they belong. They come from the pacman log, the shell history and file dates. Two labels mark the exceptions:

* **Inferred:** nothing recorded the step, but the result shows it was done.
* **Changed:** different from what was done then, because the old way caused trouble or the wiki now advises something else.

Replace everything in `<...>` with your own values.

---

## 1. Make the USB stick

*Inferred.* Download the ISO and its `.sig` file from [archlinux.org/download](https://archlinux.org/download/), then:

```bash
pacman-key -v archlinux-<version>-x86_64.iso.sig     # must say "Good signature"
lsblk -o NAME,SIZE,MODEL                             # find the USB stick, for example sda
sudo dd bs=4M if=archlinux-<version>-x86_64.iso of=/dev/<usb-stick> conv=fsync oflag=direct status=progress
```

> [!CAUTION]
> `dd` erases the whole target. Check the name twice.

Save your data first: `./backup.sh` in the dotfiles, and a copy of `/home` on another disk.

In the BIOS (**F1** at the ThinkPad logo), turn Secure Boot off, because the Arch ISO can't start with it. Then restart, press **F12** and choose the USB stick.

## 2. Go online

*Inferred.*

```bash
cat /sys/firmware/efi/fw_platform_size               # 64 means UEFI, as needed
iwctl station wlan0 connect "<wifi-name>"            # only for Wi-Fi; it asks for the password
ping -c 3 archlinux.org
timedatectl                                          # "System clock synchronized: yes"
```

## 3. Partition the disk

The system goes on the 477 GB SSD.

```bash
lsblk -o NAME,SIZE,MODEL
fdisk /dev/nvme0n1
```

> [!WARNING]
> `nvme0n1` and `nvme1n1` can swap between boots. On 12 January 2026 the system disk was called `nvme1n1`. Go by the size, not the name.

In `fdisk`:

| Keys | Result |
|---|---|
| `g` | new, empty GPT partition table |
| `n`, Enter, Enter, `+1G` | partition 1 for the boot files |
| `t`, `1` | its type: EFI System |
| `n`, Enter, Enter, Enter | partition 2, the rest of the disk |
| `w` | write and leave |

*Changed:* 1 GiB as the wiki suggests, instead of 512 MiB. The kernels are copied there.

## 4. Format and mount

Timeshift only works if the subvolumes are called `@` and `@home`.

```bash
mkfs.fat -F 32 /dev/nvme0n1p1
mkfs.btrfs /dev/nvme0n1p2

mount /dev/nvme0n1p2 /mnt
btrfs subvolume create /mnt/@
btrfs subvolume create /mnt/@home
btrfs subvolume create /mnt/@swap
umount /mnt

mount -o compress=zstd,subvol=@ /dev/nvme0n1p2 /mnt
mount --mkdir -o compress=zstd,subvol=@home /dev/nvme0n1p2 /mnt/home
mount --mkdir -o subvol=@swap /dev/nvme0n1p2 /mnt/swap
mount --mkdir -o umask=0077 /dev/nvme0n1p1 /mnt/efi
```

*Changed:* the swap file gets its own `@swap`. Today it sits in a subvolume inside `@`, which a Timeshift restore doesn't bring back.

## 5. Install the base system

```bash
reflector --country India --protocol https --age 12 --latest 10 --sort rate --save /etc/pacman.d/mirrorlist

pacstrap -K /mnt base base-devel linux linux-headers linux-lts linux-lts-headers linux-firmware intel-ucode \
    btrfs-progs grub efibootmgr grub-btrfs inotify-tools timeshift \
    networkmanager openssh reflector sudo git nano man-db man-pages terminus-font \
    pipewire pipewire-alsa pipewire-pulse pipewire-jack wireplumber \
    zsh zsh-completions zsh-autosuggestions
```

*Changed:* both kernels and both `-headers` packages from the start. The headers were missing on 23 December 2025, so the NVIDIA driver could not be built. The LTS kernel is the spare one if a new kernel fails.

## 6. Set up the new system

```bash
genfstab -U /mnt >> /mnt/etc/fstab
cat /mnt/etc/fstab                                   # must list subvol=, never subvolid=
arch-chroot -S /mnt
```

Inside the new system:

```bash
ln -sf /usr/share/zoneinfo/Asia/Kolkata /etc/localtime
hwclock --systohc

nano /etc/locale.gen                                 # remove the # before "en_IN UTF-8" and "en_US.UTF-8 UTF-8"
locale-gen
echo 'LANG=en_IN.UTF-8' > /etc/locale.conf
echo 'FONT=ter-v16n' > /etc/vconsole.conf

echo '<hostname>' > /etc/hostname
printf '127.0.0.1 localhost\n::1 localhost\n127.0.1.1 <hostname>\n' > /etc/hosts

passwd                                               # password for root
useradd -m -G wheel -s /usr/bin/zsh <user>
passwd <user>
EDITOR=nano visudo                                   # remove the # before "%wheel ALL=(ALL:ALL) ALL"
```

## 7. First boot loader: GRUB

GRUB comes first and stays installed: it can start older snapshots. systemd-boot is added in step 14.

```bash
grub-install --target=x86_64-efi --efi-directory=/efi --bootloader-id=GRUB
grub-mkconfig -o /boot/grub/grub.cfg
systemctl enable NetworkManager systemd-timesyncd
exit
umount -R /mnt
reboot
```

Remove the USB stick and log in as `<user>`.

## 8. First start

```bash
nmcli device wifi connect "<wifi-name>" --ask        # only for Wi-Fi
sudo nano /etc/pacman.conf
```

In `pacman.conf`, set `Color`, `VerbosePkgLists` and `ParallelDownloads = 10`, and remove the `#` before both `[multilib]` lines. Without multilib there is no Steam and no 32-bit graphics driver.

```bash
sudo pacman -Syu
lsblk -o NAME,SIZE,FSTYPE,UUID                       # find the second SSD (954 GB)
sudo mkdir -p /mnt/nvme0
sudo nano /etc/fstab
```

The second SSD holds data, so **don't format it**. Add it to `/etc/fstab`:

```
UUID=<uuid> /mnt/nvme0 btrfs defaults,nofail,x-systemd.automount 0 0
```

## 9. Snapshots

```bash
sudo systemctl enable --now cronie                   # runs Timeshift's schedule
sudo timeshift --btrfs --create --comments "clean base install"
```

*Changed:* `cronie` stays on. It was switched off on 12 July 2026, which also stopped the weekly snapshots.

A snapshot before every update comes from `timeshift-autosnap`:

> [!CAUTION]
> `timeshift-autosnap`, `yay` and `kwin-scripts-krohnkite` come from the **AUR**, where anyone can upload. Read every file **before** building. [How to check a package](README.md#checking-an-aur-package).

```bash
git clone https://aur.archlinux.org/timeshift-autosnap.git && cd timeshift-autosnap
less $(git ls-files)                                 # read everything; :n goes to the next file
git log -p -3                                        # read the last changes
```

Only if all of it is harmless: `makepkg -si`

The settings in use are in `/etc/timeshift-autosnap.conf`: `maxSnapshots=3`, `updateGrub=true`, `minHoursBetweenSnapshots=18`.

## 10. Graphics: Intel and NVIDIA together

Intel draws the desktop. The NVIDIA card only works when a program asks for it. This is called PRIME render offload.

> [!WARNING]
> Three rules, each learned from a broken system:
>
> 1. **One tool only: `nvidia-prime`.** No optimus-manager, no Bumblebee, no `xf86-video-intel`, no files in `/etc/X11/xorg.conf.d/`. See [the crash of 12 January 2026](nvidia_crash_2026-01-12.md).
> 2. **A `-headers` package for every kernel**, or the driver isn't built.
> 3. **Read pacman's output before you reboot.** Don't reboot after a DKMS error.

```bash
sudo pacman -S mesa lib32-mesa vulkan-intel lib32-vulkan-intel intel-media-driver \
    nvidia-open-dkms nvidia-utils lib32-nvidia-utils nvidia-prime nvidia-settings \
    mesa-utils vulkan-tools
dkms status                                          # "installed" for both kernels
```

`nvidia-open-dkms` is right for this card: the Quadro RTX 3000 is from the Turing generation.

*Changed:* let the NVIDIA card switch off when nothing uses it. So far it has always stayed on.

```bash
sudo tee /etc/udev/rules.d/80-nvidia-pm.rules >/dev/null <<'EOF'
ACTION=="add|bind", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x030000", TEST=="power/control", ATTR{power/control}="auto"
ACTION=="add|bind", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x030200", TEST=="power/control", ATTR{power/control}="auto"
ACTION=="unbind", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x030000", TEST=="power/control", ATTR{power/control}="on"
ACTION=="unbind", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x030200", TEST=="power/control", ATTR{power/control}="on"
EOF
echo 'options nvidia "NVreg_DynamicPowerManagement=0x02"' | sudo tee /etc/modprobe.d/nvidia-pm.conf
sudo systemctl enable nvidia-persistenced
sudo reboot
```

Check it after the reboot:

| Command | Good result |
|---|---|
| `nvidia-smi` | shows the Quadro RTX 3000 |
| `sudo cat /sys/module/nvidia_drm/parameters/modeset` | `Y` |
| `cat /sys/bus/pci/devices/0000:01:00.0/power/runtime_status` | `suspended` after a minute without use |

If the card stays `active`, `sudo lsof +c0 /dev/nvidia*` shows which program holds it.

How to use both cards every day: [hybrid_graphics](../hybrid_graphics/README.md).

## 11. KDE Plasma

```bash
sudo pacman -S plasma-desktop plasma-pa plasma-nm plasma-systemmonitor plasma-firewall plasma-browser-integration \
    kscreen kwalletmanager kwallet-pam bluedevil powerdevil power-profiles-daemon kdeplasma-addons \
    xdg-desktop-portal-kde kde-gtk-config breeze-gtk cups print-manager \
    konsole dolphin ffmpegthumbs firefox kate okular gwenview ark spectacle kitty papirus-icon-theme \
    sddm sddm-kcm
sudo systemctl enable bluetooth sddm
sudo reboot
```

At the login screen choose **Plasma (Wayland)**. Then test the NVIDIA card from the desktop:

```bash
glxinfo | grep "OpenGL renderer"                     # Intel
prime-run glxinfo | grep "OpenGL renderer"           # NVIDIA Quadro RTX 3000
```

Start a program on the NVIDIA card with `prime-run <program>`. In Steam, set a game's launch options to `prime-run %command%`. CUDA programs find the card without it.

The look: Breeze Dark, Papirus-Dark icons, 4 desktops, empty session at login. The shortcuts and tiling rules come back with the dotfiles (step 15). The tiling script Krohnkite is `kwin-scripts-krohnkite` from the AUR: **read it first**, as in step 9.

## 12. Swap

Set up like this since 12 July 2026: compressed swap in RAM first, then a 32 GB file on the SSD.

```bash
sudo pacman -S zram-generator
sudo tee /etc/systemd/zram-generator.conf >/dev/null <<'EOF'
[zram0]
zram-size = ram / 2
compression-algorithm = zstd
swap-priority = 100
fs-type = swap
EOF
sudo tee /etc/sysctl.d/99-vm-zram-parameters.conf >/dev/null <<'EOF'
vm.swappiness = 180
vm.watermark_boost_factor = 0
vm.watermark_scale_factor = 125
vm.page-cluster = 0
EOF
sudo btrfs filesystem mkswapfile --size 32g --uuid clear /swap/swapfile
echo '/swap/swapfile none swap defaults,pri=10 0 0' | sudo tee -a /etc/fstab
```

*Changed:* switch off zswap, a second compressed cache that is on by default and sits in front of zram. (`utils/fix-system.sh` does it on the running system through `/etc/tmpfiles.d/zswap.conf`. Both ways work.) In `/etc/default/grub`:

```
GRUB_CMDLINE_LINUX_DEFAULT="quiet zswap.enabled=0"
```

```bash
sudo grub-mkconfig -o /boot/grub/grub.cfg
sudo reboot
swapon --show                                        # /dev/zram0 with priority 100, /swap/swapfile with 10
```

## 13. Startup image

In `/etc/mkinitcpio.conf`:

```bash
MODULES=(btrfs)
HOOKS=(base systemd autodetect microcode modconf keyboard sd-vconsole block filesystems)
COMPRESSION="lz4"
```

*Changed:* `base` and `keyboard` are back in. Without `keyboard`, the keyboard may not work in the emergency shell, exactly when you need it. `kms` stays out, as the NVIDIA wiki page suggests.

## 14. Main boot loader: systemd-boot

In use since 12 July 2026, to make the start faster. It can only read the EFI partition, so the kernels have to be **copied** there.

*Changed:* this script runs after every new startup image, also after a manual `mkinitcpio -P`, and replaces a file only when its copy is complete. The older pacman hook missed that case and the LTS kernel. On the running system, `utils/fix-system.sh` installs the same script.

```bash
sudo mkdir -p /efi/EFI/Arch /etc/initcpio/post
sudo tee /etc/initcpio/post/copy-to-efi >/dev/null <<'EOF'
#!/usr/bin/env bash
# Copies each new kernel and start image to the EFI partition, where systemd-boot reads them.
# mkinitcpio runs this after every build: $1 = kernel, $2 = start image. Written by dotfiles/utils/fix-system.sh
#
# The files are first copied under another name and compared. Only then do they replace the old ones, so a full
# partition or a bad copy never damages a kernel that works.
efi=/efi
target=$efi/EFI/Arch

stop() { echo "copy-to-efi: $1 The EFI partition keeps the old files." >&2; exit 1; }

[[ ${2:-} == /boot/* ]] || exit 0                   # a test image in another folder
mountpoint -q "$efi" || stop "$efi is not mounted."
mkdir -p "$target" || stop "$target can't be created."

new=() need=0
for file in "$1" "$2" /boot/intel-ucode.img; do
    [[ -f $file ]] || continue
    cmp -s -- "$file" "$target/${file##*/}" && continue
    new+=("$file")
    (( need += $(stat -Lc %s -- "$file") ))
done
(( ${#new[@]} )) || exit 0

free=$(df --output=avail -B1 "$efi" | tail -n 1)
(( free > need + 5000000 )) || stop "Not enough room: $((need / 1000000)) MB needed, $((free / 1000000)) MB free."

for file in "${new[@]}"; do
    copy=$target/${file##*/}.new
    cp -- "$file" "$copy" && sync -- "$copy" && cmp -s -- "$file" "$copy" && continue
    rm -f -- "$target"/*.new
    stop "Copying ${file##*/} failed."
done
for file in "${new[@]}"; do
    mv -f -- "$target/${file##*/}.new" "$target/${file##*/}" || stop "Replacing ${file##*/} failed."
done
sync -f "$target"
echo "copy-to-efi: copied ${new[*]##*/}"
EOF
sudo chmod +x /etc/initcpio/post/copy-to-efi
sudo mkinitcpio -P
sudo ls -l /efi/EFI/Arch                             # 2 kernels and 2 initramfs files
```

Now the boot loader and its three entries:

```bash
sudo bootctl --esp-path=/efi install
sudo systemctl enable systemd-boot-update

U=$(findmnt -no UUID /)
O="root=UUID=$U rw rootflags=subvol=@ quiet zswap.enabled=0"
printf 'default arch.conf\ntimeout 0\nconsole-mode keep\n' | sudo tee /efi/loader/loader.conf
# The two video= options are only for the ThinkPad P15 Gen 1: without them, the login screen comes several seconds later
printf 'title Arch Linux\nsort-key 1\nlinux /EFI/Arch/vmlinuz-linux\ninitrd /EFI/Arch/initramfs-linux.img\noptions %s video=DP-3:d video=DP-2:d\n' "$O" |
    sudo tee /efi/loader/entries/arch.conf
printf 'title Arch Linux LTS\nsort-key 2\nlinux /EFI/Arch/vmlinuz-linux-lts\ninitrd /EFI/Arch/initramfs-linux-lts.img\noptions %s\n' "$O" |
    sudo tee /efi/loader/entries/arch-lts.conf
printf 'title GRUB (snapshots)\nefi /EFI/GRUB/grubx64.efi\n' | sudo tee /efi/loader/entries/grub.conf

sudo bootctl list                                    # all three entries, no errors
sudo reboot
```

The `sort-key` puts Arch first, then LTS, then GRUB. With `timeout 0` the menu stays hidden. **Hold the space bar during startup** to choose LTS or GRUB.

The CPU microcode needs no line of its own, because the `microcode` hook already puts it into the startup image.

## 15. Programs and settings

```bash
git clone <dotfiles-address> ~/dotfiles
cd ~/dotfiles
sudo pacman -S --needed $(comm -12 <(pacman -Slq | sort -u) <(sort system-configs/pkglist-official.txt))
```

> [!CAUTION]
> `system-configs/pkglist-aur.txt` lists the AUR packages. Don't install the whole list in one go. Take only what you still need, one at a time, and [read each package first](README.md#checking-an-aur-package). Leave out `optimus-manager-git`.

Shell, KDE shortcuts, VS Code and Zotero: see [Restore](../README.md#restore) in the main README.

## 16. CPU power and cooling

```bash
sudo pacman -S throttled stress-ng s-tui
sudo cp ~/dotfiles/system-configs/throttled.conf /etc/throttled.conf
sudo systemctl enable --now throttled
```

`throttled` sets the power and temperature limits for the CPU. The measurements and the best values for long simulations are in [`performance_analysis`](../performance_analysis/README.md).

## 17. Services switched off

Done on 12 July 2026 for a faster start:

```bash
sudo systemctl disable --now ModemManager cups cups-browsed ipp-usb avahi-daemon
sudo systemctl mask NetworkManager-wait-online cups.path cups.socket avahi-daemon.socket
```

An error for a service that isn't installed is harmless. Printing is off after this; `sudo systemctl unmask cups.socket && sudo systemctl enable --now cups.socket` brings it back.

## 18. Remote access

```bash
sudo pacman -S ufw tailscale
sudo ufw default deny incoming
sudo ufw allow from 192.168.0.0/16 to any port 22 proto tcp    # your local network; `ip -4 route` shows its range
sudo ufw allow in on tailscale0 to any port 22 proto tcp       # your own devices anywhere, through Tailscale
sudo systemctl enable --now ufw tailscaled sshd
sudo ufw enable
sudo tailscale up
```

*Changed:* SSH answers only your local network and your Tailscale devices, not every network you connect to.

Copy your key with `ssh-copy-id` from the other computer and test it. Then switch off password logins, so that only your keys get in:

```bash
echo 'PasswordAuthentication no' | sudo tee /etc/ssh/sshd_config.d/10-keys-only.conf
sudo sshd -t && sudo systemctl restart sshd
```

## 19. Fingerprint reader, and own repairs

```bash
sudo pacman -S fprintd
sudo ~/dotfiles/claude_fixes/reapply.sh system
```

Store your fingers in *System Settings → Users → Configure Fingerprint Authentication*. The second command sets the order of the boot menu, a faster login screen, and two repairs for the fingerprint service. It gets stuck when the laptop sleeps, and then holds up the shutdown ([history](../claude_fixes/HISTORY.md)).

## 20. Final check

```bash
systemctl --failed                                   # 0 loaded units
dkms status                                          # nvidia installed for both kernels
nvidia-smi                                           # shows the card
bootctl status | head -20                            # systemd-boot, no warnings
swapon --show                                        # zram0 and the swap file
cat /sys/module/zswap/parameters/enabled             # N
sudo timeshift --list                                # at least one snapshot
journalctl -b -p err --no-pager | tail -20           # nothing new or serious
```

---

## Keeping it working

**After every update, before rebooting**

1. Read pacman's output for `error`, `DKMS` and `.pacnew`.
2. Check that the EFI partition has the same files as `/boot`. This prints nothing when all is well:

   ```bash
   for f in vmlinuz-linux initramfs-linux.img vmlinuz-linux-lts initramfs-linux-lts.img; do
       sudo cmp /boot/$f /efi/EFI/Arch/$f
   done
   ```

3. Reboot soon after a kernel or NVIDIA update. Until then new NVIDIA programs fail, because the old driver is still loaded.

**After a new Python version (3.14 to 3.15 and so on)**

AUR packages that use Python stop working until they are rebuilt. This is the likely cause of the January crash. `checkrebuild` from the `rebuild-detector` package lists them.

**After restoring a Timeshift snapshot**

> [!WARNING]
> A snapshot brings back the old system, but the EFI partition keeps the newer kernel. The two then don't match, and the system may not start.

Copy the restored kernels **before rebooting**. Until the reboot, `/boot` still belongs to the old system, so take them from the restored `@`:

```bash
sudo mount -o subvol=/ UUID=$(findmnt -no UUID /) /mnt
sudo cp /mnt/@/boot/vmlinuz-linux* /mnt/@/boot/initramfs-linux*.img /efi/EFI/Arch/
sudo umount /mnt
```

If you have already rebooted and it doesn't start: hold the space bar at startup, choose **GRUB (snapshots)** and start Arch from there. GRUB always uses the matching kernel. Then run `sudo mkinitcpio -P`, which copies the files again.
