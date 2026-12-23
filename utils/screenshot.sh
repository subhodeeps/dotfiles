#!/usr/bin/env bash
# Take the pictures of the README in KDE: Kitty with the wallpaper around it. The task bar is hidden meanwhile.
#
#     utils/screenshot.sh desktop PICTURE FOLDER LISTING IMAGE COMMAND...
#     utils/screenshot.sh latex PICTURE THEME FILE.tex LINE
#
# desktop   four windows: Fastfetch, a listing with an image below it, commands at the prompt in FOLDER, and
#           MONITOR (default nvtop). The picture is taken WAIT seconds (default 20) after the last command, which may
#           still be running. The lines in FIRST, if there are any, are typed in the first window in place of Fastfetch.
# latex     one window: FILE.tex at LINE in micro, a formula at the prompt, and page 2 of FILE.pdf in bookokrat with THEME.
#
# FONT sets the font size, GAP the space around and between the windows in pixels (default 14). All windows close at
# the end. Example:
#     utils/screenshot.sh latex screenshot/latex_snow.png Snow paper.tex 140
set -eu
usage() { sed -n '2,15s/^# \{0,1\}//p' "$0"; exit 2; }
[ $# -ge 5 ] || usage
mode=$1; picture=$(realpath "$2"); shift 2
case $mode in desktop | latex) ;; *) usage ;; esac

# The script also runs over SSH, so it asks systemd for the display of the session.
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$UID}"
export DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-unix:path=$XDG_RUNTIME_DIR/bus}" QT_QPA_PLATFORM=wayland
WAYLAND_DISPLAY=$(systemctl --user show-environment | sed -n 's/^WAYLAND_DISPLAY=//p'); export WAYLAND_DISPLAY
if [ "$(qdbus6 org.freedesktop.ScreenSaver /ScreenSaver GetActive)" = true ]; then echo 'The screen is locked.' >&2; exit 1; fi

unit=screenshot-$$; socket=$XDG_RUNTIME_DIR/$unit; home=$(mktemp -d)
panels() { qdbus6 org.kde.plasmashell /PlasmaShell evaluateScript "$1"; }
hiding=$(panels 'print(panels().map(p => p.hiding).join(" "))')
desktop=$(qdbus6 org.kde.KWin /VirtualDesktopManager current)
finish() {
    systemctl --user stop "$unit" 2>/dev/null || true
    panels "const old = '$hiding'.split(' '); panels().forEach((p, i) => p.hiding = old[i])" >/dev/null
    qdbus6 org.kde.KWin /VirtualDesktopManager org.freedesktop.DBus.Properties.Set org.kde.KWin.VirtualDesktopManager current "$desktop" >/dev/null
    rm -rf "$socket"* "$home"
}
trap finish EXIT
k() { kitty @ --to "unix:$(ls -d "$socket"* | head -1)" "$@"; }

# Run JavaScript in KWin. There find(n) is window n, whose title is "screenshot-PID n".
kwin() {
    echo "const find = n => workspace.windowList().find(w => w.caption == '$unit ' + n); $1" > "$home/kwin.js"
    id=$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript "$home/kwin.js" "$unit")
    qdbus6 org.kde.KWin "/Scripting/Script$id" org.kde.kwin.Script.run
    sleep 0.2
    qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript "$unit" >/dev/null
}

# Stop if the four windows do not form an even grid.
check() {
    k ls | python3 -c 'import json, sys
size = {w["id"]: (w["columns"], w["lines"]) for o in json.load(sys.stdin) for t in o["tabs"] for w in t["windows"]}
if len(size) != 4 or size[1] != size[3] or size[2] != size[4] or size[1][0] != size[2][0]: sys.exit(f"The windows are not in a grid: {size}")'
}

# start FONT_SIZE FOLDER PROGRAM...    opens window 1; each program waits for the file "go", when its window has its size
start() {
    size=$1; folder=$2; shift 2
    systemd-run --user --quiet --collect --unit="$unit" kitty --title "$unit 1" --listen-on "unix:$socket" \
        -o font_size="${FONT:-$size}" -o inactive_text_alpha=1 -d "$folder" "${wait[@]}" "$@"
    sleep 1.2
}
wait=(sh -c "until [ -e $home/go ]; do sleep 0.1; done; exec \"\$@\"" sh)

