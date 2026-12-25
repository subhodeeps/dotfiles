# SimpleTeX

A small extension for VS Code. It shows the built PDF beside the LaTeX text and jumps between both with SyncTeX. **It builds nothing:** the build stays in the terminal.

![The text on the left, the PDF on the right. A jump from line 20 has marked its equation in yellow](screenshot.png)

It replaces LaTeX Workshop, of which only this part was used.

## Use it

1. Build in the terminal: `latexmk -pdf main.tex`. [`.latexmkrc`](../.latexmkrc) makes sure that the build has SyncTeX data.
2. Open `main.tex` in VS Code and press Ctrl+Alt+V.

| Key | What it does |
|---|---|
| Ctrl+Alt+V in the text | show the PDF beside it, at the same place |
| Ctrl+Alt+J in the text | jump to this place in the PDF. It is marked in yellow for a moment |
| Ctrl+click in the PDF | jump back to the line in the text |
| Ctrl+F in the PDF | search |
| Ctrl+mouse wheel, Ctrl+plus, Ctrl+minus | zoom |
| Ctrl+0 | automatic size, and again: as wide as the window |

After each build, the PDF reloads by itself and stays at the same place. Links in the PDF work.

**Every other PDF opens in this viewer too.** A single page, such as a plot, is shown whole. A paper is as wide as the window, up to 125 %.

## Install it

```bash
simpletex/install.sh
```

Then restart VS Code. Do the same after a change to the extension. It needs `synctex`, which is part of TeX Live (`texlive-bin`).

The script downloads [pdf.js](https://github.com/mozilla/pdf.js), the PDF engine of Firefox (Apache License 2.0), and checks its checksum. For a newer version, change `version` and `sum` in [`install.sh`](install.sh). This prints the new values:

```bash
curl -s https://registry.npmjs.org/pdfjs-dist/latest | python3 -c 'import json, sys; d = json.load(sys.stdin); print(d["version"], d["dist"]["integrity"])'
```

`sum` is the part after `sha512-`.

To remove it: `code --uninstall-extension dotfiles.simpletex`

## How it works

| File | Its part |
|---|---|
| [`package.json`](package.json) | keys, commands, and that it opens PDF files |
| [`extension.js`](extension.js) | finds the PDF of a text, asks `synctex` for the places, opens the text, watches for a new build |
| [`viewer.mjs`](viewer.mjs), [`viewer.css`](viewer.css) | the page in the PDF tab: draws the pages, zoom, search, links, clicks |
| [`install.sh`](install.sh) | packs all of this with pdf.js and installs it |
| [`old-tabs.py`](old-tabs.py) | PDF tabs from the time of LaTeX Workshop open in this viewer |

* **Which PDF belongs to a text?** First the one named in a line `% !TeX root = main.tex` at the top of the text, then the one with the same name, then every build with SyncTeX data in this folder and the two above it. A PDF that is already open goes first. The first one in which `synctex` knows the line is taken.
* **The jumps** are two calls: `synctex view -i LINE:COLUMN:main.tex -o main.pdf` and `synctex edit -o PAGE:X:Y:main.pdf`.
* **Reloading:** LaTeX writes the PDF bit by bit. The viewer waits until the file ends with `%%EOF`, and keeps the old picture until the new one is drawn.
* **Colours, fonts and old picture formats:** pdf.js needs extra files for them. The page loads these itself (`useWorkerFetch: false`), because VS Code lets the worker of pdf.js load nothing. Without this, articles with CMYK colours, so many journals, stay white.
* **Right after the start of VS Code,** a PDF can open as raw text, because VS Code doesn't know this viewer yet. It turns such a tab into pages about 3 seconds later.
* **Memory:** only the pages near the visible one are kept as pictures.
* **Safety:** the page can't load anything from the internet, and pdf.js can't run program code from a PDF.

## If something doesn't work

| Message or problem | What to do |
|---|---|
| "There is no PDF for this text yet" | build it: `latexmk -pdf main.tex` |
| "This PDF was built without SyncTeX data" | build it completely again: `latexmk -pdf -g main.tex` |
| "SyncTeX knows no place for this line" | the line prints nothing, or the PDF is from another text |
| A jump lands a few lines off | the text has changed since the build. Build again |
| A PDF shows raw text | click "Text Editor" at the top right and choose "PDF" |
| A new version of SimpleTeX doesn't show | close the PDF tab and open the PDF again |
| The wrong PDF opens | `% !TeX root = main.tex` in the first line of the text |

## Tested

On 25 December 2026, with VS Code 1.138, pdf.js 6.5.438 and TeX Live 2026, in a separate VS Code:

* the PDF beside the text after 0.5 s
* both jumps, on a paper with 15 pages and on the one in the picture
* the new PDF 0.4 s after a build, at the same place
* a real paper with 25 pages
* 73 PDFs of a real project, both journal articles and plots, and a book with 316 pages: the first and the last page of each, compared with the picture of another program
* links, and PDFs that were opened during the start

**Not tested:** papers with several files, and zoom.
