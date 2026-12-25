#!/usr/bin/env bash
# Finds fixes that an update or a new installation has undone, and sets them again.
#
#     reapply.sh                 show what is missing, change nothing
#     reapply.sh fix             set the missing ones again
#     sudo reapply.sh system     the same for the fixes that belong to the system (boot entries, fingerprint service)
#
# Run it after an update of VS Code, kitty, Mathematica or Krohnkite, and on a new system after copying the dotfiles.
set -u
here=$(dirname "$(realpath "$0")")
dots=$(dirname "$here")
mode=${1:-show}
missing=0

item() { # item TITLE CHECK FIX: both are functions or commands
    if "$2" > /dev/null 2>&1; then
        echo "ok        $1"
    elif [ "$mode" = show ]; then
        echo "MISSING   $1"
        missing=1
    elif $3 > /dev/null 2>&1 && "$2" > /dev/null 2>&1; then
        echo "fixed     $1"
    else
        echo "NOT FIXED $1 ($3)"
        missing=1
    fi
}

if [ "$mode" = system ]; then
    [ "$(id -u)" = 0 ] || { echo "This part needs: sudo $0 system"; exit 1; }
    drop=/etc/systemd/system/fprintd.service.d/stop.conf
    finger() { grep -qx 'TimeoutStopSec=5' "$drop"; }
    finger_fix() { mkdir -p "${drop%/*}" && printf '[Service]\nTimeoutStopSec=5\n' > "$drop" && systemctl daemon-reload; }
    entries=/efi/loader/entries
    order() { ! { [ -f $entries/arch.conf ] && ! grep -q '^sort-key' $entries/arch.conf; } &&
        ! { [ -f $entries/arch-lts.conf ] && ! grep -q '^sort-key' $entries/arch-lts.conf; }; }
    order_fix() {
        local number=1 name
        for name in arch arch-lts; do
            [ -f $entries/$name.conf ] && ! grep -q '^sort-key' $entries/$name.conf && printf '\nsort-key %s\n' $number >> $entries/$name.conf
            number=$((number + 1))
        done
        return 0
    }
    item "Shutdown: wait 5 seconds for the fingerprint service, not 90" finger finger_fix
    unit=/etc/systemd/system/fingerprint-sleep.service
    reader() { cmp -s "$here/fingerprint-sleep.service" $unit && systemctl is-enabled --quiet fingerprint-sleep.service; }
    reader_fix() { install -m 644 "$here/fingerprint-sleep.service" $unit && systemctl daemon-reload && systemctl enable --quiet fingerprint-sleep.service; }
    item "Fingerprint reader: usable again after sleep" reader reader_fix
    item "Boot menu: Arch, then LTS, then GRUB" order order_fix
    if grep -qs 'P15 Gen 1' /sys/class/dmi/id/product_version && [ -f $entries/arch.conf ]; then
        # The Intel driver waits 1 to 2 seconds at each of these connectors, again and again. They lead to no socket
        login() { grep -q '^options .*video=DP-3:d' $entries/arch.conf && grep -q '^options .*video=DP-2:d' $entries/arch.conf; }
        login_fix() {
            local port
            for port in DP-3 DP-2; do sed -i "/video=$port:d/! s/^options .*/& video=$port:d/" $entries/arch.conf; done
        }
        item "Login screen: leave out the dead screen connectors" login login_fix
    fi
    exit $missing
fi
[[ $mode == show || $mode == fix ]] || { sed -n '2,8s/^# \{0,1\}//p' "$0"; exit 1; }
[ "$(id -u)" != 0 ] || { echo "Run this part without sudo."; exit 1; }

apps=~/.local/share/applications
own=/usr/share/applications
settings="$HOME/.config/Code - OSS/User/settings.json"

