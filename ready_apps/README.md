# Brave and Zotero, already loaded

Both are loaded in the background after the login, out of sight. A click on the icon only shows them.

| From the click until everything is drawn | Normal start | With this |
|---|---|---|
| Zotero, with its list of papers | 5 s | 0.3 s |
| Brave, with a new tab | 1.1 s | 0.3 s |

Measured on 25 December 2026 in the test desktop, while a calculation was running and the program files were already in memory. Brave had an empty profile there, Zotero a copy of the real library.

**Install it, also after a change:** `./install.sh`

| Command | What it does |
|---|---|
| `app-ready status` | says what is loaded |
| `app-ready off` | ends the hidden ones until the next login, also VS Code. Before a long simulation, for example |
| `app-ready off zotero` | only this one |
| `app-ready on` | loads them again |
| `./install.sh remove` | takes everything away |

## Good to know

* **After closing, the program is loaded again.** That takes 5 to 10 seconds. A click before that is as slow as a normal start. [VS Code](../vscode/ready-window/README.md) does this better: there, the closed window itself stays loaded. That only works with programs that are built on Electron.
* **Links from other programs** open in the default browser. If that isn't Brave, this has no effect on them.
* **Memory:** about 0.4 GB for each. With less than 12 GB of free memory, nothing is loaded.
* **While KDE's wallet is locked,** nothing is loaded. Otherwise its password window would come up by itself.
* **After an update,** the hidden program is loaded again in the new version.
* Zotero is running in the background, so the button in the browser for saving papers always works.

## How it works

[`app-ready`](app-ready) runs as a service for each program. When the program isn't running, it starts it normally. A small KWin script hides its windows the moment they appear. The entries in the application menu call `app-ready open`, which shows them on the current desktop.

Tested in the test desktop: loading, click, click while it is still loading, click right after closing, a link, closing, and stopping the service. On the real desktop, both load and stay hidden. **Not yet confirmed:** a real login.
