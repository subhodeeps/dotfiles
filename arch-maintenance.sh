#!/usr/bin/env bash

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}Arch Linux Maintenance Utility${NC}"
echo -e "${YELLOW}Run this script as a normal user (it will invoke sudo when necessary).${NC}"
echo "------------------------------------------------------"

sudo -v

function clean_pkg_cache() {
    echo -e "\n${YELLOW}=== Cleaning Package Cache ===${NC}"
    
    # Clean up incomplete pacman downloads (wrapped in bash -c to ensure root wildcard expansion)
    echo "Cleaning up incomplete temporary download files..."
    sudo bash -c 'rm -rf /var/cache/pacman/pkg/download-*'
    
    if ! command -v paccache &> /dev/null; then
        echo -e "${RED}paccache not found. Installing pacman-contrib...${NC}"
        sudo pacman -S --noconfirm pacman-contrib
    fi

    echo "1) Removing cached versions of UNINSTALLED packages (keeping 0)..."
    sudo paccache -ruk0

    echo "2) Removing old cached versions of INSTALLED packages (keeping default 3)..."
    sudo paccache -r

    echo -ne "${YELLOW}Do you also want an aggressive clean with 'pacman -Sc'? (y/N): ${NC}"
    read confirm
    if [[ "$confirm" =~ ^[Yy]$ ]]; then
        sudo pacman -Sc
    fi
    echo -e "${GREEN}Package cache cleaned.${NC}\n"
}

function clean_aur_cache() {
    echo -e "\n${YELLOW}=== Cleaning AUR Cache ===${NC}"
    if command -v yay &> /dev/null; then
        echo "Cleaning yay cache..."
        # --aur: without it, yay also runs "pacman -Sc", which deletes the older versions kept by paccache
        yay -Sc --aur --noconfirm
    elif command -v paru &> /dev/null; then
        echo "Cleaning paru cache..."
        paru -Sc --aur --noconfirm
    else
        echo "No standard AUR helper (yay/paru) detected in PATH."
    fi
    echo -e "${GREEN}AUR cache cleanup complete.${NC}\n"
}

function clean_journal() {
    echo -e "\n${YELLOW}=== Cleaning Systemd Journal ===${NC}"
    echo "Rotating active journal files..."
    sudo journalctl --rotate

    echo "Vacuuming journal..."
    sudo journalctl --vacuum-size=100M
    sudo journalctl --vacuum-time=2weeks
    echo -e "${GREEN}Journal cleaned to max 100M or 2 weeks.${NC}\n"
}

