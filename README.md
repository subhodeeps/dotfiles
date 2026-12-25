# Dotfiles

A collection of configuration files for the terminal environment and desktop workflow, plus system configs, package lists and environment specs for this Arch Linux ThinkPad.

![Fastfetch, a program on the GPU, its bifurcation diagram and nvtop in four Kitty windows](screenshot/screenshot.png)

![Formulas typeset by purrtex, Julia programs for quasinormal modes, a plot of the modes and btop in four Kitty windows](screenshot/leaver.png)

![A LaTeX file in micro, a formula at the prompt and the PDF in bookokrat](screenshot/latex_snow.png)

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
* **Editor:** [VS Code](https://code.visualstudio.com/) (settings, keybindings, start options, extension list and [the Spacemacs theme with a shade for each window](vscode/window-colors/README.md))
* **References:** [Zotero](https://www.zotero.org/) (preferences and extension list)
* **Python Environments:** [uv](https://docs.astral.sh/uv/) (venv specs and upgrade script)
* **Apps:** [Flatpak](https://flathub.org/) (installed apps and permission overrides)

## Repository Layout

```
dotfiles/
├── .zshrc, starship.toml       # Shell and prompt (.p10k.zsh is the old prompt)
├── .bashrc, .gitconfig, .makepkg.conf, .latexmkrc
├── kitty/, fastfetch/, pet/    # App configs from ~/.config
├── btop/, micro/, bookokrat/   # The same, only the settings
├── kglobalshortcutsrc, kwinrc  # KDE shortcuts and Krohnkite rules
├── kde/                        # Panel, theme, window rules, lock screen, mouse, Konsole, list of add-ons
├── mimeapps.list               # Default applications
├── systemd/                    # Own user services and timers
├── bin/, sunshine/             # Remote access: remote-mode, settings of Sunshine
├── scripts/                    # ~/scripts
├── vscode/                     # settings.json, keybindings.json, argv.json, extensions.txt,
│                               # window-colors/ (own extension: Spacemacs theme, shades),
│                               # ready-window/ (closed windows stay loaded),
│                               # mathematica-kernel/ (Mathematica in .ipynb notebooks)
├── zotero/                     # prefs.js, extensions.txt
├── venvs/                      # upgrade-numerics.sh + <env>.lock/ specs
├── system-configs/             # /etc files, bootloader, package lists, Flatpak,
│                               # Python and Julia envs (see its README.md)
├── templates/                  # README_SYS.md, copied to system-configs/README.md
├── installation_guides/        # How this system was installed, NVIDIA crash recovery (see its README.md)
├── hybrid_graphics/            # How to use Intel and NVIDIA together (see its README.md)
├── performance_analysis/       # CPU heat and speed, battery health (see its README.md)
├── ready_apps/                 # Brave and Zotero, already loaded (see its README.md)
├── simpletex/                  # Own VS Code extension: PDF beside LaTeX, with SyncTeX (see its README.md)
├── tex_stuff/                  # How LaTeX works here: micro, bookokrat, VS Code, purrtex (see its README.md)
├── workflow/                   # Records which program is used on which desktop (see its README.md)
├── claude_fixes/               # History of repairs with causes and way back, and the tools for it (see HISTORY.md)
├── screenshot/
├── utils/                      # Repairs (see the table below), script for the pictures above
└── tmp/                        # Scratch space, ignored by git
```

## Management

| Script | What it does | When |
|---|---|---|
| `./backup.sh` | Copies the active settings into this repository | after changes, before a push |
| `./fetch_pkgbuilds.sh` | Shows what AUR updates would change, before anything is built | before every AUR update |
| `./arch-maintenance.sh` | Menu for cleaning caches, logs and packages that nothing needs | once a month |
| `sudo bash utils/fix-system.sh` | Repairs what the check of December 2026 found: snapshots, memory, boot entries, SSH. It lists every change, asks, and makes a snapshot first | once; a second run only does what is missing |
| `hybrid_graphics/graphics.sh check` | Shows whether both graphics cards work ([guide](hybrid_graphics/README.md)) | after a kernel or NVIDIA update |
| `claude_fixes/fingerprint-test.py` | Counts how often the reader recognises your finger | when it refuses you often |
| `claude_fixes/reapply.sh` | Finds own fixes that an update has undone. With `fix`, it sets them again ([history](claude_fixes/HISTORY.md)) | after an update of VS Code, kitty, Mathematica or Krohnkite, and on a new system |
| `sudo python3 performance_analysis/cpu_limits.py test` | Measures heat and speed for 15 minutes ([results](performance_analysis/README.md)) | after cleaning the fans |
| `python3 performance_analysis/battery_health.py` | Compares the battery with the day it was made ([report](performance_analysis/battery_health.md)) | by itself, on the 1st of each month |
| `utils/keep-caffeine.sh now` | Checks that caffeine really keeps the screen on | by itself |
| `claude_fixes/preload.sh` | Reads the big programs into memory, for a faster first start | by itself, at every login |
| `app-ready off` | Ends the hidden [VS Code](vscode/ready-window/README.md), [Brave and Zotero](ready_apps/README.md) | before a long simulation |
| `workflow/workflow.py` | Shows which programs are used on which desktop | when you like |

### Backup Workflow

`backup.sh` copies the active configurations from their directories into this repository. The system files from `/etc` and the EFI partition, the package lists and the Python and Julia specs come last and need the sudo password. Without it, only your own files are updated.

Tokens, your mail address and the addresses in your home network are left out. At the end the script searches all files for private data and lists suspicious lines.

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

The venvs in `~/venvs` are upgraded with `~/venvs/upgrade-numerics.sh`, which is backed up to `venvs/` along with each env's `requirements.in`, `requirements.txt`, `uv.env` and `smoke.py`. Run the backup script after an upgrade so the new lockfiles are committed. They use uv's own Python, so a new Python version in Arch doesn't break them.

```bash
~/venvs/upgrade-numerics.sh                  # numerics
~/venvs/upgrade-numerics.sh -e pytorch_env   # pytorch_env
./backup.sh
```

## Restore

> [!CAUTION]
> Restore **system** files by hand, following [`system-configs/README.md`](system-configs/README.md). It covers the restore order, package lists, Flatpak, the bootloader and the Python and Julia environments.

The user configs below can be copied directly.

### Shell & Terminal

Install Oh My Zsh first, since its installer replaces `~/.zshrc`, then copy the configs. Reinstall any plugins referenced in `.zshrc`.

```bash
cp .zshrc .bashrc .gitconfig .makepkg.conf .latexmkrc ~/
git config --global user.email <your address>        # the backup leaves it out
cp starship.toml ~/.config/
cp -r kitty fastfetch pet btop micro bookokrat ~/.config/
cp -r scripts ~/
```

Two programs need a changed menu entry: kitty for its own icon, and Mathematica to start without its picture, which saves a second.

```bash
menu=~/.local/share/applications
sed "s#^Icon=.*#Icon=$HOME/.config/kitty/kitty.app.png#" /usr/share/applications/kitty.desktop > $menu/kitty.desktop
for f in /usr/share/applications/com.wolfram.Wolfram.*.desktop; do
    sed 's#^\(Exec=.*/WolframNB\) #\1 -nosplash #' "$f" > $menu/"${f##*/}"
done
claude_fixes/window-settings.sh    # tiling, virtual desktops, taskbar, window rules; counts from the next login
```

`bookokrat` is not in the package repositories. Download it from its [release page](https://github.com/bugzmanov/bookokrat/releases) into `~/.local/bin`. `purrtex` is built from source:

```bash
git clone https://github.com/subhodeeps/purrtex ~/Documents/purrtex
cargo install --path ~/Documents/purrtex --root ~/.local
```

### KDE & Krohnkite

Install the Krohnkite script and the add-ons in `kde/addons.txt` first, because the panel needs its widgets. Then log out of Plasma, press Ctrl+Alt+F3, log in there and copy the files. Plasma would overwrite them while it runs.

```bash
cp kglobalshortcutsrc kwinrc mimeapps.list ~/.config/
cp kde/*rc kde/kdeglobals ~/.config/
cp -r kde/apdatifier ~/.config/
cp -r kde/konsole ~/.local/share/
```

### Services

```bash
utils/fix-brightness.sh install                          # the screen stays at 30% after a sleep (PowerDevil 6.8.3)
utils/keep-caffeine.sh install                           # caffeine stops working when PowerDevil restarts
python3 performance_analysis/battery_health.py install   # battery report on the 1st of each month
```

The others are in `systemd/user/`. Copy the ones you want to `~/.config/systemd/user/`, then run `systemctl --user enable --now <name>`. `systemd/user-enabled.txt` lists what was switched on.

For remote access, `bin/remote-mode` belongs in `~/.local/bin` and `sunshine/` in `~/.config`. Replace `YOUR-ADDRESS` in the copies; this also applies to `scripts/`.

### VS Code

These are for the `code` package from Arch's own repositories. `argv.json` unlocks the functions that the Jupyter and Python extensions need in this build.

```bash
mkdir -p ~/.config/"Code - OSS"/User ~/.vscode-oss
cp vscode/settings.json vscode/keybindings.json ~/.config/"Code - OSS"/User/
cp vscode/argv.json ~/.vscode-oss/
grep -vE '^(dotfiles|wolframresearch)\.' vscode/extensions.txt | xargs -n1 code --install-extension
```

The text font is Meslo: `sudo pacman -S ttf-meslo-nerd`

These parts aren't in the store of this build:

* **Spacemacs theme and a shade for each window:** `vscode/window-colors/install.sh`. The settings above name this theme. It also adds `code-window`, the start command of the application menu, which avoids a slow start.
* **PDF beside LaTeX, with SyncTeX:** `simpletex/install.sh` ([more](simpletex/README.md))
* **Closed windows stay loaded, so VS Code opens at once:** `vscode/ready-window/install.sh` ([more](vscode/ready-window/README.md))
* **GitLens off,** if it is installed: `python3 vscode/extensions-off.py`, while VS Code is closed
* **Mathematica notebooks (`.vsnb`):** download the `.vsix` file from [Wolfram's release page](https://github.com/WolframResearch/vscode-wolfram/releases), then `code --install-extension <file>.vsix`. After an update of Mathematica, change `wolfram.systemPath` in the settings.

The kernels for Jupyter notebooks, once the environments exist:

```bash
for e in numerics pytorch_env; do ~/venvs/$e/bin/python -m ipykernel install --user --name $e; done
julia -e 'using IJulia; IJulia.installkernel("Julia", "--project=@."; julia=`/usr/bin/julia`, specname="julia", displayname="Julia")'
vscode/mathematica-kernel/install.sh    # Mathematica in .ipynb notebooks; uses the newest version in /usr/local/Wolfram
```

### Brave and Zotero, already loaded

`ready_apps/install.sh` ([more](ready_apps/README.md))

### Zotero

Close Zotero, then copy `zotero/prefs.js` into the profile folder (`~/.zotero/zotero/<profile>.default/`, or under `~/.var/app/org.zotero.Zotero/` for the Flatpak version). Reinstall the extensions listed in `zotero/extensions.txt`.

### At the end

These show which of the [repairs](claude_fixes/HISTORY.md) are still missing, and set them again: speakers, preloading, priority for windows, default programs, boot entries, fingerprint service.

```bash
claude_fixes/reapply.sh                # shows what is missing
claude_fixes/reapply.sh fix            # sets it again
sudo claude_fixes/reapply.sh system    # the same for the system
workflow/workflow.py install           # optional: records which program is used on which desktop
```
