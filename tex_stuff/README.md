# LaTeX on this laptop

There are three parts. They don't need each other.

| Part | What for | Programs |
|---|---|---|
| [In the terminal](#in-the-terminal) | write a paper, with the PDF beside it | kitty, micro, latexmk, bookokrat |
| [In VS Code](#in-vs-code) | the same in VS Code, still built in the terminal | latexmk, simpletex |
| [Formulas on the screen](#formulas-on-the-screen) | read math in Claude Code, Markdown files and at the prompt | purrtex |

## In the terminal

![A LaTeX file in micro, a formula at the prompt and the PDF in bookokrat](../screenshot/latex_snow.png)

1. Open the text in kitty: `micro main.tex`
2. Build in another split (Ctrl+Shift+D): `latexmk -pdf main.tex`. Or build again after each save, until Ctrl+C: `latexmk -pdf -pvc -view=none main.tex`
3. Open the PDF in a split on the right: press **Ctrl+Shift+O**, then the letter beside `main.pdf` on the screen. Or type `book main.pdf`.

| Where | Key | What it does |
|---|---|---|
| kitty | Ctrl+Shift+D | new split on the right |
| kitty | Ctrl+Shift+O | open a PDF or EPUB file whose name is on the screen |
| micro | Alt+J | jump from the line to its place in the PDF |
| bookokrat | Ctrl+click, or N and then G D | jump back to the line in micro |
| bookokrat | J and K, L and H | scroll, next and previous page |
| bookokrat | Q | quit |

What belongs together:

| File | Its part |
|---|---|
| [`kitty/kitty.conf`](../kitty/kitty.conf) | the keys, and `allow_remote_control yes` for the jump back |
| [`kitty/book.py`](../kitty/book.py) | finds file names on the screen and opens bookokrat in a split |
| [`kitty/to_source.py`](../kitty/to_source.py) | the jump back: moves the micro in the same tab to the line |
| [`micro/init.lua`](../micro/init.lua), [`micro/bindings.json`](../micro/bindings.json) | the jump to the PDF with Alt+J |
| [`bookokrat/`](../bookokrat/) | its settings. `synctex_editor` calls `to_source.py` |

Alt+J looks for a PDF with the same name as the text: `main.tex` and `main.pdf`. The PDF has to be open in bookokrat. All keys of kitty are in [`kitty/SHORTCUTS.md`](../kitty/SHORTCUTS.md).

## In VS Code

Build in the terminal as above. VS Code only shows the PDF and jumps.

| Key | What it does |
|---|---|
| Ctrl+Alt+V | show the PDF beside the text, at the same place |
| Ctrl+Alt+J | jump from the line to its place in the PDF |
| Ctrl+click in the PDF | jump back to the line in the text |
| Ctrl+F in the PDF | search |
| Ctrl and mouse wheel, Ctrl+plus, Ctrl+minus | zoom |
| Ctrl+0 | automatic size, and again: as wide as the window |

This is our own small extension, [`simpletex/`](../simpletex/). It replaces LaTeX Workshop, builds nothing and only starts with a PDF or one of the keys. After a build in the terminal, the PDF reloads by itself and stays at the same place. [pdf.js](https://github.com/mozilla/pdf.js), the PDF engine of Firefox, draws the pages. The program `synctex` of TeX Live finds the places.

Install it, also after a change: `simpletex/install.sh`, then restart VS Code. For a new version of pdf.js, change `version` and `sum` in that file.

## The jump: SyncTeX

While LaTeX builds the PDF, it also writes `main.synctex.gz`. That file notes which line of the text ended up at which place on which page. micro, bookokrat and VS Code all use it. Three things have to be true:

* **The file exists.** LaTeX only writes it with `-synctex=1`. [`.latexmkrc`](../.latexmkrc) adds that to every `latexmk` build. With `pdflatex` alone, type it yourself: `pdflatex -synctex=1 main.tex`.
* **It is from the same build as the PDF.** Build again after changes, or the jump lands a few lines off.
* **It lies beside the PDF**, with the same name.

If a jump doesn't work:

1. No `main.synctex.gz`? The PDF is from an older build. Build it completely again: `latexmk -pdf -g main.tex`
2. Is the data right? This asks for line 30 and should print a page:

   ```bash
   synctex view -i 30:1:main.tex -o main.pdf | grep Page
   ```

3. If a paper has several files and VS Code takes the wrong PDF, write this in the first line of the parts:

   ```latex
   % !TeX root = main.tex
   ```

## Formulas on the screen

[purrtex](https://github.com/subhodeeps/purrtex) draws LaTeX in kitty. It is written in Rust and needs no LaTeX installation.

| How | What you see |
|---|---|
| `claude` | Claude Code with typeset formulas. In [`.zshrc`](../.zshrc), `claude` stands for `purrtex claude` |
| Ctrl+Shift+M in kitty | its last reply over the window. Any key closes it |
| `purrtex notes.md` | a Markdown file |
| `$E = mc^2$` at the prompt, then Enter | one formula, small |
| `$$\int_0^\infty e^{-x^2}\,dx$$` at the prompt | one formula, large |

Claude often writes math as plain text, so ask it for LaTeX. Outside of kitty and Ghostty, and in tmux, programs run without purrtex.

The prompt needs `~/Documents/purrtex/purrtex.zsh`, which `.zshrc` loads. An update:

```bash
git -C ~/Documents/purrtex pull
cargo install --path ~/Documents/purrtex --root ~/.local
```

## On a new system

LaTeX itself: `texlive-basic`, `texlive-latexextra` and what a paper needs, plus `texlive-binextra` for `latexmk` and `synctex`. The rest is in the [main README](../README.md): the settings, bookokrat and purrtex. Then `claude_fixes/reapply.sh`.

> [!NOTE]
> Written on 25 December 2026 from the settings on this laptop. Tried that day: `latexmk -pdf` and `-pvc` create the SyncTeX file. In VS Code, both jumps and the reload after a build work on a test paper of 15 pages, and a real one of 25 pages opens. The keys of kitty, micro and bookokrat were read from the settings, not tried again.
