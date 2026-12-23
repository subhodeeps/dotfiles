#!/usr/bin/env bash
# Undo the dimming that KDE leaves on the screen after a sleep.
#
#     utils/fix-brightness.sh            repair it now
#     utils/fix-brightness.sh watch      repair it after each wake-up
#     utils/fix-brightness.sh install    run "watch" as a service of the user, from now on and at each login
#     utils/fix-brightness.sh remove     stop and delete the service
#
# PowerDevil 6.8.3 dims the screen to 30 % when the laptop goes to sleep and does not undo it. The slider then shows
# 100 %, but the panel stays at 30 %. A restart of PowerDevil removes the dimming.
set -u
unit=fix-brightness.service
file="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/$unit"

dimmed() { kscreen-doctor -o 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g' | grep -qE 'dimming to [0-9]{1,2}%'; }

repair() {
    dimmed || { echo 'The screen is not dimmed.'; return; }
    systemctl --user restart plasma-powerdevil.service
    sleep 2
    if dimmed; then echo 'The screen is still dimmed.' >&2; return 1; fi
    echo 'The dimming is removed.'
}

case "${1:-now}" in
    now) repair ;;
    watch)
        gdbus monitor --system --dest org.freedesktop.login1 --object-path /org/freedesktop/login1 |
        while read -r line; do
            # logind sends "true" before the sleep and "false" after it
            [[ $line == *PrepareForSleep*false* ]] && { sleep 5; repair; }
        done ;;
    install)
        mkdir -p "$(dirname "$file")"
        cat > "$file" <<EOF
[Unit]
Description=Undo the dimming of the screen after a sleep
PartOf=graphical-session.target
After=graphical-session.target

[Service]
ExecStart="$(realpath "$0")" watch
Restart=on-failure

[Install]
WantedBy=graphical-session.target
EOF
        systemctl --user daemon-reload && systemctl --user enable --now "$unit" ;;
    remove)
        systemctl --user disable --now "$unit"; rm -f "$file"; systemctl --user daemon-reload ;;
    *) sed -n '2,7s/^# \{0,1\}//p' "$0"; exit 2 ;;
esac