# VS Code: own extension, start command, menu entry (an update can change the original entry)
code_menu() {
    local version
    version=$(sed -n 's/^ *"version": "\(.*\)",/\1/p' "$dots/vscode/window-colors/package.json")
    cmp -s "$dots/vscode/window-colors/code-window" ~/.local/bin/code-window &&
        [ -f ~/.vscode-oss/extensions/dotfiles.window-colors-"$version"/extension.js ] &&
        [ "$(ls ~/.local/share/window-colors | wc -l)" = 36 ] &&
        cmp -s <(sed -E "s#^Exec=(/usr/bin/)?code(-oss)?#Exec=$HOME/.local/bin/code-window#" $own/code-oss.desktop) $apps/code-oss.desktop
}
# Mathematica: the version number is in its paths, so every new version needs this again
newest() { ls -d /usr/local/Wolfram/Wolfram/*/ 2> /dev/null | sort -V | tail -1 | sed 's#/$##'; }
no_mathematica() { [ -z "$(newest)" ]; }
code_wolfram() { no_mathematica || [ ! -f "$settings" ] || grep -qF "\"wolfram.systemPath\": \"$(newest)\"" "$settings"; }
code_wolfram_fix() { sed -i "s#\"wolfram.systemPath\": \"[^\"]*\"#\"wolfram.systemPath\": \"$(newest)\"#" "$settings"; }
wolfram_entry() { sed 's#^\(Exec=.*/WolframNB\) #\1 -nosplash #' "$1"; }
wolfram_menu() {
    local file
    for file in $own/com.wolfram.Wolfram.*.desktop; do
        [ ! -f "$file" ] || cmp -s <(wolfram_entry "$file") "$apps/${file##*/}" || return 1
    done
    for file in $apps/com.wolfram.Wolfram.*.desktop; do # one of a version that is gone
        [ ! -f "$file" ] || [ -f "$own/${file##*/}" ] || return 1
    done
}
wolfram_menu_fix() {
    local file
    rm -f $apps/com.wolfram.Wolfram.*.desktop
    for file in $own/com.wolfram.Wolfram.*.desktop; do [ -f "$file" ] && wolfram_entry "$file" > "$apps/${file##*/}"; done
    kbuildsycoca6
}
wolfram_kernel() {
    no_mathematica || cmp -s "$dots/vscode/mathematica-kernel/kernel.py" ~/.local/share/jupyter/kernels/mathematica/kernel.py
}
kitty_entry() { sed "s#^Icon=.*#Icon=$HOME/.config/kitty/kitty.app.png#" $own/kitty.desktop; }
kitty_menu() { [ -f ~/.config/kitty/kitty.app.png ] && cmp -s <(kitty_entry) $apps/kitty.desktop; }
kitty_menu_fix() { cp "$dots/kitty/kitty.app.png" ~/.config/kitty/ && kitty_entry > $apps/kitty.desktop && kbuildsycoca6; }
windows() {
    key() { [ "$(kreadconfig6 --file kwinrc --group "$1" --key "$2")" = "$3" ]; }
    key Plugins rememberwindowpositionsEnabled false && key Plugins one-desktopEnabled true &&
        key Script-krohnkite floatingClass '[wolfram],xpad,steam' && key Script-krohnkite tiledWindowsLayer 1 &&
        key Script-krohnkite floatSkipPagerWindows true && [ -d ~/.local/share/kwin/scripts/krohnkite ] &&
        grep -q '^title=Progress$' ~/.config/kwinrulesrc &&
        cmp -s "$here/one-desktop/contents/code/main.js" ~/.local/share/kwin/scripts/one-desktop/contents/code/main.js
}
on() { systemctl --user is-enabled --quiet "$1"; }
speakers() { ! grep -qs 'P15 Gen 1' /sys/class/dmi/id/product_version || { on speaker-output.service && on filter-chain.service &&
    cmp -s <(sed 's#"[^"]*\.irs"#"FILTER"#' ~/.config/pipewire/filter-chain.conf.d/speakers.conf) "$here/speakers/speakers.conf"; }; }
