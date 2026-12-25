#!/usr/bin/env bash
# Makes the first start of the big programs after a boot as fast as the later ones.
#
#     preload.sh            read their files into memory now, and say how much and how long
#     preload.sh install    do that at every login
#     preload.sh remove     stop doing that
#
# After a boot, every program has to come from the disk first. This reads the files right after the login. No program is
# started or kept running. Linux gives the memory back by itself when something else needs it. About 6 GB, so it does
# nothing on a computer with less than 24 GB of free memory.
set -u
unit=preload.service
file=$HOME/.config/systemd/user/$unit
wolfram=$(ls -d /usr/local/Wolfram/Wolfram/*/ 2> /dev/null | sort -V | tail -1)
electron=$(sed -n 's/^name=\(electron[0-9]*\).*/\1/p' /usr/bin/code 2> /dev/null)
flatpak=/var/lib/flatpak/runtime/org.freedesktop.Platform
places=( # the most used first
    "/usr/lib/${electron:-none}" /usr/lib/code ~/.vscode-oss/extensions ~/.config/"Code - OSS"/CachedData
    /var/lib/flatpak/app/com.brave.Browser "$flatpak" "$flatpak.GL.default"
    /usr/lib/zotero /usr/lib/qt6 /opt/calibre
    "${wolfram}Executables" "${wolfram}Configuration" "${wolfram}SystemFiles"/{FrontEnd,Kernel,Autoload,Fonts,Libraries}
    ~/.local/share/spotify-launcher /opt/sourcegit
)
case ${1:-now} in
now)
    free=$(awk '/MemAvailable/ {print int($2 / 1048576)}' /proc/meminfo)
    [ "$free" -ge 24 ] || { echo "Only $free GB of memory are free, so nothing is read."; exit 0; }
    start=$(date +%s)
    bytes=$(for place in "${places[@]}"; do
        [ -e "$place" ] && find "$place" -xdev -type f -readable -print0 2> /dev/null | xargs -0 -r -n 32 -P 4 cat 2> /dev/null
    done | wc -c)
    echo "$((bytes / 1000000)) MB are in memory, after $(($(date +%s) - start)) seconds."
    ;;
install)
    mkdir -p "$(dirname "$file")"
    cat > "$file" <<UNIT
[Unit]
Description=Read the files of the big programs into memory

[Service]
Type=oneshot
ExecStart=$(realpath "$0")
Nice=10

[Install]
WantedBy=default.target
UNIT
    systemctl --user daemon-reload
    systemctl --user enable "$unit"
    ;;
remove)
    systemctl --user disable "$unit"
    rm -f "$file"
    systemctl --user daemon-reload
    ;;
*) sed -n '2,10s/^# \{0,1\}//p' "$0"; exit 1 ;;
esac