function clean_coredumps() {
    echo -e "\n${YELLOW}=== Cleaning System Coredumps ===${NC}"
    echo "Removing crash dumps from /var/lib/systemd/coredump/..."
    sudo rm -rf /var/lib/systemd/coredump/*
    echo -e "${GREEN}Coredumps removed.${NC}\n"
}

function remove_orphans() {
    echo -e "\n${YELLOW}=== Removing Unused Packages (Orphans) ===${NC}"
    ORPHANS=$(pacman -Qdtq)
    
    if [[ -z "$ORPHANS" ]]; then
        echo -e "${GREEN}No orphaned packages found.${NC}\n"
    else
        echo "Found the following orphans:"
        echo -e "${RED}$ORPHANS${NC}"
        echo -ne "${YELLOW}Do you want to remove these packages and their unneeded dependencies (-Rns)? (y/N): ${NC}"
        read confirm
        if [[ "$confirm" =~ ^[Yy]$ ]]; then
            sudo pacman -Rns $ORPHANS
            echo -e "${GREEN}Orphans removed.${NC}\n"
        else
            echo "Skipping orphan removal."
        fi
    fi
}

function clean_thumbnails() {
    echo -e "\n${YELLOW}=== Cleaning Thumbnail Cache ===${NC}"
    if [ -d "$HOME/.cache/thumbnails" ]; then
        rm -rf "$HOME/.cache/thumbnails/"*
        echo -e "${GREEN}Thumbnail cache cleared.${NC}\n"
    else
        echo -e "${GREEN}No thumbnail cache found.${NC}\n"
    fi
}

function clean_flatpak() {
    echo -e "\n${YELLOW}=== Cleaning Flatpak Runtimes ===${NC}"
    if command -v flatpak &> /dev/null; then
        echo "Removing unused Flatpak runtimes and extensions..."
        flatpak uninstall --unused -y
        echo -e "${GREEN}Flatpak cleanup complete.${NC}\n"
    else
        echo -e "${GREEN}Flatpak is not installed. Skipping.${NC}\n"
    fi
}

# Anyone can upload to the AUR, so show every file first and build only after a clear yes.
function install_from_aur() {
    local pkg="$1" dir file confirm

    if pacman -Si "$pkg" &> /dev/null; then
        echo "$pkg is in the official repositories now. Installing it from there."
        sudo pacman -S "$pkg"
        return
    fi

    dir=$(mktemp -d) || return 1
    # The AUR answers with an empty repository when a package doesn't exist
    if ! git clone --quiet "https://aur.archlinux.org/$pkg.git" "$dir" 2> /dev/null || [ ! -f "$dir/PKGBUILD" ]; then
        echo -e "${RED}Could not download $pkg from the AUR.${NC}"
        rm -rf "$dir"
        return 1
    fi

    echo -e "${RED}$pkg comes from the AUR, where anyone can upload. Read every file before you build it.${NC}"
    echo "Stop if you see:"
    echo "  - a download from a site that isn't the project's own"
    echo "  - npm, pip, curl or wget commands, eval or base64 that the program doesn't need"
    echo "  - an .install file that does more than print a message or refresh a cache"
    echo "Maintainer and comments: https://aur.archlinux.org/packages/$pkg"
    echo -ne "${YELLOW}Press Enter to read the files (q closes them): ${NC}"
    read

    {
        git -C "$dir" ls-files -z | while IFS= read -r -d '' file; do
            printf '\n======== %s ========\n\n' "$file"
            cat "$dir/$file"
        done
        printf '\n======== The last 3 changes ========\n\n'
        git -C "$dir" --no-pager log -p -3
    } | LESS= less      # without your usual -R, so that color codes can't hide a line

    echo -ne "${YELLOW}Did you read all of it, and is it harmless? Build and install $pkg? (y/N): ${NC}"
    read confirm
    if [[ "$confirm" =~ ^[Yy]$ ]]; then
        (cd "$dir" && makepkg -si)
    else
        echo "Nothing was built or installed."
    fi
    rm -rf "$dir"
}

function find_and_remove() {
    echo -e "\n${YELLOW}=== Find and Remove (rmlint) ===${NC}"
    if ! command -v rmlint &> /dev/null; then
        echo -ne "${YELLOW}rmlint is not installed (it is an AUR package). Install it now? (y/N): ${NC}"
        read confirm
        if [[ "$confirm" =~ ^[Yy]$ ]]; then
            install_from_aur rmlint
        else
            echo "Skipping rmlint execution."
            return
        fi
        
        # Verify installation succeeded before proceeding
        if ! command -v rmlint &> /dev/null; then
            echo "rmlint isn't installed, so there is no scan."
            return
        fi
    fi

    echo "Running rmlint on your home directory..."
    echo "Excluding Documents, dotfiles, and development environments..."
    
    # Use 'find' to select everything in ~/ EXCEPT the excluded folders and hidden files (.*)
    # and pass the safe list to rmlint.
    find ~/ -mindepth 1 -maxdepth 1 \
        ! -name "Documents" \
        ! -name "dotfiles" \
        ! -name "venvs" \
        ! -name "go" \
        ! -name "charm" \
        ! -name "spectre" \
        ! -name "yay" \
        ! -name "Zotero" \
        ! -name "scripts" \
        ! -name ".*" \
        -exec rmlint {} +
        
    echo -e "${GREEN}rmlint scan complete. Review 'rmlint.sh' before executing it.${NC}\n"
}

while true; do
    echo -e "${GREEN}Select an operation:${NC}"
    echo "1) Clean Package Cache (pacman)"
    echo "2) Clean AUR Cache (yay/paru)"
    echo "3) Clean Systemd Journal"
    echo "4) Clean System Coredumps"
    echo "5) Remove Unused Packages (Orphans)"
    echo "6) Clean Thumbnail Cache"
    echo "7) Clean Flatpak Runtimes"
    echo "8) Find Duplicates/Broken Links (rmlint)"
    echo -e "${YELLOW}9) Run ALL SAFE Operations (1, 2, 3, 4, 5, 6, 7)${NC}"
    echo -e "${RED}0) Exit${NC}"
    
    echo -ne "\n${GREEN}Enter choice [0-9]: ${NC}"
    read choice || exit 0       # the input has ended

    case $choice in
        1) clean_pkg_cache ;;
        2) clean_aur_cache ;;
        3) clean_journal ;;
        4) clean_coredumps ;;
        5) remove_orphans ;;
        6) clean_thumbnails ;;
        7) clean_flatpak ;;
        8) find_and_remove ;;
        9) 
            clean_pkg_cache
            clean_aur_cache
            clean_journal
            clean_coredumps
            remove_orphans
            clean_thumbnails
            clean_flatpak
            ;;
        0) 
            # Did an update undo one of our own fixes?
            bash "$(dirname "$(realpath "$0")")/claude_fixes/reapply.sh" | grep -v '^ok ' || true
            echo -e "${GREEN}Exiting.${NC}"
            exit 0 
            ;;
        *) 
            echo -e "${RED}Invalid option.${NC}" 
            ;;
    esac
done