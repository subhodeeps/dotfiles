# How I work

A small recording of which program is used on which desktop, and how I switch between them. It is there to arrange the desktops around the real work.

| Command | What it does |
|---|---|
| `./workflow.py` | report of the last 7 days |
| `./workflow.py 2` | report of the last 2 days |
| `./workflow.py install` | start recording, also after a change |
| `./workflow.py remove` | stop recording |

The report shows the time for each program and desktop, the programs and desktops I switch between most, and the windows I move or minimise.

**What is recorded:** the name of the program, the number of the desktop, the time. **Never** titles, files, web pages or keys. The KWin script [`workflow-log/`](workflow-log/) writes it to the system journal, and it stays on this computer. More than 10 minutes without a change count as 10 minutes, because I was probably away.

Recording since 25 December 2026.

## Keys for the desktops

| Key | What it does |
|---|---|
| Ctrl+F1 to F4 | go to desktop 1 to 4 |
| Ctrl+Shift+F1 to F4 | send the window to desktop 1 to 4 |
| Meta+Ctrl+Left and Right | one desktop further |
| Meta+Ctrl+Shift+Left and Right | send the window one desktop further |
| Click on an icon in the taskbar | go to the desktop of the window. With several windows, choose from small previews |
| Meta+W | overview |
| Meta+F | take a window out of the tiling, or back into it |
