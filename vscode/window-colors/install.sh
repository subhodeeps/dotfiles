#!/usr/bin/env bash
# Packs this extension and installs it in VS Code, together with the start command for the application menu.
# Run it again after a change.
set -eu
cd "$(dirname "$(realpath "$0")")"
folder=$(mktemp -d); trap 'rm -rf "$folder"' EXIT
python3 - "$folder/window-colors.vsix" <<'PY'
import sys, zipfile
with zipfile.ZipFile(sys.argv[1], "w", zipfile.ZIP_DEFLATED) as package:
    for name in ("package.json", "extension.js", "spacemacs-dark.json"):
        package.write(name, "extension/" + name)
PY
code --install-extension "$folder/window-colors.vsix" --force

# One ready workspace for each shade, for code-window
data=${XDG_DATA_HOME:-$HOME/.local/share}
shades=$data/window-colors
bin=${XDG_BIN_HOME:-$HOME/.local/bin}
mkdir -p "$shades" "$bin" "$data/applications"
electron=$(sed -n 's/^name=\(electron[0-9]*\).*/\1/p' /usr/bin/code)
ELECTRON_RUN_AS_NODE=1 "/usr/lib/$electron/electron" -e '
    const load = require("module")._load;
    require("module")._load = (name, ...rest) => (name === "vscode" ? {} : load(name, ...rest));
    const { colors, COUNT } = require(process.argv[1]);
    for (let n = 0; n < COUNT; n++)
        require("fs").writeFileSync(`${process.argv[2]}/${n}.json`,
            JSON.stringify({ folders: [], settings: { "workbench.colorCustomizations": colors(n) } }));
' "$PWD/extension.js" "$shades"
cp code-window "$bin/"
sed -E "s#^Exec=(/usr/bin/)?code(-oss)?#Exec=$bin/code-window#" /usr/share/applications/code-oss.desktop > "$data/applications/code-oss.desktop"
echo "Installed: $(ls "$shades" | wc -l) shades."
