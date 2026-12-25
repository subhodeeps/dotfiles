#!/usr/bin/env bash
#
# Start, stop and inspect the two servers of the ThinkPad, each in a
# tmux session of its own:
#
#   site     the Jekyll preview of the site, with drafts (port 4000)
#   calibre  the calibre content server, with two libraries (port 8080)
#
# Both listen on 127.0.0.1 only. From the Mac, for both servers or for
# one of them:
#
#   ssh thinkpad scripts/thinkpad-servers.sh start
#   ssh thinkpad scripts/thinkpad-servers.sh start calibre
#   ssh thinkpad scripts/thinkpad-servers.sh restart calibre user
#   ssh thinkpad scripts/thinkpad-servers.sh stop site
#   ssh thinkpad scripts/thinkpad-servers.sh status
#
# Usage: thinkpad-servers.sh ACTION [SERVER] [MODE]
#   ACTION  start, stop, restart, status or log
#   SERVER  site or calibre; without it, the action covers both
#   MODE    how calibre lets us change the libraries: local (changes
#           from this machine, no login) or user (a login)

REPO=/mnt/nvme0/Docs/Notes/just-the-notes
LIBRARIES=(
    /mnt/nvme0/Docs/Calibre_Library/Acad_Library
    /mnt/nvme0/Docs/Calibre_Library/Kindle_Library
)
SITE_PORT=4000
CALIBRE_PORT=8080

# Without an option, calibre serves its libraries read-only. The mode
# local allows changes from this machine without a login, which
# includes the SSH tunnel. The mode user asks for a login; create the
# user once with: calibre-server --manage-users
# The third word of the command overrides this default.
CALIBRE_MODE=local

running() { tmux has-session -t "$1" 2>/dev/null; }

port() { [ "$1" = site ] && echo "$SITE_PORT" || echo "$CALIBRE_PORT"; }

# Whether something accepts connections on a port of this machine
listening() { (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null; }

# Wait up to ten seconds until a server has let go of its port, so that
# a new server does not find the port taken and move to the next one
wait_closed() {
    for _ in $(seq 20); do
        listening "$(port "$1")" || return 0
        sleep 0.5
    done
}

# Wait up to a minute for a server to listen on its port
wait_for() {
    for _ in $(seq 60); do
        if listening "$(port "$1")"; then
            echo "$1: listening on 127.0.0.1:$(port "$1")"
            return
        fi
        sleep 1
    done
    echo "$1: not listening yet, see: $0 log $1"
}

start_site() {
    if running site; then echo "site: already running"; return; fi
    tmux new-session -d -s site -c "$REPO" \
        'bash -c "source .venv/bin/activate && bash tools/run.sh -d"'
    wait_for site
}

start_calibre() {
    if running calibre; then
        echo "calibre: already running, restart it to change the mode"
        return
    fi
    if [ "$CALIBRE_MODE" = user ]; then
        access=--enable-auth
    else
        access=--enable-local-write
    fi
    tmux new-session -d -s calibre "$(printf '%q ' calibre-server \
        --listen-on 127.0.0.1 --port "$CALIBRE_PORT" \
        "$access" "${LIBRARIES[@]}")"
    wait_for calibre
}

stop_site() {
    (cd "$REPO" && bash tools/stop.sh)
    tmux kill-session -t site 2>/dev/null
    wait_closed site
    echo "site: stopped"
}

stop_calibre() {
    tmux kill-session -t calibre 2>/dev/null
    wait_closed calibre
    echo "calibre: stopped"
}

# The mode of the running calibre server, read from its command
mode() {
    local command
    command=$(tmux list-panes -t calibre -F '#{pane_start_command}' \
        2>/dev/null)
    case $command in
        *--enable-auth*)         echo "user" ;;
        *--enable-local-write*)  echo "local" ;;
        *)                       echo "read-only" ;;
    esac
}

status() {
    if running "$1" && listening "$(port "$1")"; then
        extra=""
        if [ "$1" = calibre ]; then extra=", mode $(mode)"; fi
        echo "$1: running, listening on 127.0.0.1:$(port "$1")$extra"
    elif running "$1"; then
        echo "$1: started, but not listening: see $0 log $1"
    else
        echo "$1: not running"
    fi
}

show_log() {
    echo "== $1"
    tmux capture-pane -p -t "$1" 2>/dev/null | grep . | tail -15
}

usage() {
    echo "usage: $0 ACTION [SERVER] [MODE]"
    echo "  ACTION  start, stop, restart, status or log"
    echo "  SERVER  site or calibre; both if left out"
    echo "  MODE    local (changes without a login) or user (a login),"
    echo "          for calibre; the default is $CALIBRE_MODE"
}

action=${1:-status}
case $action in
    start|stop|restart|status|log)  ;;
    help|-h|--help)                 usage; exit 0 ;;
    *)                              usage; exit 1 ;;
esac

case ${2:-all} in
    all)           servers=(site calibre) ;;
    site|calibre)  servers=("$2") ;;
    *)             echo "unknown server: $2"; usage; exit 1 ;;
esac

if [ -n "${3:-}" ]; then
    case $3 in
        local|user)  CALIBRE_MODE=$3 ;;
        *)           echo "unknown mode: $3"; usage; exit 1 ;;
    esac
fi

for server in "${servers[@]}"; do
    case $action in
        start)    "start_$server" ;;
        stop)     "stop_$server" ;;
        restart)  "stop_$server"; "start_$server" ;;
        status)   status "$server" ;;
        log)      show_log "$server" ;;
    esac
done
