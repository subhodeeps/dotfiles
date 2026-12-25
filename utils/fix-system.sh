#!/usr/bin/env bash
# Repairs what the check of this system in December 2026 found: SSH, snapshots, memory, leftovers and boot entries.
#
#     sudo bash ~/dotfiles/utils/fix-system.sh
#
# It lists every change and asks first. Then it makes a Timeshift snapshot; if that fails, it stops. Each step is
# checked, and undone if the check fails; the other steps still run. What is already done is left out, so you can
# run it again at any time.
#
# It does not touch optimus-manager, the NVIDIA modules or the boot entry you use now.
#
# Way back: the old version of every changed file is in /var/backups/fix-system/<date>, under its full path, with a
# list of the new files. The whole system, but not the EFI partition: sudo timeshift --restore

set -u
shopt -s nullglob
export LC_ALL=C
umask 022

efi=/efi
loader=$efi/loader/loader.conf
entries=$efi/loader/entries
main=arch.conf                                      # the boot entry you use now
hook=/etc/initcpio/post/copy-to-efi
old_hook=/etc/pacman.d/hooks/99-sync-kernel.hook    # copies only one kernel and never checks the copy
old_hooks='HOOKS=(systemd autodetect microcode modconf sd-vconsole block filesystems)'
new_hooks='HOOKS=(base systemd autodetect microcode modconf keyboard sd-vconsole block filesystems)'

# .pacnew files that were read on 25 December 2026.
#   drop: your file already has everything that matters. take: your file has no changes of your own, so use the new one.
# The number is the checksum of the .pacnew file, for "take" also of your file. Any other version is left for you.
pacnew=(
    'drop d6f6ca86104df026462ab634efa1ecc850bccfa748ed5a6a88283e7659ec90c5 - /etc/pacman.conf'
    'drop 339b027dc9363b7bf3d6f55052b08eb23d54ca34ecc23407ea003b277dbac53e - /etc/locale.gen'
    'drop def6bdcff53a72f6a190fae03d404889596134e77eb28a12736c2ddf100f5d34 - /etc/throttled.conf'
    'drop 9932c3a3d3bdbfb7e60501afda1bd8e591a7672df9c221dcf5083b48fbf7f83a - /etc/pacman.d/mirrorlist'
    'take 933b0b878fa611bf24b92f655040a3bcb4a1b67841d929013802abbb09b2ccf4 4e7df5c9ed10d538e7c76e57049c1cfe377d922787168b316e80e8235579c11e /etc/makepkg.conf.d/fortran.conf'
    'take 65bfbfa3ec7837b2b75c08a50ffe3d5289cd9d7deb9eb68f7e6c6c271b654e4f b13a1027cd41dc4dcef1b7dc326021421cfd2789a453807e20393374aac0f428 /etc/tpm2-tss/fapi-profiles/P_ECCP384SHA384.json'
    'take b21127bb30d0a2740fdb0ecb2d8b9504d8ee6e8d647e3ebb2c4a88b882764bbb 7f0a1d5529f987faf93be4baae05bf02f2619dbda4a9499b664c9cef46318e85 /etc/tpm2-tss/fapi-profiles/P_RSA3072SHA384.json'
)

# Packages that nothing needs, read on the same day: debug files of AUR packages, and helpers of other programs.
# A package on this list stays if something needs it by now.
unneeded=(
    juliaup-debug kgamma-debug kwin-x11-debug lib32-glib-networking-debug lib32-libsoup3-debug lib32-libvpx-debug
    lib32-mpg123-debug lib32-openal-debug lib32-portaudio-debug lib32-sdl2-compat-debug marksman-git-debug
    sourcegit-bin-debug yay-debug lua54 php-apache python-dbus-next python-lockfile qt5-x11extras
)

# ---------------------------------------------------------------- helpers

die() { printf '%s\n' "$*" >&2; exit 1; }

# Runs a command. Its output goes to the log.
run() { { printf '\n$ %s\n' "$*"; "$@"; } >> "$log" 2>&1; }

ask() {
    local answer=
    printf '%s (y/N): ' "$1"
    read -r answer || echo
    [[ $answer == [yY]* ]]
}

