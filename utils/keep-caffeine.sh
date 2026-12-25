#!/usr/bin/env bash
# Keep the screen on while caffeine is on, also after KDE's power service was restarted.
#
#     utils/keep-caffeine.sh            check it now, and repair it if needed
#     utils/keep-caffeine.sh watch      check it each time KDE's power service starts
#     utils/keep-caffeine.sh install    run "watch" as a service of the user, from now on and at each login
#     utils/keep-caffeine.sh remove     stop and delete the service
#
# caffeine asks KDE's power service (PowerDevil) to keep the screen on. A restart of PowerDevil, for example by
# utils/fix-brightness.sh after a sleep, loses that request. caffeine does not notice it: the cup in the tray stays
# full, but the screen turns off. Only a restart of caffeine renews the request. If you gave caffeine a time ("4 hours"),
# that time is lost with the restart, and it stays on until you turn it off.
set -u
unit=keep-caffeine.service
file="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/$unit"
agent=org.kde.Solid.PowerManagement.PolicyAgent

# The connection and the path of caffeine's icon in the tray, for example ":1.33/org/ayatana/NotificationItem/caffeine"
icon() {
    busctl --user get-property org.kde.StatusNotifierWatcher /StatusNotifierWatcher org.kde.StatusNotifierWatcher \
        RegisteredStatusNotifierItems 2>/dev/null | grep -oE '[^" ]+/caffeine' | head -n 1
}
says() { busctl --user get-property "${1%%/*}" "/${1#*/}" org.kde.StatusNotifierItem Title 2>/dev/null; }
kept_on() { qdbus6 --literal "$agent" "/${agent//.//}" "$agent.ListInhibitions" 2>/dev/null | grep -q '"Caffeine"'; }

repair() {
    local item text pid option=()
    item=$(icon); [ -n "$item" ] || { echo 'caffeine is not running.'; return; }
    text=$(says "$item"); [[ $text == *preventing* ]] || { echo 'caffeine is off.'; return; }
    kept_on && { echo 'caffeine is on, and KDE keeps the screen on.'; return; }

    # "manually" means that you turned it on. Otherwise a video or a full screen did, and caffeine sees that by itself.
    [[ $text == *manually* ]] && option=(-a)
    pid=$(busctl --user status "${item%%/*}" 2>/dev/null | sed -n 's/^PID=//p')
    [ -n "$pid" ] && kill "$pid" && for _ in {1..50}; do kill -0 "$pid" 2>/dev/null || break; sleep 0.1; done
    systemd-run --user --quiet --collect --slice=app.slice --unit="app-caffeine@$(tr -d - < /proc/sys/kernel/random/uuid)" \
        --property=PartOf=graphical-session.target caffeine start "${option[@]}"
    for _ in {1..20}; do kept_on && { echo 'KDE had lost the request of caffeine. It is renewed.'; return; }; sleep 0.5; done
    echo 'caffeine runs again, but KDE does not list its request.' >&2; return 1
}

case "${1:-now}" in
    now) repair ;;
    watch)
        # gdbus prints "is owned by" at the start and each time PowerDevil starts again
        gdbus monitor --session --dest "$agent" --object-path "/${agent//.//}" |
        while read -r line; do
            [[ $line == *'is owned by'* ]] && { sleep 3; repair; }
        done ;;
    install)
        mkdir -p "$(dirname "$file")"
        cat > "$file" <<EOF
[Unit]
Description=Renew the request of caffeine when the power service of KDE restarts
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
