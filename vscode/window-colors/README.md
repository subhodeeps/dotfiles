# Spacemacs theme and a shade for each window

A small VS Code extension of our own. It has two parts:

* **The theme "Spacemacs Dark"**, with the same colours as the kitty theme (`kitty/current-theme.conf`). What each colour means comes from the original, [spacemacs-theme](https://github.com/nashamri/spacemacs-theme) for Emacs.
* **A shade for every window:** the strip with the icons and the window border have one of 36 dark shades, so that open windows are easy to tell apart.

![The 36 shades on the background of the theme](shades.png)

**Install it, also after a change:** `./install.sh`, then restart VS Code.

| Shortcut, or Ctrl+Shift+P and then | Result |
|---|---|
| Ctrl+Shift+N, or `Window Colors: New Window` | a new window with its own shade |
| `Window Colors: Another Shade for This Window` | the next free shade |
| `Window Colors: No Shade for This Window` | the colour of the theme, also in future |

## The shades

The model is `#5d4d7a`, the muted purple that Spacemacs uses for borders and active bars. The shades have the same muted tone in 12 hues around the rainbow, then 12 lighter and 12 darker ones in between. Shades that follow each other are far apart. After 36 they start again.

The icons have a contrast of at least 3.6:1 on every shade. [WCAG asks for 3:1](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast.html). [Material Design](https://m2.material.io/design/color/dark-theme) recommends muted colours on dark surfaces for the same reason as here: strong ones tire the eyes.

## How it works

VS Code can keep a colour for one window only in the project itself. When you open a folder for the first time, the extension writes eight colours to `.vscode/settings.json`, or to the `.code-workspace` file if you use one.

* **Your settings stay.** A project that already has a colour for this strip isn't changed.
* **Git stays clean.** A new settings file is hidden from `git status` through `.git/info/exclude`, which only exists on this computer. If the project keeps its settings file in git, the extension asks first.
* **A window without a folder** gets an unnamed workspace with a shade. VS Code calls it "Untitled (Workspace)" and deletes it when you close the window.
* **The application menu** starts `code-window` instead of `code`. A new window then has its shade from the first moment.
* **The border** is 1 pixel wide. VS Code has no setting for a wider one. It only shows with `"window.controlsStyle": "custom"`, which is in our `settings.json`.

No shade: an empty window that VS Code opens in another way (File > New Window, or `code` in a terminal), because it would have to load a second time. Also a window with only a single file, a folder you can't write to, and a folder until you trust it.

## The start

VS Code opens the tabs of the last time again. If a rendered Markdown file (preview) or a git comparison was on top, its text only came after 4 to 5 seconds, because both have to wait for extensions. So `code-window` shows the text of the file instead when it starts VS Code. For the rendered view, press Ctrl+Shift+V.

Most of the time it has nothing to do, because the last window is already loaded: see [`ready-window/`](../ready-window/README.md).

Measured on 25 December 2026 with the `~/dotfiles` window, in seconds from the start command:

| Tab on top | Window | Icons | Files | Text |
|---|---|---|---|---|
| `README.md` as preview, started with `code` | 0.7 | 1.4 | 2.0 | **5.2** |
| the same with `code-window` | 0.8 | 1.4 | 1.9 to 2.3 | **1.7 to 1.8** |

Most of the time, this start no longer happens, because [closed windows stay loaded](../ready-window/README.md).

GitLens is switched off since then, with [`extensions-off.py`](../extensions-off.py). In a terminal, `code .` starts VS Code directly. `code-window .` starts it with this step.

## Remove it

Use "No Shade" in the projects first, because the colours stay there otherwise. Then:

```bash
code --uninstall-extension dotfiles.window-colors
rm -r ~/.local/bin/code-window ~/.local/share/applications/code-oss.desktop ~/.local/share/window-colors
```

And choose another theme with Ctrl+K Ctrl+T.
