#!/usr/bin/env bash
# The window settings from 25 December 2026. They count from the next login: a reload would leave a second copy of the
# tiling script running, with the old settings.
set -eu
here=$(dirname "$(realpath "$0")")
kwin() { kwriteconfig6 --file kwinrc --group "$1" --key "$2" "$3"; }
rule() { # rule ID KEY=VALUE...
    local id=$1 pair order
    shift
    for pair; do kwriteconfig6 --file kwinrulesrc --group "$id" --key "${pair%%=*}" "${pair#*=}"; done
    order=$(kreadconfig6 --file kwinrulesrc --group General --key Order)
    [[ ,$order, == *,$id,* ]] || kwriteconfig6 --file kwinrulesrc --group General --key Order "${order:+$order,}$id"
}

# This add-on opened windows minimised and on another desktop, because it restored their last state. Tiling replaces it.
kwin Plugins rememberwindowpositionsEnabled false

# A click in the taskbar goes to the desktop of the window. An icon with several windows shows a preview of each
scripts=${XDG_DATA_HOME:-$HOME/.local/share}/kwin/scripts
mkdir -p "$scripts"
rm -rf "$scripts/one-desktop"
kwin Windows ActivationDesktopPolicy SwitchToOtherDesktop
qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript '
    for (const panel of panels()) for (const part of panel.widgets()) if (part.type == "org.kde.plasma.icontasks") {
        part.currentConfigGroup = ["General"];
        part.writeConfig("groupedTaskVisualization", 1);
    }' > /dev/null || echo "The taskbar was not changed: Plasma is not running."

# Krohnkite. [name] means "contains". Meta+F tiles a single window of these programs anyway.
kwin Script-krohnkite floatingClass '[wolfram],xpad,steam'
kwin Script-krohnkite floatingTitle 'Picture in picture,Picture-in-picture,Picture-in-Picture'
# 1 = normal. The default keeps tiled windows below all others, so a folder opened behind the screenshot window.
kwin Script-krohnkite tiledWindowsLayer 1
kwin Script-krohnkite floatedWindowsLayer 1

# Small windows that belong to a tiled program. "Skip pager" is the sign for Krohnkite to leave them alone.
kwin Script-krohnkite floatSkipPagerWindows true
small=(wmclassmatch=1 titlematch=1 skippager=true skippagerrule=2 skiptaskbar=true skiptaskbarrule=2)
rule 6f1c1d5e-6a39-4b0c-9a55-2f0f3f6c7a01 'Description=Zotero: do not tile the messages of extensions' \
    wmclass=Zotero title=Progress "${small[@]}" fsplevel=4 fsplevelrule=2 # does not take the keyboard either
rule 6f1c1d5e-6a39-4b0c-9a55-2f0f3f6c7a02 'Description=calibre: do not tile the start picture' \
    wmclass=calibre-gui title=calibre "${small[@]}"
echo "Done. Log out and in again, or restart."
