#!/usr/bin/env bash
# Brave and Zotero, already loaded: the command app-ready, a service for each, and their entries in the menu.
#     install.sh            install and switch on
#     install.sh remove     take it away again
set -eu
here=$(dirname "$(realpath "$0")")
units=${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user
apps=${XDG_DATA_HOME:-$HOME/.local/share}/applications
brave=/var/lib/flatpak/exports/share/applications/com.brave.Browser.desktop
zotero=/usr/share/applications/zotero.desktop
if [ "${1:-}" = remove ]; then
    systemctl --user disable --now app-ready@brave.service app-ready@zotero.service || true
    rm -f ~/.local/bin/app-ready "$units/app-ready@.service" "$apps/${brave##*/}" "$apps/${zotero##*/}"
    systemctl --user daemon-reload
    exit
fi
mkdir -p ~/.local/bin "$units" "$apps"
install -m 755 "$here/app-ready" ~/.local/bin/
cp "$here/app-ready@.service" "$units/"
entry() { # entry FILE NAME: only the first Exec, the one of the icon itself
    [ -f "$1" ] || return 0
    awk -v new="Exec=$HOME/.local/bin/app-ready open $2 %U" '/^Exec=/ && !done {print new; done = 1; next} {print}' "$1" > "$apps/${1##*/}"
}
entry "$brave" brave
entry "$zotero" zotero
kbuildsycoca6 > /dev/null 2>&1 || true
systemctl --user daemon-reload
systemctl --user enable app-ready@brave.service app-ready@zotero.service
systemctl --user restart app-ready@brave.service app-ready@zotero.service
sleep 1
~/.local/bin/app-ready status