preload() { on preload.service; }
weight=~/.config/systemd/user/kitty-.scope.d/weight.conf
weight() { cmp -s "$here/terminal-weight.conf" "$weight"; }
weight_fix() { mkdir -p "${weight%/*}" && cp "$here/terminal-weight.conf" "$weight" && systemctl --user daemon-reload; }
ready() {
    on code-ready.service && cmp -s "$dots/vscode/ready-window/code-ready" ~/.local/bin/code-ready &&
        cmp -s "$dots/vscode/ready-window/code" ~/.local/bin/code &&
        cmp -s "$dots/vscode/ready-window/keep-window.cjs" ~/.local/share/code-ready/keep-window.cjs
}
ready_apps() { on app-ready@brave.service && on app-ready@zotero.service && cmp -s "$dots/ready_apps/app-ready" ~/.local/bin/app-ready; }
meslo() { fc-list : family | grep -q '^MesloLGS Nerd Font'; }
extensions() { [ ! -d ~/.vscode-oss/extensions ] || python3 -I "$dots/vscode/extensions-off.py" check; }
simpletex() { compgen -G "$HOME/.vscode-oss/extensions/dotfiles.simpletex-*/pdfjs/pdf.min.mjs" && cmp -s "$dots/simpletex/extension.js" ~/.vscode-oss/extensions/dotfiles.simpletex-*/extension.js; }
synctex() { grep -qs -- "-synctex=1" ~/.latexmkrc; }
workflow() { [ "$(kreadconfig6 --file kwinrc --group Plugins --key workflow-logEnabled)" = true ] && cmp -s "$dots/workflow/workflow-log/contents/code/main.js" ~/.local/share/kwin/scripts/workflow-log/contents/code/main.js; }
caffeine() { on keep-caffeine.service; }
battery() { on battery-health.timer; }
types="text/plain text/x-ini application/toml application/yaml application/x-yaml application/json text/x-systemd-unit"
micro_default() { local type; for type in $types; do grep -q "^$type=micro.desktop" ~/.config/mimeapps.list || return 1; done; }
micro_default_fix() { xdg-mime default micro.desktop $types; }

mkdir -p $apps ~/.local/bin
item "VS Code: theme, shades and start command" code_menu "$dots/vscode/window-colors/install.sh"
item "VS Code: closed windows stay loaded" ready "$dots/vscode/ready-window/install.sh"
item "VS Code: font Meslo" meslo "echo Install it with: sudo pacman -S ttf-meslo-nerd"
item "Brave and Zotero: loaded in the background" ready_apps "$dots/ready_apps/install.sh"
item "VS Code: slowest extensions off" extensions "python3 -I $dots/vscode/extensions-off.py"
item "VS Code: path of the newest Mathematica" code_wolfram code_wolfram_fix
item "Mathematica: menu entry without the start picture" wolfram_menu wolfram_menu_fix
item "Mathematica: kernel for .ipynb notebooks" wolfram_kernel "$dots/vscode/mathematica-kernel/install.sh"
item "kitty: icon" kitty_menu kitty_menu_fix
item "Windows: tiling, virtual desktops, window rules (from the next login)" windows "$here/window-settings.sh"
item "Speakers: filter for clearer sound" speakers "$here/speakers/install.sh"
item "First start after a boot: program files in memory" preload "$here/preload.sh install"
item "Windows have priority over programs in a terminal (new terminals)" weight weight_fix
item "LaTeX: PDF and jumps in VS Code (simpletex)" simpletex "$dots/simpletex/install.sh"
item "LaTeX: SyncTeX data from latexmk" synctex "cp $dots/.latexmkrc $HOME/.latexmkrc"
item "Workflow recording (desktops and programs)" workflow "$dots/workflow/workflow.py install"
item "caffeine: keep the screen on after a restart of KDE's power service" caffeine "$dots/utils/keep-caffeine.sh install"
item "Battery: monthly report" battery "/usr/bin/python3 $dots/performance_analysis/battery_health.py install"
item "Config files open in micro" micro_default micro_default_fix
[ -d ~/.vscode-oss/extensions ] && ls ~/.vscode-oss/extensions | grep -q '^wolframresearch.wolfram-' ||
    echo "By hand:  Wolfram's extension for .vsnb: https://github.com/WolframResearch/vscode-wolfram/releases"
[ $missing = 0 ] || { [ "$mode" = show ] && echo "Set them again with: $0 fix"; }
echo "The boot menu and the fingerprint service: sudo $0 system"
exit $missing
