# Dotfiles

A collection of configuration files for the terminal environment and desktop workflow, plus system configs, package lists and environment specs for this Arch Linux ThinkPad.

![Fastfetch, a program on the GPU, its bifurcation diagram and nvtop in four Kitty windows](screenshot/screenshot.png)

![Formulas typeset by purrtex, Julia programs for quasinormal modes, a plot of the modes and btop in four Kitty windows](screenshot/leaver.png)

A LaTeX file in micro, a formula at the prompt and the PDF in bookokrat, in the themes Snow and Spacemacs:

| Snow | Spacemacs |
|---|---|
| ![LaTeX with the PDF in the theme Snow](screenshot/latex_snow.png) | ![LaTeX with the PDF in the theme Spacemacs](screenshot/latex_spacemacs.png) |

## Components

* **Terminal:** [Kitty](https://sw.kovidgoyal.net/kitty/) (keys in [`kitty/SHORTCUTS.md`](kitty/SHORTCUTS.md))
* **LaTeX in the Terminal:** [purrtex](https://github.com/subhodeeps/purrtex), also for the replies of Claude Code
* **PDF and EPUB:** [bookokrat](https://github.com/bugzmanov/bookokrat), linked with [micro](https://micro-editor.github.io/) through SyncTeX
* **System Monitor:** [btop](https://github.com/aristocratos/btop) and [nvtop](https://github.com/Syllo/nvtop)
* **Shell:** [Zsh](https://www.zsh.org/) (Plugins managed via [Oh My Zsh](https://ohmyz.sh/))
* **Prompt:** [Starship](https://starship.rs/)
* **System Info:** [Fastfetch](https://github.com/fastfetch-cli/fastfetch)
* **Window Management:** [Krohnkite](https://codeberg.org/anametologin/Krohnkite) (KDE Tiling Script, bindings saved in `kglobalshortcutsrc`, rules in `kwinrc`)
* **Command Snippets:** [Pet](https://github.com/knqyf263/pet)
* **Editor:** [VS Code](https://code.visualstudio.com/) (settings, keybindings and extension list)
* **References:** [Zotero](https://www.zotero.org/) (preferences and extension list)
* **Python Environments:** [uv](https://docs.astral.sh/uv/) (venv specs and upgrade script)
* **Apps:** [Flatpak](https://flathub.org/) (installed apps and permission overrides)

## Repository Layout

```
dotfiles/
├── .zshrc, starship.toml       # Shell and prompt
├── kitty/, fastfetch/, pet/    # App configs from ~/.config
├── btop/, micro/, bookokrat/   # The same, only the settings
├── kglobalshortcutsrc, kwinrc  # KDE shortcuts and Krohnkite rules
├── mimeapps.list               # Default applications
├── scripts/                    # ~/scripts
├── vscode/                     # settings.json, keybindings.json, extensions.txt
├── zotero/                     # prefs.js, extensions.txt
├── venvs/                      # upgrade-numerics.sh + <env>.lock/ specs
├── system-configs/             # /etc files, bootloader, package lists, Flatpak,
│                               # Python and Julia envs (see its README.md)
├── templates/                  # README_SYS.md, copied to system-configs/README.md
├── screenshot/
├── utils/                      # Repair of the brightness after a sleep, script for the pictures above
└── tmp/                        # Scratch space, ignored by git
```

## Management

Configurations are maintained via a local backup script (`backup.sh`). This script copies the active configurations from their respective system directories into this repository for version control.

It also captures system files from `/etc` and the EFI partition (asks for the sudo password), official, AUR and Flatpak package lists, and Python and Julia environment specs.

### Backup Workflow

```bash
# Pull latest local configs into the repository
./backup.sh

# Review what changed (check for tokens or passwords before pushing)
git status
git diff

# Commit and push
git add .
git commit -m "Update configurations"
git push
```

### Python Environment Upgrades

The venvs in `~/venvs` are upgraded with `~/venvs/upgrade-numerics.sh`, which is backed up to `venvs/` along with each env's `requirements.in`, `requirements.txt`, `uv.env` and `smoke.py`. Run the backup script after an upgrade so the new lockfiles are committed.

```bash
~/venvs/upgrade-numerics.sh                  # numerics
~/venvs/upgrade-numerics.sh -e pytorch_env   # pytorch_env
./backup.sh
```

## Restore

> [!CAUTION]
> Restore **system** files by hand, following [`system-configs/README.md`](system-configs/README.md). It covers the restore order, package lists, Flatpak, the bootloader and the Python and Julia environments.

The user configs below can be copied directly.

### Screen brightness

PowerDevil 6.8.3 dims the screen to 30% when the laptop goes to sleep and does not undo it. This command starts a user service that removes the dimming after each wake-up:

```bash
utils/fix-brightness.sh install
```

### Shell & Terminal

Install Oh My Zsh first, since its installer replaces `~/.zshrc`, then copy the configs. Reinstall any plugins referenced in `.zshrc`.

```bash
cp .zshrc ~/
cp starship.toml ~/.config/
cp -r kitty fastfetch pet btop micro bookokrat ~/.config/
cp -r scripts ~/
```

`bookokrat` is not in the package repositories. Download it from its [release page](https://github.com/bugzmanov/bookokrat/releases) into `~/.local/bin`. `purrtex` is built from source:

```bash
git clone https://github.com/subhodeeps/purrtex ~/Documents/purrtex
cargo install --path ~/Documents/purrtex --root ~/.local
```

### KDE & Krohnkite

Install the Krohnkite script first, then copy the files and log out and back in.

```bash
cp kglobalshortcutsrc kwinrc mimeapps.list ~/.config/
```

### VS Code

```bash
mkdir -p ~/.config/Code/User
cp vscode/settings.json vscode/keybindings.json ~/.config/Code/User/
xargs -n1 code --install-extension < vscode/extensions.txt
```

### Zotero

Close Zotero, then copy `zotero/prefs.js` into the profile folder (`~/.zotero/zotero/<profile>.default/`, or under `~/.var/app/org.zotero.Zotero/` for the Flatpak version). Reinstall the extensions listed in `zotero/extensions.txt`.