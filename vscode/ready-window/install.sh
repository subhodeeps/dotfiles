#!/usr/bin/env bash
# VS Code opens at once: the commands code and code-ready, the service, and the start command of the menu.
#     install.sh            install and switch on
#     install.sh remove     take it away again
set -eu
here=$(dirname "$(realpath "$0")")
share=${XDG_DATA_HOME:-$HOME/.local/share}/code-ready
units=${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user
if [ "${1:-}" = remove ]; then
    systemctl --user disable --now code-ready.service || true
    rm -f ~/.local/bin/code-ready ~/.local/bin/code "$units/code-ready.service"
    rm -rf "$share"
    systemctl --user daemon-reload
    exit
fi
mkdir -p ~/.local/bin "$units" "$share"
cp "$here/keep-window.cjs" "$share/"
install -m 755 "$here/code" "$here/code-ready" "$here/../window-colors/code-window" ~/.local/bin/
cp "$here/code-ready.service" "$units/"
systemctl --user daemon-reload
systemctl --user enable code-ready.service
systemctl --user restart code-ready.service
~/.local/bin/code-ready status
