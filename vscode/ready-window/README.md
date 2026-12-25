# The last VS Code window, already loaded

VS Code needs 1.4 to 5 seconds until a window has its content, depending on the tab on top. No setting shortened that. So this loads the last window in the background after the login, out of sight. A click on the icon only shows it: content after 0.3 to 0.5 s, measured in the test desktop during a calculation at full load.

**Install it, also after a change:** `./install.sh`

| Command | What it does |
|---|---|
| `code-ready status` | says whether a hidden window is ready |
| `code-ready off` | ends the hidden VS Code, until the next login. Before a long simulation, for example |
| `code-ready on` | loads it again |
| `./install.sh remove` | takes everything away |

## How it works

* The service `code-ready` waits until VS Code isn't running. Then it starts VS Code normally, which brings back the last windows. A small KWin script minimises them the moment they appear and keeps them out of the taskbar. Your other windows keep their place and the keyboard.
* The application menu starts `code-window`. If a hidden window is ready, it shows that one, on the current desktop. If VS Code is open, it opens a new window as before.
* `code FOLDER` in a terminal shows the hidden window too, if it has that folder.
* After an update of VS Code, the hidden one is loaded again with the new version.
* With less than 12 GB of free memory, it does nothing.

**What it costs:** 1 to 1.6 GB of memory, and some seconds of processor time each time you close VS Code.

**Only the first click after closing is fast.** While VS Code is open, every new window loads as before.

Tested on 25 December 2026 in the test desktop: loading, click, click while it is still loading, closing, a folder from a terminal, and stopping the service. Not yet confirmed after a real login.
