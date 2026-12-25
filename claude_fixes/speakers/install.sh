#!/usr/bin/env bash
# Clearer sound from the built-in speakers of the ThinkPad P15 Gen 1.
#
#     install.sh [music_detailed | music_balanced | music_warm | voice]
#     install.sh remove
#
# Lenovo corrects these speakers with Dolby software, which only exists for Windows. Without it they sound muffled.
# This adds the output "Speakers (clear)", which applies the same filter with PipeWire. Headphones get no filter.
# The filters were recorded by users of the project below. They have no license, so they are downloaded, not copied here.
set -eu
here=$(dirname "$(realpath "$0")")
name=${1:-music_detailed}
filters=${XDG_DATA_HOME:-$HOME/.local/share}/speaker-filter
config=${XDG_CONFIG_HOME:-$HOME/.config}
part=$config/pipewire/filter-chain.conf.d/speakers.conf
unit=speaker-output.service
source=https://raw.githubusercontent.com/shuhaowu/linux-thinkpad-speaker-improvements/2c8360d4cbfd8bc515ebc4561ce3f29650f59bbe

if [ "$name" = remove ]; then
    systemctl --user disable --now "$unit" 2> /dev/null || true
    rm -rf "$part" "$config/systemd/user/$unit" "$filters" ~/.local/bin/speaker-output
    systemctl --user disable --now filter-chain.service 2> /dev/null || true
    systemctl --user enable pipewire.socket 2> /dev/null || true # "disable" switches this one off too
    systemctl --user daemon-reload
    echo "Removed. The normal output is the default again."
    exit
fi
grep -qs 'P15 Gen 1' /sys/class/dmi/id/product_version || { echo "These filters are only for the ThinkPad P15 Gen 1."; exit 1; }
sum=$(awk -v name="$name.irs" '$2 == name {print $1}' "$here/filters.sha256")
[ -n "$sum" ] || { echo "There is no filter $name. Choose one of:"; awk '{print "  " $2}' "$here/filters.sha256"; exit 1; }

mkdir -p "$filters" "$(dirname "$part")" "$config/systemd/user" ~/.local/bin
file=$filters/$name.irs
echo "$sum  $file" | sha256sum --check --status 2> /dev/null || curl -sSfL -m 30 -o "$file" "$source/ThinkPadP15Gen1/$name.irs"
echo "$sum  $file" | sha256sum --check --quiet
sed "s#FILTER#$file#g" "$here/speakers.conf" > "$part"
install -m 755 "$here/speaker-output" ~/.local/bin/
cp "$here/$unit" "$config/systemd/user/"
systemctl --user daemon-reload
systemctl --user enable filter-chain.service "$unit"
systemctl --user restart filter-chain.service
systemctl --user restart "$unit"
echo "On: Speakers (clear) with the filter $name"
