#!/usr/bin/env bash
# Checks the two graphics cards, and moves this laptop from optimus-manager to plain nvidia-prime.
#
#   ./graphics.sh check         show what works now; changes nothing and needs no password
#   sudo ./graphics.sh switch   turn off optimus-manager's files, but keep the package; then reboot
#   sudo ./graphics.sh undo     put everything back as it was; then reboot
#   sudo ./graphics.sh sleep    let the NVIDIA card switch off when nothing uses it; then reboot
#   sudo ./graphics.sh remove   uninstall optimus-manager, once "switch" has worked for a week
#
# Intel draws the desktop before and after every step.

ROOT="${GRAPHICS_TEST_ROOT:-}"                     # only for testing this script on a copy of the system files
KEEP="$ROOT/var/lib/optimus-manager-off"           # the switched-off files wait here
FILES=(
    /etc/profile.d/optimus-manager.sh              # sends every program to the NVIDIA card
    /etc/sddm.conf.d/20-optimus-manager.conf       # runs its scripts on the login screen
    /etc/X11/xorg.conf.d/10-optimus-manager.conf   # its settings for X11
)
MASK="$ROOT/etc/modprobe.d/optimus-manager.conf"   # hides the file of the same name in /usr/lib, which blocks the NVIDIA driver
UDEV="$ROOT/etc/udev/rules.d/80-nvidia-pm.rules"
PM="$ROOT/etc/modprobe.d/nvidia-pm.conf"
CARD=/sys/bus/pci/devices/0000:01:00.0

die() { echo "$*" >&2; exit 1; }
need_root() { [ -n "$ROOT" ] || [ "$EUID" -eq 0 ] || die "This needs sudo: sudo $0 $1"; }
installed_driver() { pacman -Q nvidia-utils | awk '{sub(/-[^-]*$/, "", $2); print $2}'; }

