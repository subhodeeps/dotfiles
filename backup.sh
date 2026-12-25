#!/bin/bash

# Define the backup directory
BACKUP_DIR=~/dotfiles
mkdir -p "$BACKUP_DIR"

# Scratch/staging directory — kept out of git via .gitignore (see below)
TMP_DIR="$BACKUP_DIR/tmp"
mkdir -p "$TMP_DIR"

# --- HELPER FUNCTIONS FOR USER FILES ---
backup_file() {
    local src="$1"
    local dest="$2"
    local name="${3:-$(basename "$src")}"
    
    if [ -f "$src" ]; then
        mkdir -p "$(dirname "$dest")"
        cp "$src" "$dest"
        echo "✓ Copied $name"
    else
        echo "! Skipping $name (File not found)"
    fi
}

backup_dir() {
    local src="$1"
    local dest="$2"
    local name="${3:-$(basename "$src")}"
    
    if [ -d "$src" ]; then
        mkdir -p "$dest"
        rm -rf "$dest/$(basename "$src")"
        cp -r "$src" "$dest"
        # Remove nested .git folders, otherwise git stores them as empty gitlinks
        find "$dest/$(basename "$src")" -name .git -prune -exec rm -rf {} + 2>/dev/null
        echo "✓ Copied $name config"
    else
        echo "! Skipping $name (Directory not found)"
    fi
}

# Addresses in a home network (192.168.x.x, 10.x.x.x, 172.16-31.x.x) and in Tailscale (100.64-127.x.x).
# Those that end in 0 are the name of a whole network, so they don't count.
HOME_NET='\b(192\.168|10\.[0-9]{1,3}|172\.(1[6-9]|2[0-9]|3[01])|100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7]))\.[0-9]{1,3}\.[1-9][0-9]{0,2}\b'

# Copies a text file without its private lines or values, because this folder goes to GitHub.
# The last argument has the sed commands that take them out.
backup_clean() {
    local src="$1"
    local dest="$2"
    local name="$3"
    local filter="$4"

    if [ ! -f "$src" ]; then
        echo "! Skipping $name (File not found)"
    elif mkdir -p "$(dirname "$dest")" && sed -E "$filter" "$src" > "$dest"; then
        echo "✓ Copied $name without its private values"
    else
        rm -f "$dest"
        echo "! Skipping $name (The private values could not be taken out)"
    fi
}