# release N    takes window N out of the tiling of Krohnkite
release() {
    for _ in 1 2 3 4 5 6 7 8 9 10; do                # the shortcut below acts on the window that has the focus
        kwin "workspace.activeWindow = find($1)"
        [ "$(k ls | python3 -c 'import json, sys
print(*[w["id"] for o in json.load(sys.stdin) if o["is_focused"] for t in o["tabs"] for w in t["windows"]])')" = "$1" ] && break
    done
    qdbus6 org.kde.kglobalaccel /component/kwin invokeShortcut KrohnkiteToggleFloat
    sleep 0.2
}

# place N COLUMN TOP BOTTOM    puts window N in a column (0: left, 1: right, 2: both), between two fractions of the height
place() {
    kwin "const w = find($1), s = workspace.clientArea(KWin.ScreenArea, w), g = ${GAP:-14}, half = (s.width - 3 * g) / 2;
        w.frameGeometry = { x: s.x + g + ($2 == 1 ? half + g : 0), y: s.y + g + Math.round($3 * (s.height - g)),
            width: $2 == 2 ? s.width - 2 * g : half, height: Math.round(($4 - $3) * (s.height - g)) - g };"
}

desktop() {
    folder=$(realpath "$1"); listing=$2; image=$3; shift 3
    start 9 "$folder" env HISTFILE=/dev/null zsh
    new() { n=$1; shift; k launch --type=os-window --os-window-title "$unit $n" --cwd="$folder" "$@"; sleep 0.4; }
    new 2 --title "$listing" --env IMAGE="$image" --env LISTING="$listing --color always --icon always" "${wait[@]}" zsh -fc '
        text=$(eval $LISTING); print -r -- $text; n=${#${(f)text}}; size=($(stty size))
        kitten icat --scale-up --place ${size[2]}x$((size[1] - n - 1))@0x$((n + 1)) $IMAGE; print -n "\e[?25l"; read -sk1' >/dev/null
    new 3 --env HISTFILE=/dev/null "${wait[@]}" zsh > "$home/prompt"
    new 4 --title "${MONITOR:-nvtop}" "${wait[@]}" zsh -ic "${MONITOR:-nvtop}" >/dev/null
    for n in 1 2 3 4; do release $n; done            # all of them first: Krohnkite resizes the others each time
    place 1 0 0 0.58; place 2 0 0.58 1; place 3 1 0 0.58; place 4 1 0.58 1
    kwin 'workspace.activeWindow = find(1)'
    sleep 0.3; check
    touch "$home/go"; sleep 1.2
    prompt=$(cat "$home/prompt")
    enter() { k send-text --match "id:$1" "${2//\\/\\\\}\r"; sleep "$3"; }      # kitty reads \\ as one backslash
    enter "$prompt" ' clear' 0.5
    if [ -n "${FIRST:-}" ]; then
        enter 1 ' clear' 0.5
        while IFS= read -r line; do enter 1 "$line" 0.8; done <<< "$FIRST"
    fi
    for command in "$@"; do enter "$prompt" "$command" 1.2; done
    sleep "${WAIT:-20}"
}

latex() {
    theme=$1; tex=$(realpath "$2"); line=$3; folder=$(dirname "$tex"); pdf=${tex%.tex}.pdf
    # bookokrat gets a copy of the settings with the other theme
    mkdir -p "$home/.config/bookokrat"; cp ~/.config/bookokrat/keybindings.toml "$home/.config/bookokrat/"
    sed "s/^theme: .*/theme: \"$theme\"/" ~/.config/bookokrat/config.yaml > "$home/.config/bookokrat/config.yaml"
    start 12 "$folder" micro -backup false -colorscheme simple -softwrap true -wordwrap true "+$line" "$(basename "$tex")"
    release 1; place 1 2 0 1; k set-window-title --match id:1 micro
    touch "$home/go"; k goto-layout splits
    book=$(k launch --location=vsplit --spacing=padding=0 --title "$(basename "$pdf")" \
        env HOME="$home" XDG_CONFIG_HOME="$home/.config" ~/.local/bin/bookokrat --zen-mode "$pdf")
    k focus-window --match id:1
    prompt=$(k launch --location=hsplit --bias=34 --cwd="$folder" --env HISTFILE=/dev/null)
    sleep 0.8
    k send-text --match "id:$prompt" '$$V(r) = \\frac{L^2}{r^2}\\left(1-\\frac{2M}{r}\\right)$$\r'
    sleep 0.8
    k send-text --match "id:$book" l
    k focus-window --match "id:$book"
    sleep 1.6
}

panels 'panels().forEach(p => p.hiding = "autohide")' >/dev/null
# Go to an empty virtual desktop, if there is one, so that no other window is in the picture.
kwin 'const used = d => workspace.windowList().some(w => w.normalWindow && !w.minimized && (w.onAllDesktops || w.desktops.includes(d)));
    const free = workspace.desktops.find(d => !used(d));
    if (used(workspace.currentDesktop) && free) workspace.currentDesktop = free;'
sleep 0.5
"$mode" "$@"
spectacle -b -n -f -o "$picture"
sleep 1
echo "$picture"
