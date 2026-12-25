#!/usr/bin/env bash
# An invisible desktop for tests: its own KWin with a copy of your window and tiling settings, its own message bus and
# files. Your real desktop doesn't notice it.
#
#     test-desktop.sh start
#     test-desktop.sh run COMMAND...       starts a program in it
#     test-desktop.sh stop                 ends it with everything that runs in it
set -eu
export N=${TEST_DESKTOP:-/run/user/$UID/test-desktop}
settings=(XDG_CONFIG_HOME="$N/cfg" XDG_DATA_HOME="$N/data" XDG_CACHE_HOME="$N/cache" XDG_STATE_HOME="$N/state")

case ${1:-} in
start)
    [ ! -e "$N/pid" ] || { echo "It is already running."; exit 1; }
    mkdir -p "$N"/{rt,cfg,data/kwin,cache,state}
    chmod 700 "$N/rt"
    cp ~/.config/{kwinrc,kwinrulesrc,kdeglobals} "$N/cfg/" 2> /dev/null || true
    cp -r ~/.local/share/kwin/scripts "$N/data/kwin/" 2> /dev/null || true
    # Draw on the Intel card, like the real desktop. It would take the NVIDIA card, which falsifies start times
    node=$(realpath /dev/dri/by-path/pci-0000:00:02.0-render)
    setsid nohup env -u DISPLAY -u WAYLAND_DISPLAY "${settings[@]}" XDG_RUNTIME_DIR="$N/rt" XDG_CURRENT_DESKTOP=KDE \
        KWIN_RENDER_NODES="$node" \
        KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1 \
        dbus-run-session -- bash "$(realpath "$0")" inside > "$N/log" 2>&1 < /dev/null &
    echo $! > "$N/pid"
    for _ in {1..50}; do [ -s "$N/display" ] && break; sleep 0.2; done
    [ -s "$N/display" ] && echo "The test desktop runs." || { echo "It didn't start, see $N/log"; exit 1; }
    ;;
inside)
    echo "$DBUS_SESSION_BUS_ADDRESS" > "$N/bus"
    exec kwin_wayland --virtual --width 1920 --height 1080 --no-lockscreen --no-global-shortcuts --socket test-0 \
        --xwayland --exit-with-session "$(realpath "$0")"
    ;;
run)
    shift
    exec env -u XDG_CONFIG_HOME -u XDG_DATA_HOME -u XDG_CACHE_HOME -u XDG_STATE_HOME XDG_RUNTIME_DIR="$N/rt" \
        WAYLAND_DISPLAY=test-0 DISPLAY="$(cat "$N/display")" DBUS_SESSION_BUS_ADDRESS="$(cat "$N/bus")" "$@"
    ;;
stop)
    [ -e "$N/pid" ] || { echo "It isn't running."; exit 0; }
    kill -- "-$(cat "$N/pid")" 2> /dev/null || true
    sleep 1
    kill -KILL -- "-$(cat "$N/pid")" 2> /dev/null || true
    rm -rf "$N"
    echo "Stopped."
    ;;
"") # KWin calls this script without a word when it is ready
    [ -n "${DISPLAY:-}" ] && [ -d "$N/rt" ] && [ ! -e "$N/display" ] || { sed -n '2,8s/^# \{0,1\}//p' "$0"; exit 1; }
    dbus-update-activation-environment WAYLAND_DISPLAY=test-0 DISPLAY XDG_CURRENT_DESKTOP XDG_RUNTIME_DIR
    echo "$DISPLAY" > "$N/display"
    exec sleep infinity
    ;;
esac
