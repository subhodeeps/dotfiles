#!/usr/bin/env bash
# Installs the preloaded VS Code window: the command code-ready, its service, and the start command of the menu.
#     install.sh            install and switch on
#     install.sh remove     take it away again
set -eu
here=$(dirname "$(realpath "$0")")
units=${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user
if [ "${1:-}" = remove ]; then
    systemctl --user disable --now code-ready.service || true
    rm -f ~/.local/bin/code-ready "$units/code-ready.service"
    systemctl --user daemon-reload
    exit
fi
mkdir -p ~/.local/bin "$units"
install -m 755 "$here/code-ready" "$here/../window-colors/code-window" ~/.local/bin/
cp "$here/code-ready.service" "$units/"
systemctl --user daemon-reload
systemctl --user enable code-ready.service
systemctl --user restart code-ready.service
~/.local/bin/code-ready status