# Last check, because this folder goes to GitHub. It shows where to look, but not the values.
check_private() {
    local mail pattern files hits
    mail=$(git config --global user.email)
    pattern='-----BEGIN [A-Z ]*PRIVATE KEY'
    pattern+='|\b(gh[pousr]_|github_pat_|glpat-|hf_|sk-|tskey-|xox[abprs]-)[A-Za-z0-9_-]{16,}'
    pattern+='|(token|secret|password|passwd|api_?key)["'"'"' ]*[:=,]["'"'"' ]*[A-Za-z0-9_/+-]{20,}'
    pattern+="|$HOME_NET|\\b([0-9a-f]{2}:){5}[0-9a-f]{2}\\b"

    echo "Looking for private data in $BACKUP_DIR..."
    # All files that git would push. The version numbers in the package lists look like addresses, so not those.
    mapfile -d '' -t files < <(cd "$BACKUP_DIR" && git ls-files -coz --exclude-standard -- . ':!*requirements*.txt' ':!*Manifest.toml')
    if [ ${#files[@]} -eq 0 ] || ! printf '192.168.%s' 1.1 | grep -qiE -e "$pattern"; then
        echo "! The check does not work here, so look through the changes yourself before you push"
        return
    fi
    hits=$(cd "$BACKUP_DIR" && printf '%s\0' "${files[@]}" | xargs -0 bash -c '
            grep -nHIiE -e "$1" -- "${@:4}"
            [ -z "$2" ] || grep -nHIiF -e "$2" -- "${@:4}"
            grep -nHIwF -e "$3" -- "${@:4}"' _ "$pattern" "$mail" "$(uname -n)" 2>/dev/null | cut -d: -f1,2 | sort -u)

    if [ -n "$hits" ]; then
        echo "! LOOK AT THESE LINES BEFORE YOU PUSH. Each could be a token, password, key, address, or your mail or host name:"
        sed 's/^/    /' <<< "$hits"
    else
        echo "✓ Found no token, password, key, address, mail address or host name"
    fi
}

# --- HELPER FUNCTIONS FOR SYSTEM FILES (Requires sudo) ---
sys_backup_file() {
    local src="$1"
    local dest="$2"
    local name="${3:-$(basename "$src")}"
    
    if sudo test -f "$src"; then
        mkdir -p "$(dirname "$dest")"
        sudo cp "$src" "$dest"
        echo "✓ Copied $name"
    else
        echo "! Skipping $name (File not found)"
    fi
}

sys_backup_dir() {
    local src="$1"
    local dest="$2"
    local name="${3:-$(basename "$src")}"
    
    if sudo test -d "$src"; then
        rm -rf "$dest/$(basename "$src")"
        sudo cp -r "$src" "$dest"
        echo "✓ Copied $name config"
    else
        echo "! Skipping $name (Directory not found)"
    fi
}
# Files from /etc that keep their full path: system-configs/etc/...
sys_backup_etc() {
    local src
    for src in "$@"; do
        if sudo test -f "$src"; then
            mkdir -p "$SYS_DIR$(dirname "$src")"
            sudo cp "$src" "$SYS_DIR$src"
            echo "✓ Copied $src"
        else
            echo "  - No $src"
        fi
    done
}
# ------------------------

echo "Starting User Dotfiles Backup..."

# Zsh
backup_file ~/.zshrc "$BACKUP_DIR/" ".zshrc"

# Powerlevel10k prompt, bash, and the options for building packages
backup_file ~/.p10k.zsh "$BACKUP_DIR/" ".p10k.zsh"
backup_file ~/.bashrc "$BACKUP_DIR/" ".bashrc"
backup_file ~/.latexmkrc "$BACKUP_DIR/" ".latexmkrc"
backup_file ~/.makepkg.conf "$BACKUP_DIR/" ".makepkg.conf"

# Git, without your mail address
backup_clean ~/.gitconfig "$BACKUP_DIR/.gitconfig" ".gitconfig" \
    's/^([[:space:]]*)email[[:space:]]*=.*/\1# The mail address is left out. Set it with: git config --global user.email <address>/'

# Starship
backup_file ~/.config/starship.toml "$BACKUP_DIR/" "starship.toml"

# Kitty 
backup_dir ~/.config/kitty "$BACKUP_DIR" "kitty"

# btop, micro and bookokrat: only the settings, not the buffers and the history
backup_file ~/.config/btop/btop.conf "$BACKUP_DIR/btop/btop.conf" "btop.conf"
backup_file ~/.config/btop/themes/spacemacs.theme "$BACKUP_DIR/btop/themes/spacemacs.theme" "btop theme"
backup_file ~/.config/micro/init.lua "$BACKUP_DIR/micro/init.lua" "micro init.lua"
backup_file ~/.config/micro/bindings.json "$BACKUP_DIR/micro/bindings.json" "micro bindings.json"
backup_file ~/.config/bookokrat/config.yaml "$BACKUP_DIR/bookokrat/config.yaml" "bookokrat config.yaml"
backup_file ~/.config/bookokrat/keybindings.toml "$BACKUP_DIR/bookokrat/keybindings.toml" "bookokrat keybindings.toml"

# Fastfetch
backup_dir ~/.config/fastfetch "$BACKUP_DIR" "fastfetch"

# KDE Global Shortcuts (for Krohnkite)
backup_file ~/.config/kglobalshortcutsrc "$BACKUP_DIR/" "kglobalshortcutsrc (Krohnkite shortcuts)"

# KDE Window Manager (Krohnkite rules)
backup_file ~/.config/kwinrc "$BACKUP_DIR/" "kwinrc"

# KDE: panel, theme, window rules, lock screen, notifications, mouse, touchpad, Konsole
KDE_DIR="$BACKUP_DIR/kde"
rm -rf "$KDE_DIR"
for f in plasma-org.kde.plasma.desktop-appletsrc plasmashellrc plasmanotifyrc kdeglobals kwinrulesrc kscreenlockerrc \
    ksplashrc ksmserverrc kcminputrc touchpadxlibinputrc baloofilerc dolphinrc konsolerc; do
    backup_file ~/.config/"$f" "$KDE_DIR/$f"
done
# Without the lists of the wallpapers and screenshots that you used last
backup_clean ~/.config/plasmarc "$KDE_DIR/plasmarc" "plasmarc" '/^usersWallpapers=/d'
backup_clean ~/.config/spectaclerc "$KDE_DIR/spectaclerc" "spectaclerc" '/^last.*Location=/d'
backup_file ~/.config/apdatifier/config.conf "$KDE_DIR/apdatifier/config.conf" "apdatifier (update widget)"
backup_dir ~/.local/share/konsole "$KDE_DIR" "Konsole profile and colors"
# Names of the add-ons from the KDE store. The panel needs its widgets.
(cd ~/.local/share && find plasma/plasmoids plasma/look-and-feel kwin/scripts -mindepth 1 -maxdepth 1 -type d 2>/dev/null) |
    sort > "$KDE_DIR/addons.txt"
echo "✓ Generated kde/addons.txt"

# Your own services and timers, and a list of what is switched on
rm -rf "$BACKUP_DIR/systemd"
mkdir -p "$BACKUP_DIR/systemd/user"
mapfile -t UNITS < <(find ~/.config/systemd/user -type f -printf '%P\n' 2>/dev/null | sort)
for f in "${UNITS[@]}"; do
    backup_file ~/.config/systemd/user/"$f" "$BACKUP_DIR/systemd/user/$f" "user service $f"
done
systemctl --user list-unit-files --state=enabled --no-legend 2>/dev/null | awk '{print $1}' > "$BACKUP_DIR/systemd/user-enabled.txt"
echo "✓ Generated systemd/user-enabled.txt"

# Remote access: only the settings of Sunshine. Its other files are the password, the keys and the paired devices.
backup_file ~/.local/bin/remote-mode "$BACKUP_DIR/bin/remote-mode" "remote-mode"
backup_clean ~/.config/sunshine/sunshine.conf "$BACKUP_DIR/sunshine/sunshine.conf" "sunshine.conf" "s/$HOME_NET/YOUR-ADDRESS/g"
backup_file ~/.config/sunshine/apps.json "$BACKUP_DIR/sunshine/apps.json" "Sunshine apps.json"

# Pet (Command Snippet Manager) — config.toml + snippet.toml 
backup_dir ~/.config/pet "$BACKUP_DIR" "pet (config & snippets)"

# User Scripts Directory
backup_dir ~/scripts "$BACKUP_DIR" "scripts"
# Addresses in your home network stay out of the copy
grep -rlIE "$HOME_NET" "$BACKUP_DIR/scripts" 2>/dev/null | while read -r f; do
    sed -i -E "s/$HOME_NET/YOUR-ADDRESS/g" "$f"
    echo "  - ${f#"$BACKUP_DIR"/}: the copy has YOUR-ADDRESS instead of a home network address"
done

# VS Code: Arch's own build, "Code - OSS". (Microsoft's build from the AUR uses ~/.config/Code and ~/.vscode instead.)
echo "Backing up VS Code..."
CODE_USER="$HOME/.config/Code - OSS/User"

backup_file "$CODE_USER/settings.json" "$BACKUP_DIR/vscode/settings.json" "VS Code settings"
backup_file "$CODE_USER/keybindings.json" "$BACKUP_DIR/vscode/keybindings.json" "VS Code keybindings"

# Start options, without the ID that VS Code generated for this computer
if [ -f ~/.vscode-oss/argv.json ]; then
    mkdir -p "$BACKUP_DIR/vscode"
    grep -v '"crash-reporter-id"' ~/.vscode-oss/argv.json > "$BACKUP_DIR/vscode/argv.json"
    echo "✓ Copied VS Code argv.json"
fi

# Your own snippets, if there are any
if [ -n "$(command ls -A "$CODE_USER/snippets" 2>/dev/null)" ]; then
    backup_dir "$CODE_USER/snippets" "$BACKUP_DIR/vscode" "VS Code snippets"
fi

# Installed extensions
if command -v code >/dev/null; then
    EXTENSIONS=$(code --list-extensions 2>/dev/null | sort)
    if [ -n "$EXTENSIONS" ]; then
        # Create the directory explicitly just in case it doesn't exist yet
        mkdir -p "$BACKUP_DIR/vscode"
        echo "$EXTENSIONS" > "$BACKUP_DIR/vscode/extensions.txt"
        echo "✓ Generated extensions.txt"
    else
        echo "! Skipping extensions.txt (VS Code gave no list, so the old one stays)"
    fi
else
    echo "! Skipping VS Code extensions (code command not found)"
fi

# Zotero
echo "Backing up Zotero configs and extensions list..."
ZOTERO_DIR="$BACKUP_DIR/zotero"
mkdir -p "$ZOTERO_DIR"

# Find the default profile directory (handles random string profile names)
# Checks the native install first, then the Flathub version
ZOTERO_PROFILE=$(find ~/.zotero/zotero ~/.var/app/org.zotero.Zotero/.zotero/zotero \
    -maxdepth 1 -type d -name "*.default*" 2>/dev/null | head -n 1)

if [ -n "$ZOTERO_PROFILE" ] && [ -d "$ZOTERO_PROFILE" ]; then
    # Main preferences, without tokens, account names and what you used last
    backup_clean "$ZOTERO_PROFILE/prefs.js" "$ZOTERO_DIR/prefs.js" "Zotero prefs.js" \
        '/^user_pref\("[^"]*(token|password|secret|api_?key|username|uuids|recentSaveTargets|lastViewedFolder)[^"]*"/Id'
    
    # Generate list of installed extensions
    if [ -d "$ZOTERO_PROFILE/extensions" ]; then
        ls -1 "$ZOTERO_PROFILE/extensions" > "$ZOTERO_DIR/extensions.txt"
        echo "✓ Generated Zotero extensions.txt"
    else
        echo "  - No Zotero extensions found"
    fi
else
    echo "! Skipping Zotero (No profile found)"
fi

# Python venv specs (managed by ~/venvs/upgrade-numerics.sh)
echo "Backing up venv specs..."
VENV_ROOT=~/venvs
VENV_SPEC_DIR="$BACKUP_DIR/venvs"

if [ -d "$VENV_ROOT" ]; then
    # Wipe the old copy so removed envs don't linger
    rm -rf "$VENV_SPEC_DIR"
    mkdir -p "$VENV_SPEC_DIR"

    backup_file "$VENV_ROOT/upgrade-numerics.sh" "$VENV_SPEC_DIR/" "upgrade-numerics.sh"

    # Each <env>.lock folder: requirements.in/.txt, uv.env, smoke.py (backups/ stays local)
    for lock_dir in "$VENV_ROOT"/*.lock; do
        [ -d "$lock_dir" ] || continue
        lock_name=$(basename "$lock_dir")
        mkdir -p "$VENV_SPEC_DIR/$lock_name"
        for f in requirements.in requirements.txt uv.env smoke.py; do
            if [ -f "$lock_dir/$f" ]; then
                cp "$lock_dir/$f" "$VENV_SPEC_DIR/$lock_name/"
            fi
        done
        echo "✓ Copied $lock_name specs"
    done
else
    echo "! Skipping venv specs ($VENV_ROOT not found)"
fi


echo "User Dotfiles Backup complete! Ready to commit and push."

echo "----------------------------------------------------"
echo "Requesting sudo password to backup system configs..."
# Without a terminal, sudo would count as a failed login, and three of them lock the account for 10 minutes
if ! { [ -t 0 ] && sudo -v; }; then
    echo "! No password, so the system configs stay as they were."
    check_private
    exit 1
fi
echo "----------------------------------------------------"

# Define the new system configs directory
SYS_DIR="$BACKUP_DIR/system-configs"

# Wipe the old system config backup folder and recreate it for a clean slate
# (sudo, because an interrupted earlier run can leave root-owned files behind)
sudo rm -rf "$SYS_DIR"
mkdir -p "$SYS_DIR"

# README template: templates/ is tracked by git; tmp/ is only a fallback
README_TEMPLATE="$BACKUP_DIR/templates/README_SYS.md"
[ -f "$README_TEMPLATE" ] || README_TEMPLATE="$TMP_DIR/README_SYS.md"

if [ -f "$README_TEMPLATE" ]; then
    cp "$README_TEMPLATE" "$SYS_DIR/README.md"
    echo "✓ Copied system-configs/README.md from ${README_TEMPLATE#"$BACKUP_DIR"/}"
else
    echo "! Skipping system-configs/README.md (README_SYS.md not found in templates/ or tmp/)"
fi

echo "Starting system config backup..."

# Optimus Manager, only while it is still there
if [ -f /etc/optimus-manager/optimus-manager.conf ]; then
    sys_backup_file /etc/optimus-manager/optimus-manager.conf "$SYS_DIR/" "optimus-manager.conf"
fi

# Boot & Filesystem Mounts
sys_backup_file /etc/fstab "$SYS_DIR/" "fstab"
sys_backup_file /etc/mkinitcpio.conf "$SYS_DIR/" "mkinitcpio.conf"

# Back up GRUB (Fallback)
sys_backup_file /etc/default/grub "$SYS_DIR/" "grub (fallback)"

# Verify and back up systemd-boot (Primary)
if command -v bootctl > /dev/null; then
    # sudo: the ESP is often not readable by normal users
    ESP_PATH=$(sudo bootctl -p 2>/dev/null)
    
    if [ -n "$ESP_PATH" ] && sudo test -d "$ESP_PATH/loader"; then
        sys_backup_dir "$ESP_PATH/loader" "$SYS_DIR" "systemd-boot loader"
        
        # Exclude random-seed from backup
        sudo rm -f "$SYS_DIR/loader/random-seed"
    else
        echo "! Skipping systemd-boot (loader directory not found in $ESP_PATH)"
    fi
fi 

# Installed Package List
if command -v pacman > /dev/null; then
    pacman -Qqe > "$SYS_DIR/installed-packages.txt"
    echo "✓ Generated installed-packages.txt"
else
    echo "! Skipping installed-packages.txt (pacman not found)"
fi

# Zram Configuration (Memory Compression)
sys_backup_file /etc/systemd/zram-generator.conf "$SYS_DIR/" "zram-generator.conf"

# Kernel Memory Tweaks (Swappiness for Zram)
sys_backup_file /etc/sysctl.d/99-vm-zram-parameters.conf "$SYS_DIR/" "99-vm-zram-parameters.conf"

# Throttled (CPU/Undervolt Power Management)
sys_backup_file /etc/throttled.conf "$SYS_DIR/" "throttled.conf"

# Pacman Configuration
sys_backup_file /etc/pacman.conf "$SYS_DIR/" "pacman.conf"

# Pacman hooks, if there are any. (utils/fix-system.sh replaces 99-sync-kernel.hook with /etc/initcpio/post/copy-to-efi.)
if [ -n "$(command ls -A /etc/pacman.d/hooks 2>/dev/null)" ]; then
    sys_backup_dir /etc/pacman.d/hooks "$SYS_DIR" "pacman hooks"
fi

# Thinkfan (Fan Control)
sys_backup_file /etc/thinkfan.conf "$SYS_DIR/" "thinkfan.conf"

# Everything else keeps its full path. Written by utils/fix-system.sh and hybrid_graphics/graphics.sh, if you ran them:
sys_backup_etc /etc/initcpio/post/copy-to-efi /etc/ssh/sshd_config.d/10-keys-only.conf /etc/tmpfiles.d/zswap.conf \
    /etc/makepkg.conf.d/no-debug.conf /etc/udev/rules.d/80-nvidia-pm.rules /etc/modprobe.d/nvidia-pm.conf

# Start images, language, console font, memory, login screen, start screen, GPU control, automatic snapshots
sys_backup_etc /etc/mkinitcpio.d/*.preset /etc/locale.conf /etc/vconsole.conf /etc/sysctl.d/99-swap.conf \
    /etc/sddm.conf.d/10-x11.conf /etc/sddm.conf.d/kde_settings.conf /etc/plymouth/plymouthd.conf \
    /etc/lact/config.yaml /etc/timeshift-autosnap.conf
grep -v '^#' /etc/locale.gen > "$SYS_DIR/etc/locale.gen"
echo "✓ Copied the active lines of /etc/locale.gen"

# Your own services. Those that belong to a package come back with the package.
sys_backup_etc /etc/sunshine-guard.nft
mapfile -t UNITS < <(sudo find /etc/systemd/system -type f | sort)
for f in "${UNITS[@]}"; do
    pacman -Qqo "$f" > /dev/null 2>&1 || sys_backup_etc "$f"
done
systemctl list-unit-files --state=enabled --no-legend 2>/dev/null | awk '{print $1}' > "$SYS_DIR/enabled-services.txt"
echo "✓ Generated enabled-services.txt"

# The copies made with sudo belong to root. Make them yours.
sudo chown -R "$USER:$(id -gn)" "$SYS_DIR"

# The IDs of your partitions stay out. They change with a new installation, so the old ones would stop it from starting.
for f in "$SYS_DIR/fstab" "$SYS_DIR"/loader/entries/*.conf; do
    [ -f "$f" ] && sed -i -E 's/\b((PART)?UUID)=[0-9A-Fa-f-]+/\1=ID-FROM-LSBLK/g' "$f"
done

# Package Manifests
echo "Generating package lists..."

if command -v pacman > /dev/null; then
    # Official Repo Packages (native only, so the list restores with pacman -S)
    pacman -Qqen > "$SYS_DIR/pkglist-official.txt"
    echo "✓ Generated pkglist-official.txt"

    # AUR / foreign packages
    pacman -Qqem > "$SYS_DIR/pkglist-aur.txt"
    echo "✓ Generated pkglist-aur.txt"
fi

# Flatpak Apps (Flathub and any other remotes)
if command -v flatpak > /dev/null; then
    FLATPAK_DIR="$SYS_DIR/flatpak"
    mkdir -p "$FLATPAK_DIR"

    echo "Backing up Flatpak apps..."

    for scope in system user; do
        # App ID + origin remote; runtimes are pulled in again on reinstall
        flatpak list --$scope --app --columns=application,origin > "$FLATPAK_DIR/apps-$scope.txt" 2>/dev/null
        flatpak remotes --$scope --columns=name,url > "$FLATPAK_DIR/remotes-$scope.txt" 2>/dev/null

        if [ -s "$FLATPAK_DIR/apps-$scope.txt" ]; then
            echo "  ✓ Captured $scope Flatpak apps"
        else
            rm -f "$FLATPAK_DIR/apps-$scope.txt"
            echo "  - No $scope Flatpak apps found"
        fi
        [ -s "$FLATPAK_DIR/remotes-$scope.txt" ] || rm -f "$FLATPAK_DIR/remotes-$scope.txt"
    done

    # Permission overrides (Flatseal / flatpak override)
    backup_dir ~/.local/share/flatpak/overrides "$FLATPAK_DIR/user" "Flatpak user overrides"
    backup_dir /var/lib/flatpak/overrides "$FLATPAK_DIR/system" "Flatpak system overrides"
else
    echo "! Skipping Flatpak (flatpak not installed)"
fi

# Python Environments Manifest
ENV_DIR="$SYS_DIR/python-envs"
mkdir -p "$ENV_DIR"

echo "Backing up Python environments..."

# Global Python (Pacman-installed)
pacman -Qqe | grep "^python-" > "$ENV_DIR/global-pacman-python.txt"
echo "  ✓ Captured global Pacman-installed Python packages"

# User-level global packages (~/.local/)
if command -v python3 > /dev/null; then
    USER_PIP_PKGS=$(python3 -m pip list --user --format=freeze 2>/dev/null)
    if [ -n "$USER_PIP_PKGS" ]; then
        python3 --version > "$ENV_DIR/global-version.txt"
        echo "$USER_PIP_PKGS" > "$ENV_DIR/global-requirements.txt"
        echo "  ✓ Captured global pip packages"
    else
        echo "  - No user-level pip packages found (skipping global-requirements.txt)"
    fi
fi

# Capture pipx applications
if command -v pipx > /dev/null; then
    PIPX_LIST=$(pipx list --short)
    if [ -n "$PIPX_LIST" ]; then
        echo "$PIPX_LIST" > "$ENV_DIR/pipx-apps.txt"
        echo "  ✓ Captured pipx applications"
    else
        echo "  - No pipx applications found"
    fi
fi

# Find all venv folders 
find ~ -maxdepth 3 -name "pyvenv.cfg" -not -path "*/.build-*" -exec dirname {} \; | while read -r venv_path; do
    parent_path=$(dirname "$venv_path")
    parent_dir=$(basename "$parent_path")
    venv_name=$(basename "$venv_path")
    
    if [[ "$parent_path" == "$HOME" ]]; then
        env_label="$venv_name"
    else
        env_label="${parent_dir}_${venv_name}"
    fi
    
    echo "  Exporting $env_label..."
    
    if "$venv_path/bin/python" -c 'import sys' 2>/dev/null; then
        "$venv_path/bin/python" --version > "$ENV_DIR/$env_label-version.txt"

        # uv works even without pip in the venv, and keeps git/editable sources
        if command -v uv > /dev/null; then
            uv pip freeze --python "$venv_path/bin/python" > "$ENV_DIR/$env_label-requirements.txt" 2>/dev/null
        else
            "$venv_path/bin/python" -m pip freeze > "$ENV_DIR/$env_label-requirements.txt"
        fi

        # juliacall keeps its Julia project inside the venv
        if [ -f "$venv_path/julia_env/Project.toml" ]; then
            mkdir -p "$ENV_DIR/$env_label-julia_env"
            cp "$venv_path"/julia_env/*.toml "$ENV_DIR/$env_label-julia_env/"
            echo "  ✓ Captured $env_label julia_env"
        fi
    else
        echo "  ! Skipping $env_label (Python missing or broken)"
    fi
done

# Conda Environments
if command -v conda > /dev/null; then
    conda env list | awk 'NF && $1 !~ /^#/ {print $1}' | while read -r env_name; do
        conda list -n "$env_name" --export > "$ENV_DIR/conda-$env_name.txt"
        echo "  ✓ Captured conda env: $env_name"
    done
fi

# Global Julia Environment
JULIA_GLOBAL_DIR="$SYS_DIR/julia-global"
mkdir -p "$JULIA_GLOBAL_DIR"

echo "Backing up Global Julia environment..."

JULIA_VERSION_DIR=$(find ~/.julia/environments -maxdepth 1 -type d -name "v*" 2>/dev/null | sort -V | tail -n 1)

if [ -n "$JULIA_VERSION_DIR" ] && [ -d "$JULIA_VERSION_DIR" ]; then
    backup_file "$JULIA_VERSION_DIR/Project.toml" "$JULIA_GLOBAL_DIR/" "Julia Project.toml"
    
    if [ -f "$JULIA_VERSION_DIR/Manifest.toml" ]; then
        backup_file "$JULIA_VERSION_DIR/Manifest.toml" "$JULIA_GLOBAL_DIR/" "Julia Manifest.toml"
    fi
else
    echo "! Skipping Julia: No global environment found in ~/.julia/environments"
fi

# Default Applications (mimeapps.list)
backup_file ~/.config/mimeapps.list "$BACKUP_DIR/" "mimeapps.list"

# Make sure the scratch/staging tmp/ folder never gets committed to the dotfiles repo
GITIGNORE="$BACKUP_DIR/.gitignore"
touch "$GITIGNORE"
if ! grep -qxF "tmp/" "$GITIGNORE"; then
    echo "tmp/" >> "$GITIGNORE"
    echo "✓ Added tmp/ to .gitignore"
fi

echo "----------------------------------------------------"
check_private

echo "All backups completed!"