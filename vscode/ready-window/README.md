# VS Code opens at once

A normal start takes 1.4 to 5 seconds until the content is there, and no setting shortened that. So VS Code isn't started again:

1. **The window that you close stays loaded.** It only leaves the screen. A click on the icon brings it back as you left it, completely drawn after 0.3 s.
2. **After the login, VS Code is loaded in the background.** So the first click of the day is fast too, with its content after 0.3 to 0.5 s.

## What is different now

* **Only the last closed window is kept.** When you close another one, the older one is really closed.
* **Programs in its terminal go on running**, for example a calculation. Stop them before you close the window.
* **The icon brings back the closed window first.** For a new one, click again, or right-click the icon and choose "New Empty Window".
* **Unsaved text:** if another window is open, VS Code asks as always. If it was the last one, the text stays in it.
* **Memory:** 1 to 1.6 GB while no window is on the screen.
* **`code --wait`,** for example as the editor of git: close the tab, not the window. Otherwise git goes on waiting.

## Commands

| Command | What it does |
|---|---|
| `code-ready status` | says what is loaded |
| `code-ready off` | ends VS Code if none of its windows is on the screen, until the next login. Before a long simulation, for example |
| `code-ready on` | loads it again |
| `./install.sh` | installs all of this, also after a change |
| `./install.sh remove` | takes everything away |

## How it works

| File | Its part |
|---|---|
| [`keep-window.cjs`](keep-window.cjs) | runs inside VS Code. It catches the closing and hides the window. It uses only public functions of Electron. If it fails, the window closes normally |
| [`code`](code) | the command `code` in `~/.local/bin`. It starts VS Code with that file |
| [`code-ready`](code-ready) | the service, and the click on the icon. It loads VS Code hidden when it isn't running |
| [`code-window`](../window-colors/code-window) | what the application menu starts. It asks `code-ready` first |

* `code FOLDER` in a terminal shows the hidden window too, if it has that folder.
* At the login, a small KWin script hides the windows the moment they appear. Your other windows keep their place and the keyboard.
* After an update of VS Code, the new version is loaded as soon as none of its windows is on the screen.
* When you log out, all windows are really closed.
* With less than 12 GB of free memory, nothing is loaded in the background.

## Tested

On 25 December 2026, in the test desktop: closing with Alt+F4 and with the X, the icon, `code FOLDER`, two windows closed one after the other, unsaved text, and ending VS Code with a hidden window. **Not yet confirmed:** a real login and logout.