# Copies a file to the backup folder before it is changed. Later calls keep the first copy. A file that doesn't
# exist yet is only written down in new-files.txt.
keep() {
    local copy=$store$1
    [[ -e $copy ]] && return 0
    [[ -e $1 ]] || { echo "$1" >> "$store/new-files.txt"; return 0; }
    mkdir -p "${copy%/*}" && cp -p -- "$1" "$copy" && cmp -s -- "$1" "$copy"
}

# Puts a file back as it was. A file that didn't exist before is deleted.
back() {
    local copy=$store$1
    if [[ ! -e $copy ]]; then rm -f -- "$1"
    elif [[ $1 == "$efi"/* ]]; then cp -- "$copy" "$1"      # the EFI partition has no owners and modes
    else cp -p -- "$copy" "$1"; fi
}

# Replaces a file in one move, so that it is never half written: put NEW TARGET [MODE]
put() {
    mkdir -p "${2%/*}" || return 1
    if cp -- "$1" "$2.new" && sync -- "$2.new" && cmp -s -- "$1" "$2.new"; then
        [[ $2 == "$efi"/* ]] || chmod "${3:-644}" "$2.new" || return 1
        mv -f -- "$2.new" "$2"
    else
        rm -f -- "$2.new"
        return 1
    fi
}

checksum() { sha256sum -- "$1" 2> /dev/null | cut -d' ' -f1; }

# ---------------------------------------------------------------- helpers for the boot files

efi_ready() {
    mountpoint -q "$efi" && [[ -f $loader && -f $entries/$main ]] && return 0
    why="$efi isn't mounted, or $entries/$main is missing"
    return 1
}

# The entry that starts when you press nothing, as systemd-boot sees it
default_entry() { bootctl list --no-pager 2> /dev/null | awk '/^ *title:/ {d = /\(default\)/} /^ *id:/ {if (d) print $2}'; }

entry_listed() { bootctl list --no-pager 2> /dev/null | grep -qE "^ *id: $1\$"; }

# Version of linux or linux-lts, if the file in /boot belongs to the modules that are installed
kernel_version() {
    local dir
    for dir in /usr/lib/modules/*/; do
        [[ -f $dir/pkgbase && $(< "$dir/pkgbase") == "$1" ]] || continue
        cmp -s -- "$dir/vmlinuz" "/boot/vmlinuz-$1" && basename "$dir" && return 0
    done
    return 1
}

# Do the kernel, its modules and its start image in /boot belong together?
pair_ok() {
    local version
    version=$(kernel_version "$1") || { why="/boot/vmlinuz-$1 doesn't belong to the installed modules"; return 1; }
    (( $(lsinitcpio "/boot/initramfs-$1.img" 2> /dev/null | grep -c "^usr/lib/modules/$version/") )) && return 0
    why="/boot/initramfs-$1.img wasn't built for $version"
    return 1
}

# Is every file that an entry names on the EFI partition, and is it the same as in /boot?
entry_ok() {
    local key path rest
    while read -r key path rest; do
        [[ $key == linux || $key == initrd || $key == efi ]] || continue
        [[ -s $efi$path ]] || { why="$efi$path is missing"; return 1; }
        [[ ! -e /boot/${path##*/} ]] || cmp -s -- "$efi$path" "/boot/${path##*/}" ||
            { why="$efi$path isn't the same as /boot/${path##*/}"; return 1; }
    done < "$1"
}

hook_text() {
    cat << 'EOF'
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
}

# ---------------------------------------------------------------- the steps
#
# plan_x: 0 = there is something to do, $text says what. 1 = already fine. 2 = can't be done, $why says why.
# do_x:   0 = done and checked. 1 = failed and undone, $why says why.

steps=(ssh cron cache zswap swap pacnew debug packages default hook copy image lts grub loader)

plan_ssh() {
    local now
    text='SSH: only your keys can log in, no passwords any more'
    systemctl is-enabled -q sshd 2> /dev/null || return 1
    now=$(sshd -T 2> /dev/null) || { why='the present settings have an error: sudo sshd -t shows it'; return 2; }
    grep -qix 'passwordauthentication yes' <<< "$now" || return 1
    if (( $(ssh-keygen -lf "$home/.ssh/authorized_keys" 2> /dev/null | wc -l) == 0 )); then
        why='there is no valid key in ~/.ssh/authorized_keys, so you would lock yourself out'
        return 2
    fi
    if [[ -n $(journalctl -q -u sshd --since=-90days -g 'Accepted password' -n 1 -o cat 2> /dev/null) ]]; then
        why='someone logged in with a password in the last 90 days. Set up a key on that device first'
        return 2
    fi
}

do_ssh() {
    local file=/etc/ssh/sshd_config.d/10-keys-only.conf
    echo 'PasswordAuthentication no' > "$work/ssh"
    keep "$file" && put "$work/ssh" "$file" || { back "$file"; why="$file couldn't be written"; return 1; }
    if ! run sshd -t || ! sshd -T 2> /dev/null | grep -qix 'passwordauthentication no'; then
        back "$file"
        why='sshd did not accept the new setting'
        return 1
    fi
    run systemctl restart sshd && sleep 1 && systemctl is-active -q sshd && return 0
    back "$file"
    run systemctl restart sshd
    why='sshd did not start with it'
    return 1
}

plan_cron() {
    local plan=/etc/timeshift/timeshift.json number
    number=$(grep -oP '"count_weekly" *: *"\K[0-9]+' "$plan" 2> /dev/null)
    text="Timeshift: weekly snapshots run again, the newest ${number:-few} stay (switches on the service cronie)"
    systemctl is-enabled -q cronie 2> /dev/null && systemctl is-active -q cronie && return 1
    [[ -f /etc/cron.d/timeshift-hourly ]] && grep -qE '"schedule_weekly" *: *"true"' "$plan" && return 0
    why='no weekly snapshots are planned in Timeshift'
    return 2
}

do_cron() {
    run systemctl enable --now cronie && systemctl is-active -q cronie && return 0
    run systemctl disable --now cronie
    why='cronie did not start'
    return 1
}

plan_cache() {
    text='Package cache: remove old package versions once a week, keep 3 of each'
    systemctl is-enabled -q paccache.timer 2> /dev/null && return 1
    return 0
}

do_cache() {
    # The first run is now, which also shows that the job works
    run systemctl start paccache.service && run systemctl enable --now paccache.timer &&
        systemctl is-active -q paccache.timer && return 0
    run systemctl disable --now paccache.timer
    why='the cleaning job did not work'
    return 1
}

zswap=/sys/module/zswap/parameters/enabled
zswap_file=/etc/tmpfiles.d/zswap.conf

plan_zswap() {
    text='Memory: switch off zswap, because zram already compresses the memory and one of them is enough'
    [[ -e $zswap ]] && grep -q zram /proc/swaps || return 1
    [[ -f $zswap_file && $(< "$zswap") == N ]] && return 1
    return 0
}

do_zswap() {
    printf '%s\n' '# zram already compresses the memory. With zswap in front of it, the work is done twice.' \
        "w $zswap - - - - N" > "$work/zswap"
    keep "$zswap_file" && put "$work/zswap" "$zswap_file" && run systemd-tmpfiles --create "$zswap_file" &&
        [[ $(< "$zswap") == N ]] && return 0
    back "$zswap_file"
    why='it could not be switched off'
    return 1
}

swap_file=/etc/sysctl.d/99-swap.conf

plan_swap() {
    text='Memory: switch off an old swappiness line that another file overrides anyway'
    grep -qE '^[[:space:]]*vm\.swappiness' "$swap_file" 2> /dev/null || return 1
    grep -qE '^[[:space:]]*vm\.swappiness' /etc/sysctl.d/99-vm-zram-parameters.conf 2> /dev/null && return 0
    why='nothing overrides it here, so the line may be wanted'
    return 2
}

do_swap() {
    sed -E 's/^[[:space:]]*vm\.swappiness/# Set in 99-vm-zram-parameters.conf: vm.swappiness/' "$swap_file" > "$work/swap"
    keep "$swap_file" && put "$work/swap" "$swap_file" && ! grep -qE '^[[:space:]]*vm\.swappiness' "$swap_file" &&
        return 0
    back "$swap_file"
    why="$swap_file couldn't be changed"
    return 1
}

plan_pacnew() {
    local line action new now file
    sort_out=()
    for line in "${pacnew[@]}"; do
        read -r action new now file <<< "$line"
        [[ -f $file.pacnew && $(checksum "$file.pacnew") == "$new" ]] || continue
        [[ $action == drop || $(checksum "$file") == "$now" ]] || continue
        sort_out+=("$action $file")
    done
    text="Settings files that updates left behind (.pacnew): tidy up ${#sort_out[@]} that were compared"
    (( ${#sort_out[@]} ))
}

do_pacnew() {
    local line action file wrong=()
    for line in "${sort_out[@]}"; do
        read -r action file <<< "$line"
        if ! keep "$file.pacnew" || ! keep "$file"; then wrong+=("$file"); continue; fi
        if [[ $action == drop ]]; then
            rm -f -- "$file.pacnew" || wrong+=("$file")
        elif case $file in
                *.json) python3 -I -m json.tool "$file.pacnew" > /dev/null 2>> "$log" ;;
                *) bash -n "$file.pacnew" 2>> "$log" ;;
            esac && mv -f -- "$file.pacnew" "$file"; then
            :
        else
            back "$file"; back "$file.pacnew"
            wrong+=("$file")
        fi
    done
    (( ${#wrong[@]} )) || return 0
    why="left as they were: ${wrong[*]}"
    return 1
}

debug_file=/etc/makepkg.conf.d/no-debug.conf

# makepkg reads the files in this order, and the last word counts
makes_debug() {
    bash -c 'source /etc/makepkg.conf; for c in /etc/makepkg.conf.d/*.conf; do source "$c"; done
             d=1; for o in "${OPTIONS[@]}"; do [[ $o == debug ]] && d=0; [[ $o == "!debug" ]] && d=1; done
             exit $d' 2> /dev/null
}

plan_debug() {
    text='AUR packages: stop building a second "-debug" package for each of them'
    makes_debug
}

do_debug() {
    printf '%s\n' '#!/hint/bash' '# No second "-debug" package next to each AUR package' 'OPTIONS+=(!debug)' > "$work/debug"
    keep "$debug_file" && put "$work/debug" "$debug_file" && ! makes_debug && return 0
    back "$debug_file"
    why='makepkg would still build them'
    return 1
}

plan_packages() {
    local orphan
    remove=() removed_too=()
    for orphan in $(pacman -Qtdq 2> /dev/null); do
        [[ " ${unneeded[*]} " == *" $orphan "* ]] && remove+=("$orphan")
    done
    (( ${#remove[@]} )) || return 1
    mapfile -t removed_too < <(pacman -Rsp --print-format %n "${remove[@]}" 2> /dev/null | sort)
    text="Packages that nothing needs: remove ${#removed_too[@]}"
    more=${removed_too[*]}
    (( ${#removed_too[@]} >= ${#remove[@]} )) && return 0
    text='Packages that nothing needs: remove them'
    why='pacman could not list them'
    return 2
}

do_packages() {
    run pacman -Rns --noconfirm "${remove[@]}" && [[ -z $(pacman -Qq "${removed_too[@]}" 2> /dev/null) ]] && return 0
    why='pacman refused'
    return 1
}

plan_default() {
    text="Boot menu: name your present entry in full ($main), so that it stays the default"
    efi_ready || return 2
    [[ $(awk '$1 == "default" {print $2}' "$loader") == "$main" ]] && return 1
    return 0
}

do_default() {
    { echo "default $main"; grep -vE '^[[:space:]]*default([[:space:]]|$)' "$loader"; } > "$work/loader.conf"
    keep "$loader" && put "$work/loader.conf" "$loader" && [[ $(default_entry) == "$main" ]] && return 0
    back "$loader"
    why="systemd-boot did not take $main as the default"
    return 1
}

plan_hook() {
    text='Kernel copies: after every update, copy both kernels to the EFI partition and compare the copies'
    efi_ready || return 2
    cmp -s -- "$work/hook" "$hook" && [[ -x $hook && ! -e $old_hook ]] && return 1
    return 0
}

do_hook() {
    keep "$hook" && keep "$old_hook" && bash -n "$work/hook" && put "$work/hook" "$hook" 755 &&
        rm -f -- "$old_hook" && [[ -x $hook ]] && return 0
    back "$hook"
    [[ ! -e $store$old_hook ]] || back "$old_hook"
    why="$hook couldn't be written"
    return 1
}

plan_copy() {
    text='Kernel copies: the EFI partition has another version than /boot. Copy the present one (needed for a reboot)'
    efi_ready || return 1                           # already reported by the step before
    entry_ok "$entries/$main" && return 1
    pair_ok linux || return 2
}

do_copy() {
    if ! cmp -s -- "$work/hook" "$hook"; then why='the step before it has to work first'; return 1; fi
    if run "$hook" /boot/vmlinuz-linux /boot/initramfs-linux.img; then entry_ok "$entries/$main"
    else why=$(tail -n 1 "$log"); return 1; fi
}

plan_image() {
    local line
    text='Start image: add a recovery shell and keyboard drivers. Your present entry gets them with the next update'
    line=$(grep -E '^[[:space:]]*HOOKS=' /etc/mkinitcpio.conf)
    [[ $line == *base* && $line == *keyboard* ]] && return 1
    [[ $line == "$old_hooks" ]] && return 0
    why='the HOOKS line in /etc/mkinitcpio.conf is not the one this script knows'
    return 2
}

# What the first start image has and the second one lacks. Not counted: version numbers of libraries, and drivers
# for devices that aren't connected now. The drivers for the disk always count.
lost_files() {
    local short='s/\.so(\.[0-9]+)+$/.so/' before
    before=$(lsinitcpio "$1" 2> /dev/null | sed -E "$short" | sort -u)
    [[ -n $before ]] || { echo "the list of $1"; return; }
    comm -23 <(echo "$before") <(lsinitcpio "$2" 2> /dev/null | sed -E "$short" | sort -u) |
        awk '!/^usr\/lib\/modules\// || /\/(nvme|nvme-core|vmd|ahci|btrfs|zram|dm-mod)\.ko/'
}

do_image() {
    local kernel image lost
    sed "s/^[[:space:]]*HOOKS=.*/$new_hooks/" /etc/mkinitcpio.conf > "$work/mkinitcpio.conf"
    for kernel in linux linux-lts; do
        image=/boot/initramfs-$kernel.img
        [[ -f /boot/vmlinuz-$kernel && -f $image ]] || continue
        if ! run nice -n 10 mkinitcpio -c "$work/mkinitcpio.conf" -k "/boot/vmlinuz-$kernel" \
            -g "$work/${image##*/}" --nopost; then
            why="the test build for $kernel failed"
            return 1
        fi
        lost=$(lost_files "$image" "$work/${image##*/}")
        [[ -z $lost ]] && continue
        printf 'Missing in the new image for %s:\n%s\n' "$kernel" "$lost" >> "$log"
        why="the test build for $kernel lacks $(wc -l <<< "$lost") files that the present one has"
        return 1
    done
    keep /etc/mkinitcpio.conf && put "$work/mkinitcpio.conf" /etc/mkinitcpio.conf && return 0
    back /etc/mkinitcpio.conf
    why="/etc/mkinitcpio.conf couldn't be changed"
    return 1
}

plan_lts() {
    text='Boot menu: add the LTS kernel as a second entry, in case the newest kernel does not start'
    [[ -f /boot/vmlinuz-linux-lts && -f /boot/initramfs-linux-lts.img ]] || return 1
    efi_ready || return 2
    [[ -f $entries/arch-lts.conf ]] && entry_ok "$entries/arch-lts.conf" && return 1
    return 0
}

do_lts() {
    local image=/boot/initramfs-linux-lts.img tested=$work/initramfs-linux-lts.img new=$work/arch-lts.conf
    if [[ $(default_entry) != "$main" ]]; then why="$main isn't the fixed default, so a new entry could take its place"; return 1; fi
    if ! cmp -s -- "$work/hook" "$hook"; then why='the step "Kernel copies" has to work first'; return 1; fi

    # Use the image that was just tested, if its settings are in place
    if [[ -f $tested ]] && grep -qxF "$new_hooks" /etc/mkinitcpio.conf; then
        keep "$image" && put "$tested" "$image" 600 || { back "$image"; why="$image couldn't be replaced"; return 1; }
    fi
    pair_ok linux-lts || return 1
    keep "$efi/EFI/Arch/vmlinuz-linux-lts" && keep "$efi/EFI/Arch/${image##*/}" || { why='the backup copy failed'; return 1; }
    if ! run "$hook" /boot/vmlinuz-linux-lts "$image"; then why=$(tail -n 1 "$log"); return 1; fi

    # The same entry as the one that works, with the other kernel
    sed -E -e 's/^(title[[:space:]]+).*/\1Arch Linux LTS/' -e 's#/vmlinuz-linux[[:space:]]*$#/vmlinuz-linux-lts#' \
        -e 's#/initramfs-linux\.img#/initramfs-linux-lts.img#' "$entries/$main" > "$new"
    if ! grep -q '/vmlinuz-linux-lts$' "$new" || ! grep -q '/initramfs-linux-lts\.img' "$new"; then
        why="$main looks different than expected"
        return 1
    fi
    entry_ok "$new" || return 1
    add_entry "$new" arch-lts.conf
}

# Adds a checked entry and makes sure that the default is still the same
add_entry() {
    local file=$entries/$2
    keep "$file" && put "$1" "$file" && entry_listed "$2" && [[ $(default_entry) == "$main" ]] && return 0
    back "$file"
    why="systemd-boot did not accept the entry $2"
    return 1
}

plan_grub() {
    text='Boot menu: add GRUB as an entry, to start an older snapshot'
    efi_ready || return 1                           # already reported
    [[ -s $efi/EFI/GRUB/grubx64.efi && ! -f $entries/grub.conf ]]
}

do_grub() {
    if [[ $(default_entry) != "$main" ]]; then why="$main isn't the fixed default, so a new entry could take its place"; return 1; fi
    printf 'title   GRUB (snapshots)\nefi     /EFI/GRUB/grubx64.efi\n' > "$work/grub.conf"
    entry_ok "$work/grub.conf" && add_entry "$work/grub.conf" grub.conf
}

new_loader=/usr/lib/systemd/boot/efi/systemd-bootx64.efi
now_loader=$efi/EFI/systemd/systemd-bootx64.efi

loader_version() { grep -aoP '#### LoaderInfo: systemd-boot \K\S+' "$1" 2> /dev/null | head -n 1; }

plan_loader() {
    local now new state
    efi_ready && [[ -f $new_loader && -f $now_loader ]] || return 1
    now=$(loader_version "$now_loader") new=$(loader_version "$new_loader")
    text="Boot loader: update systemd-boot from ${now:-an unknown version} to $new"
    [[ -n $new && $(vercmp "$new" "${now:-0}") -gt 0 ]] || return 1
    state=$(od -An -t u1 /sys/firmware/efi/efivars/SecureBoot-* 2> /dev/null | awk '{print $NF}')
    [[ ${state:-0} == 1 ]] || return 0
    why='Secure Boot is on, so the new file would need a signature'
    return 2
}

do_loader() {
    local file files=("$now_loader" "$efi/EFI/BOOT/BOOTX64.EFI" "$efi/EFI/systemd/systemd-boot-fallbackx64.efi")
    for file in "${files[@]}"; do keep "$file" || { why="$file couldn't be copied"; return 1; }; done
    # The same command that systemd uses for this
    run bootctl --variables=no --graceful update
    sync -f "$efi"
    cmp -s -- "$new_loader" "$now_loader" && return 0
    for file in "${files[@]}"; do back "$file"; done
    sync -f "$efi"
    why='the new file did not arrive, so the old one is back'
    return 1
}

# ---------------------------------------------------------------- firewall

port_open() { grep -qE "^### tuple ### allow tcp $1 0\.0\.0\.0/0 any 0\.0\.0\.0/0 in" /etc/ufw/user.rules 2> /dev/null; }

# Who else can reach a program on this port now?
port_use() {
    local address
    for address in $(ss -Hltn "sport = :$1" 2> /dev/null | awk '{print $4}'); do
        [[ $address == 127.* || $address == \[::1\]* ]] || { echo 'a program is using it right now'; return; }
    done
    echo 'no other computer can reach anything there right now'
}

ask_ports() {
    local port use
    declare -A uses=(
        [8080]='your Qwen servers (scripts/start-Qwen3-*.sh), to use them from other devices. Calibre goes through SSH and does not need it'
        [8081]='your script start-calibre-acad-server.sh, to read books over the home network'
        [11434]='Ollama, to use it from other devices or from a container'
    )
    close=()
    for port in 8080 8081 11434; do
        port_open "$port" || continue
        (( ${#asked[@]} )) || printf '\nThree ports are a separate question. Each one is open to every network you connect to.\n'
        asked+=("$port")
        printf '\nPort %s is for %s.\nNow: %s.\n' "$port" "${uses[$port]}" "$(port_use "$port")"
        ask "Close port $port?" && close+=("$port")
    done
}

close_port() {
    run ufw delete allow "$1/tcp"
    if port_open "$1"; then
        echo "  ! FAILED: Firewall: close port $1"
        failed+=("Firewall: port $1 is still open")
    else
        echo "  ✓ Firewall: port $1 closed (to open it again: sudo ufw allow $1/tcp)"
        ((++done))
    fi
}

# ---------------------------------------------------------------- is a restart safe now?

reboot_check() {
    local bad=() kernel version driver root entry e
    if ! mountpoint -q "$efi"; then
        bad+=("$efi isn't mounted, so the start files can't be checked")
    elif [[ ! -f $entries/$main ]]; then
        bad+=("the entry $main is missing")
    else
        entry=$(default_entry)
        [[ $entry == "$main" ]] || bad+=("the default entry is ${entry:-unknown}, not $main")
        for e in "$entries"/*.conf; do entry_ok "$e" || bad+=("${e##*/}: $why"); done
        root=$(findmnt -no UUID /)
        grep -qE "^options.*root=UUID=$root( |$)" "$entries/$main" 2> /dev/null || bad+=("$main starts from another disk than the present one")
    fi
    driver=$(pacman -Q nvidia-utils 2> /dev/null | sed -E 's/^\S+ ([0-9]+:)?(.*)-[^-]*$/\2/')
    for kernel in linux linux-lts; do
        [[ -f /boot/vmlinuz-$kernel ]] || continue
        pair_ok "$kernel" || { bad+=("$kernel: $why"); continue; }
        version=$(kernel_version "$kernel")
        [[ -z $driver || $(modinfo -k "$version" -F version nvidia 2> /dev/null) == "$driver" ]] ||
            bad+=("the NVIDIA module $driver is missing for $version: sudo dkms autoinstall -k $version")
    done

    echo
    if (( ${#bad[@]} )); then
        echo "DON'T RESTART YET:"
        printf '  ! %s\n' "${bad[@]}"
        return 1
    fi
    echo "A restart is safe now: $main is the default, the kernels on the EFI partition are the same as in /boot, and"
    echo 'the NVIDIA module is there for each of them.'
    version=$(kernel_version linux)
    [[ $version == "$(uname -r)" ]] || echo "It is also due: $version is installed, but $(uname -r) is still running."
    [[ ! -f $entries/arch-lts.conf ]] || echo 'Hold the space bar while it starts to choose the LTS kernel or GRUB instead.'
}

# ---------------------------------------------------------------- start

(( EUID == 0 )) || die "Run it with sudo: sudo bash $0"
[[ -n ${SUDO_USER:-} && $SUDO_USER != root ]] || die 'Run it with sudo from your own account, not as root. It needs to know whose SSH keys count.'
home=$(getent passwd "$SUDO_USER" | cut -d: -f6)
[[ -d $home ]] || die "The home folder of $SUDO_USER wasn't found."
for tool in timeshift bootctl mkinitcpio lsinitcpio pacman vercmp sshd ssh-keygen findmnt; do
    command -v "$tool" > /dev/null || die "The program $tool is missing."
done
[[ ! -e /var/lib/pacman/db.lck ]] || die 'pacman is running. Try again when it has finished.'
power=(/sys/class/power_supply/*/online)
if (( ${#power[@]} )) && ! cat "${power[@]}" 2> /dev/null | grep -qx 1; then die 'Connect the charger first.'; fi

work=$(mktemp -d /var/tmp/fix-system.XXXXXX) || exit 1
trap 'rm -rf -- "$work"' EXIT
hook_text > "$work/hook"
store=/var/backups/fix-system/$(date +%Y-%m-%d_%H-%M-%S)
log=/dev/null
todo=() texts=() details=() done=0 skipped=() failed=() asked=() why='' text='' more=''

for step in "${steps[@]}"; do
    why='' text='' more=''
    "plan_$step"
    case $? in
        0) todo+=("$step"); texts+=("$text"); details+=("$more") ;;
        2) skipped+=("$text"$'\n    because '"$why") ;;
    esac
done

if (( ${#todo[@]} )); then
    echo 'This will be changed:'
    echo
    for i in "${!todo[@]}"; do
        printf '%3d. %s\n' $((i + 1)) "${texts[i]}"
        [[ -z ${details[i]} ]] || fold -s -w 100 <<< "${details[i]}" | sed 's/^/     /'
    done
    if (( ${#skipped[@]} )); then
        echo
        echo 'This stays as it is:'
        printf '  - %s\n' "${skipped[@]}"
    fi
    echo
    echo 'Not touched: optimus-manager, the NVIDIA modules and the boot entry you use now.'
    echo 'A Timeshift snapshot comes first. If it fails, nothing is changed.'
    echo
    ask 'Do all of this?' || { echo 'Nothing was changed.'; exit 0; }
fi
ask_ports

if (( ${#todo[@]} + ${#close[@]} == 0 )); then
    echo
    echo 'There is nothing left to change.'
    (( ${#skipped[@]} == 0 )) || printf '  - left out: %s\n' "${skipped[@]}"
    reboot_check
    exit
fi

mkdir -p "$store" && chmod 700 /var/backups/fix-system "$store" || die "$store couldn't be created. Nothing was changed."
log=$store/log.txt

echo
echo 'Making the snapshot...'
snapshots() { timeshift --list 2> /dev/null | grep -oE '[0-9]{4}(-[0-9]{2}){2}_[0-9]{2}(-[0-9]{2}){2}' | sort -u; }
before=$(snapshots)
run timeshift --create --scripted --comments 'before fix-system.sh'
snapshot=$(comm -13 <(echo "$before") <(snapshots) | tail -n 1)
[[ -n $snapshot ]] || die "Timeshift made no snapshot, so nothing was changed. Its output: $log"
echo "  ✓ $snapshot"
echo 'Working. The start images take a few seconds each...'

# After Ctrl+C the present step is still finished or undone, then the script ends
stop=
trap 'stop=1' INT TERM
for i in "${!todo[@]}"; do
    [[ -z $stop ]] || { skipped+=("${texts[i]}"$'\n    because you stopped the script'); continue; }
    why=''
    printf '\n======== %s\n' "${texts[i]}" >> "$log"
    if "do_${todo[i]}"; then
        echo "  ✓ ${texts[i]}"
        ((++done))
    else
        echo "  ! FAILED: ${texts[i]}"
        failed+=("${texts[i]}"$'\n    because '"${why:-of an unknown error, see the log}")
    fi
done
for port in "${close[@]}"; do [[ -n $stop ]] || close_port "$port"; done

echo
echo "Done: $done. Left out: ${#skipped[@]}. Failed and undone: ${#failed[@]}."
(( ${#skipped[@]} == 0 )) || printf '  - left out: %s\n' "${skipped[@]}"
(( ${#failed[@]} == 0 )) || printf '  ! failed: %s\n' "${failed[@]}"
echo
echo "The old files and the log: $store"
echo "The snapshot stays until you delete it: sudo timeshift --delete --snapshot $snapshot"
reboot_check
(( ${#failed[@]} == 0 ))