# The new state only works with a finished driver, so stop here if anything is missing
ready() {
    local want have kernel dir
    [ -d "/usr/lib/modules/$(uname -r)" ] || die "A newer kernel is installed than the one running. Reboot first, then try again. Nothing was changed."
    want=$(installed_driver)
    for dir in /usr/lib/modules/*/; do
        [ -e "$dir/vmlinuz" ] || continue
        kernel=$(basename "$dir")
        have=$(modinfo -k "$kernel" -F version nvidia_drm 2> /dev/null)
        [ "$have" = "$want" ] || die "Kernel $kernel has NVIDIA driver '${have:-none}' instead of $want. Nothing was changed."
    done
    ! systemctl -q is-enabled optimus-manager.service 2> /dev/null || die "optimus-manager.service is on. Switch it off first: sudo systemctl disable optimus-manager"
}

switch() {
    need_root switch
    [ -n "$ROOT" ] || ready
    for f in "${FILES[@]}"; do
        [ -e "$ROOT$f" ] || continue
        mkdir -p "$KEEP$(dirname "$f")" && mv -f "$ROOT$f" "$KEEP$f" || die "Could not move $f. Run undo."
        echo "off: $f"
    done
    ln -sfn /dev/null "$MASK" || die "Could not create $MASK. Run undo."
    echo "off: the block on the NVIDIA driver"
    echo "Now reboot, then run: $0 check"
}

undo() {
    need_root undo
    for f in "${FILES[@]}"; do
        [ -e "$KEEP$f" ] || continue
        mkdir -p "$ROOT$(dirname "$f")" && mv -f "$KEEP$f" "$ROOT$f" && echo "back: $f"
    done
    [ -L "$MASK" ] && rm "$MASK" && echo "back: the block on the NVIDIA driver"
    if [ -e "$UDEV" ] && [ -z "$ROOT" ]; then systemctl disable nvidia-persistenced; fi # "sleep" switched it on
    rm -f "$UDEV" "$PM"
    [ ! -d "$KEEP" ] || find "$KEEP" -type d -empty -delete
    echo "Everything is as it was before. Now reboot."
}

sleep_when_idle() {
    need_root sleep
    [ -L "$MASK" ] || die "Run switch first, reboot, and see that check is all OK."
    mkdir -p "$(dirname "$UDEV")"
    cat > "$UDEV" << 'EOF'
ACTION=="add|bind", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x030000", TEST=="power/control", ATTR{power/control}="auto"
ACTION=="add|bind", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x030200", TEST=="power/control", ATTR{power/control}="auto"
ACTION=="unbind", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x030000", TEST=="power/control", ATTR{power/control}="on"
ACTION=="unbind", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x030200", TEST=="power/control", ATTR{power/control}="on"
EOF
    echo 'options nvidia "NVreg_DynamicPowerManagement=0x02"' > "$PM"
    [ -n "$ROOT" ] || systemctl enable nvidia-persistenced
    echo "Now reboot. To go back: sudo rm $UDEV $PM && sudo systemctl disable nvidia-persistenced"
}

remove() {
    need_root remove
    [ -L "$MASK" ] || die "Run switch first, and use the laptop like that for a week."
    [ -n "$ROOT" ] || pacman -Rns optimus-manager-git || die "Not removed."
    rm -f "$MASK"
    rm -rf "$KEEP"
    # Two leftovers that never did anything, because their names are misspelt
    grep -qs '^DisplaySever' "$ROOT/etc/sddm.conf.d/10-x11.conf" && rm "$ROOT/etc/sddm.conf.d/10-x11.conf"
    rmdir "$ROOT/etc/modeprobe.d" 2> /dev/null
    echo "optimus-manager is gone. Now reboot."
}

check() {
    local plain=(env -u __NV_PRIME_RENDER_OFFLOAD -u __GLX_VENDOR_LIBRARY_NAME -u __VK_LAYER_NV_optimus)
    local loaded want active=() f gl
    say() { printf '%-8s %-26s %s\n' "$1" "$2" "$3"; }
    renderer() { timeout 20 "$@" glxinfo -B 2> /dev/null | sed -n 's/^OpenGL renderer string: //p'; }

    if [ -d "/usr/lib/modules/$(uname -r)" ]; then say OK "Kernel" "$(uname -r)"
    else say REBOOT "Kernel" "a newer one is installed than the running $(uname -r)"; fi

    loaded=$(cat /sys/module/nvidia/version 2> /dev/null); want=$(installed_driver)
    if [ "$loaded" = "$want" ]; then say OK "NVIDIA driver" "$want"
    elif [ -z "$loaded" ]; then say -- "NVIDIA driver" "not loaded yet, $want is installed"
    else say REBOOT "NVIDIA driver" "$loaded is running, but $want is installed"; fi

    gl=$(renderer "${plain[@]}")
    case $gl in *Intel*) say OK "Desktop and programs" "$gl" ;; *) say PROBLEM "Desktop and programs" "${gl:-no graphics from a normal start}" ;; esac

    gl=$(renderer prime-run)
    case $gl in *NVIDIA* | *Quadro* | *RTX*) say OK "prime-run" "$gl" ;; *) say PROBLEM "prime-run" "${gl:-the NVIDIA card gives no graphics}" ;; esac

    if grep -q '^nvidia_drm ' /proc/modules; then say OK "NVIDIA display driver" "loaded"
    else say PROBLEM "NVIDIA display driver" "not loaded"; fi

    if [ -z "$__GLX_VENDOR_LIBRARY_NAME" ]; then say OK "Normal programs" "choose their card themselves"
    else say PROBLEM "Normal programs" "all sent to the NVIDIA card, by /etc/profile.d/optimus-manager.sh"; fi

    for f in "${FILES[@]}"; do [ -e "$f" ] && active+=("$(basename "$f")"); done
    [ -e /usr/lib/modprobe.d/optimus-manager.conf ] && [ ! -L "$MASK" ] && active+=("the block on the NVIDIA driver")
    if [ ${#active[@]} -eq 0 ]; then say OK "optimus-manager" "off or removed"
    else say ACTIVE "optimus-manager" "$(printf '%s, ' "${active[@]}" | sed 's/, $//')"; fi

    case "$(cat $CARD/power/control) $(cat $CARD/power/runtime_status)" in
        "auto suspended") say OK "Card asleep when idle" "yes, it is asleep now" ;;
        "auto "*) say OK "Card asleep when idle" "allowed, but something uses it now" ;;
        *) say -- "Card asleep when idle" "no, it is always on" ;;
    esac
}

case "$1" in
    check | switch | undo | remove) "$1" ;;
    sleep) sleep_when_idle ;;
    *) sed -n '2,10s/^# \{0,1\}//p' "$0"; exit 1 ;;
esac
