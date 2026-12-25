#!/usr/bin/env bash
# Shows what an AUR update would change, before anything is built or installed.
#
#   ./fetch_pkgbuilds.sh              packages with a pending update
#   ./fetch_pkgbuilds.sh --all        all installed AUR packages
#   ./fetch_pkgbuilds.sh <name> ...   these packages
#
# For each package the output has every changed line in every file (PKGBUILD, .install, patches, scripts)
# since the version you have installed. If that version isn't found, it has all files in full.

OUTPUT_FILE="aur_pkgbuilds_to_inspect.txt"

if [ "$1" = "--all" ]; then
    mapfile -t PACKAGES < <(pacman -Qqm | grep -v -- '-debug$')
elif [ $# -gt 0 ]; then
    PACKAGES=("$@")
else
    echo "Checking for pending AUR updates..."
    ERRORS=$(mktemp) || exit 1
    mapfile -t PACKAGES < <(yay -Qua 2> "$ERRORS" | awk '{print $1}')
    if grep -qiE 'failed|error' "$ERRORS"; then
        echo "[!] The AUR did not answer, so it is unknown whether there are updates. Try again later."
        cut -c1-300 "$ERRORS"
        rm -f "$ERRORS"
        exit 1
    fi
    rm -f "$ERRORS"
    if [ ${#PACKAGES[@]} -eq 0 ]; then
        echo "No pending AUR updates. Use --all to read the installed packages again."
        exit 0
    fi
fi

WORK_DIR=$(mktemp -d) || exit 1
trap 'rm -rf "$WORK_DIR"' EXIT
: > "$OUTPUT_FILE"

# Version recorded in .SRCINFO at one commit, written like pacman does: [epoch:]pkgver-pkgrel
version_at() {
    git -C "$1" show "$2:.SRCINFO" 2> /dev/null | awk -F' = ' '
        $1 ~ /^\tepoch$/  { epoch = $2 ":" }
        $1 ~ /^\tpkgver$/ { ver = $2 }
        $1 ~ /^\tpkgrel$/ { rel = $2 }
        END { print epoch ver "-" rel }'
}

for pkg in "${PACKAGES[@]}"; do
    echo " -> $pkg"
    # Packages built together share one repository, named after the "package base"
    base=$(LC_ALL=C pacman -Qi "$pkg" 2> /dev/null | awk -F' : ' '/^Base|^Package Base/ {print $2; exit}')
    [ -n "$base" ] || base=$(curl -fsS --max-time 20 "https://aur.archlinux.org/rpc/v5/info?arg[]=$pkg" 2> /dev/null |
        grep -oP '"PackageBase":"\K[^"]+' | head -1)
    repo="$WORK_DIR/$pkg"

    {
        echo
        echo "=================================================="
        echo "PACKAGE: $pkg"
        echo "=================================================="

        if ! git clone --quiet "https://aur.archlinux.org/${base:-$pkg}.git" "$repo" 2> /dev/null || [ ! -f "$repo/PKGBUILD" ]; then
            echo "[!] Not found in the AUR. It may have been removed or renamed."
            continue
        fi

        installed=$(pacman -Q "$pkg" 2> /dev/null | awk '{print $2}')
        echo "Installed: ${installed:-no}   In the AUR: $(version_at "$repo" HEAD)"
        echo "Last changed by: $(git -C "$repo" log -1 --format='%an, %ad' --date=short)"

        # Newest commit that has the installed version
        old=""
        if [ -n "$installed" ]; then
            while read -r commit; do
                if [ "$(version_at "$repo" "$commit")" = "$installed" ]; then
                    old=$commit
                    break
                fi
            done < <(git -C "$repo" log -n 40 --format=%H)
        fi

        if [ -n "$old" ] && [ "$old" = "$(git -C "$repo" rev-parse HEAD)" ]; then
            echo "No changes since the installed version."
        elif [ -n "$old" ]; then
            git -C "$repo" --no-pager log --format='%n%h %ad %an: %s' --date=short "$old..HEAD"
            echo
            git -C "$repo" --no-pager diff "$old" HEAD -- . ':(exclude).SRCINFO'
        else
            echo "[!] The installed version isn't in the recent history, so here are all files:"
            git -C "$repo" ls-files -z | while IFS= read -r -d '' file; do
                [ "$file" = ".SRCINFO" ] && continue
                printf '\n--- %s ---\n' "$file"
                cat "$repo/$file"
            done
        fi
    } >> "$OUTPUT_FILE"
done

# Show escape codes as ^[ instead of running them, so that colors can't hide a line
sed -i 's/\x1b/^[/g' "$OUTPUT_FILE"

echo
echo "Done. Read $OUTPUT_FILE before you update: less $OUTPUT_FILE"
echo "What to look for: installation_guides/README.md, \"Checking an AUR package\""
