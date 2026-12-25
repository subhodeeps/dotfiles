# Shortcuts in Kitty

The keys of Kitty, and of the programs in it, on Arch Linux. "Own" marks a key that is set in `kitty.conf`; the others are the defaults of the program.

## Splits, tabs, windows

A split is one of several terminals inside a tab.

| Key | Action |
|---|---|
| Ctrl+Shift+D | open a split on the right (own) |
| Ctrl+Shift+Alt+D | open a split below (own) |
| Ctrl+Shift+W | close the split |
| Ctrl+D, or `exit` | end the shell, which also closes its split |
| Ctrl+Shift+] and Ctrl+Shift+[ | next and previous split |
| Ctrl+Shift+L | next layout, which arranges the splits in another way |
| Ctrl+Shift+T | new tab |
| Ctrl+Shift+Q | close the tab with all its splits |
| Ctrl+Shift+Right and Ctrl+Shift+Left | next and previous tab |
| Ctrl+Shift+N | new window |

## Size

Krohnkite tiles the windows, so when one grows, its neighbours shrink. A window that is alone on the desktop always fills it. To give a window any size you like, press Meta+F first.

| Key or mouse | Action |
|---|---|
| Drag the edge of the window | change the size of the window |
| Meta + right mouse button, and drag | the same, from anywhere in the window |
| Meta+Ctrl+L and Meta+Ctrl+H | grow and shrink the width of the window (Krohnkite) |
| Meta+Ctrl+J and Meta+Ctrl+K | grow and shrink the height of the window (Krohnkite) |
| Meta+F | take the window out of the tiling, and put it back (Krohnkite) |
| Drag the line between two splits | change the size of the splits |
| Ctrl+Shift+Alt+Right and Ctrl+Shift+Alt+Left | grow and shrink the width of the split (own) |
| Ctrl+Shift+Alt+Up and Ctrl+Shift+Alt+Down | grow and shrink the height of the split (own) |
| Ctrl+Shift+Alt+Home | all splits back to the same size (own) |
| Ctrl+Shift+R | change the size of the split, with the keys shown on the screen |

## Text and tools

| Key | Action |
|---|---|
| Ctrl+C | copy (own) |
| Ctrl+V | paste text, or an image into Claude Code (own) |
| Ctrl+Shift+C | stop the running program, as Ctrl+C does elsewhere (own) |
| Ctrl+Shift+O | open a PDF or EPUB file named on the screen in bookokrat (own) |
| Ctrl+Shift+M | the last reply of Claude Code with typeset math (own) |
| Ctrl+Shift+E | open a link shown on the screen |
| Ctrl+Shift+/ | search in the history |
| Ctrl+Shift++ and Ctrl+Shift+- | larger and smaller font; Ctrl+Shift+Backspace resets it |
| Ctrl+Shift+F11 | full screen |
| Ctrl+Shift+F5 | read `kitty.conf` again |

## Programs

| Where | Key | Action |
|---|---|---|
| bookokrat | Q | quit, which closes its split |
| bookokrat | J and K, L and H | scroll; next and previous page |
| bookokrat | Space T | list of themes |
| bookokrat | Ctrl+click, or N and then G D | go to the LaTeX source in micro |
| micro | Alt+J | show the line in the PDF (own) |
| btop | Ctrl+R | read the config and the theme again |
