// Shows a PDF beside its LaTeX text, reloads it after a build, and jumps between both with SyncTeX. It builds nothing.
// The data for the jumps comes from the program "synctex" of TeX Live, which reads main.synctex.gz beside main.pdf.
const vscode = require("vscode");
const fs = require("fs");
const path = require("path");
const { execFile } = require("child_process");

const TYPE = "simpletex.pdf";
const panels = new Map(); // path of an open PDF -> { panel, ready, waiting }

function synctex(...args) {
  return new Promise((resolve) =>
    execFile("synctex", args, { timeout: 5000, maxBuffer: 1 << 24 }, (error, out) => {
      if (error?.code === "ENOENT") vscode.window.showErrorMessage('The program "synctex" is missing. It is part of TeX Live.');
      resolve(error ? "" : out);
    })
  );
}
/** The first value of each field that synctex prints, such as Page:3 */
function fields(text) {
  const found = {};
  for (const [, name, value] of text.matchAll(/^(\w+):(.*)$/gm)) found[name] ??= value;
  return found;
}

/** The PDFs that could belong to a text, the most likely first. */
function pdfsFor(tex) {
  const list = [tex.replace(/\.\w+$/, ".pdf")];
  // % !TeX root = ../main.tex in one of the first lines
  const start = fs.existsSync(tex) ? fs.readFileSync(tex, "utf8").slice(0, 2000) : "";
  const root = start.match(/^\s*%\s*!\s*TeX\s+root\s*=\s*(.+?)\s*$/im);
  if (root) list.unshift(path.resolve(path.dirname(tex), root[1]).replace(/\.tex$/, "") + ".pdf");
  // Every other build with SyncTeX data in this folder and the two above it, for a paper with several files
  let folder = path.dirname(tex);
  for (let i = 0; i < 3; i++, folder = path.dirname(folder)) {
    let files = [];
    try { files = fs.readdirSync(folder); } catch { /* not readable */ }
    for (const file of files) if (file.endsWith(".synctex.gz")) list.push(path.join(folder, file.replace(/\.synctex\.gz$/, ".pdf")));
  }
  return [...new Set(list)].filter((file) => fs.existsSync(file));
}
/** Where the line is in a PDF: { pdf, page, x, y, width, height } */
async function placeInPdf(tex, line, column) {
  const pdfs = pdfsFor(tex).sort((a, b) => panels.has(b) - panels.has(a)); // an open one first
  for (const pdf of pdfs) {
    const place = fields(await synctex("view", "-i", `${line}:${column}:${tex}`, "-o", pdf));
    if (place.Page) return { pdf, page: +place.Page, x: +place.h, y: +place.v, width: +place.W, height: +place.H };
  }
}
async function showPdf(pdf, place) {
  if (!panels.has(pdf)) {
    const where = { viewColumn: vscode.ViewColumn.Beside, preserveFocus: true };
    await vscode.commands.executeCommand("vscode.openWith", vscode.Uri.file(pdf), TYPE, where);
  } else if (!panels.get(pdf).panel.visible) {
    panels.get(pdf).panel.reveal(undefined, true);
  }
  const open = panels.get(pdf);
  if (!open || !place) return;
  if (open.ready) open.panel.webview.postMessage({ place });
  else open.waiting = place; // the page is still loading
}

async function command(jump) {
  const editor = vscode.window.activeTextEditor;
  if (!editor) return;
  const tex = editor.document.uri.fsPath;
  const { line, character } = editor.selection.active;
  const place = tex.endsWith(".bib") ? undefined : await placeInPdf(tex, line + 1, character + 1);
  const pdf = place?.pdf ?? pdfsFor(tex)[0];
  if (!pdf) return vscode.window.showWarningMessage("There is no PDF for this text yet. Build it first: latexmk -pdf");
  if (jump && !place) {
    const data = fs.existsSync(pdf.replace(/\.pdf$/, ".synctex.gz"));
    vscode.window.showWarningMessage(
      data ? "SyncTeX knows no place for this line. Is the PDF from this text?"
           : "This PDF was built without SyncTeX data. Build it again: latexmk -pdf -synctex=1 -g"
    );
  }
  await showPdf(pdf, place);
}

/** Ctrl+click in the PDF: open the text at that line. */
async function toText(pdf, { page, x, y }) {
  const found = fields(await synctex("edit", "-o", `${page}:${x}:${y}:${pdf}`));
  if (!found.Input) return vscode.window.showWarningMessage("SyncTeX knows no text for this place. Build again with -synctex=1.");
  const tex = path.resolve(path.dirname(pdf), found.Input);
  const shown = vscode.window.visibleTextEditors.find((editor) => editor.document.uri.fsPath === tex);
  const column = shown?.viewColumn ?? vscode.window.visibleTextEditors[0]?.viewColumn ?? vscode.ViewColumn.One;
  const editor = await vscode.window.showTextDocument(vscode.Uri.file(tex), { viewColumn: column });
  const line = Math.min(Math.max(+found.Line - 1, 0), editor.document.lineCount - 1);
  const range = editor.document.lineAt(line).range;
  editor.selection = new vscode.Selection(range.start, range.start);
  editor.revealRange(range, vscode.TextEditorRevealType.InCenterIfOutsideViewport);
  const flash = vscode.window.createTextEditorDecorationType({
    isWholeLine: true, backgroundColor: new vscode.ThemeColor("editor.findMatchHighlightBackground"),
  });
  editor.setDecorations(flash, [range]);
  setTimeout(() => flash.dispose(), 1200);
}

class Viewer {
  constructor(folder) { this.folder = folder; }
  openCustomDocument(uri) { return { uri, dispose() {} }; }
  resolveCustomEditor(document, panel) {
    const pdf = document.uri.fsPath;
    const own = vscode.Uri.file(this.folder);
    const web = panel.webview;
    const link = (...parts) => web.asWebviewUri(vscode.Uri.joinPath(own, ...parts)).toString();
    const file = web.asWebviewUri(document.uri).toString();
    web.options = { enableScripts: true, localResourceRoots: [own, vscode.Uri.file(path.dirname(pdf))] };
    const open = { panel, ready: false, waiting: undefined };
    panels.set(pdf, open);

    // LaTeX writes the PDF bit by bit. Reload when it is complete: a finished PDF ends with %%EOF
    let timer, tries = 0;
    const reload = () => {
      clearTimeout(timer);
      timer = setTimeout(() => {
        if (complete(pdf)) { tries = 0; web.postMessage({ load: `${file}?${Date.now()}` }); }
        else if (tries++ < 60) reload();
      }, 250);
    };
    const pattern = new vscode.RelativePattern(vscode.Uri.file(path.dirname(pdf)), path.basename(pdf).replace(/[[\]{}*?]/g, "?"));
    const watcher = vscode.workspace.createFileSystemWatcher(pattern, false, false, true);
    watcher.onDidChange(reload);
    watcher.onDidCreate(reload);
    panel.onDidDispose(() => {
      clearTimeout(timer);
      watcher.dispose();
      if (panels.get(pdf) === open) panels.delete(pdf);
    });
    web.onDidReceiveMessage((message) => {
      if (message.ready) {
        open.ready = true;
        if (open.waiting) web.postMessage({ place: open.waiting });
        open.waiting = undefined;
      }
      if (message.click) toText(pdf, message.click);
      if (message.link && /^(https?|mailto):/i.test(message.link)) vscode.env.openExternal(vscode.Uri.parse(message.link));
    });
    const settings = JSON.stringify({ file, engine: link("pdfjs", "pdf.min.mjs"), worker: link("pdfjs", "pdf.worker.min.mjs"), data: link("pdfjs") + "/" });
    web.html = `<!doctype html><html><head><meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src ${web.cspSource} 'wasm-unsafe-eval'; worker-src blob:;
 connect-src ${web.cspSource} blob: data:; style-src ${web.cspSource} 'unsafe-inline'; img-src blob: data:; font-src blob: data: ${web.cspSource};">
<link rel="stylesheet" href="${link("viewer.css")}">
</head><body data-settings="${settings.replace(/&/g, "&amp;").replace(/"/g, "&quot;")}"><div id="pages"></div><div id="note"></div>
<script type="module" src="${link("viewer.mjs")}"></script></body></html>`;
  }
}
function complete(file) {
  try {
    const size = fs.statSync(file).size;
    const end = Buffer.alloc(Math.min(size, 1024));
    const handle = fs.openSync(file, "r");
    fs.readSync(handle, end, 0, end.length, size - end.length);
    fs.closeSync(handle);
    return end.includes("%%EOF");
  } catch {
    return false; // in the middle of the build there is no file for a moment
  }
}

function activate(context) {
  showPages(context);
  context.subscriptions.push(
    vscode.window.registerCustomEditorProvider(TYPE, new Viewer(context.extensionPath), {
      webviewOptions: { retainContextWhenHidden: true, enableFindWidget: true },
      supportsMultipleEditorsPerDocument: false,
    }),
    vscode.commands.registerCommand("simpletex.show", () => command(false)),
    vscode.commands.registerCommand("simpletex.toPdf", () => command(true))
  );
}
module.exports = { activate, fields };

/** VS Code shows the raw text of a PDF that was opened before it knew this viewer. Show such a tab as pages instead. */
function showPages(context) {
  const raw = (tab) => tab?.input instanceof vscode.TabInputText && tab.input.uri.scheme === "file" && /\.pdf$/i.test(tab.input.uri.path);
  // Only those from the start. Later, "Reopen Editor With > Text Editor" is what you want
  const waiting = new Set(vscode.window.tabGroups.all.flatMap((group) => group.tabs).filter(raw).map((tab) => tab.input.uri.toString()));
  const repair = () => {
    const tab = vscode.window.tabGroups.activeTabGroup.activeTab;
    if (raw(tab) && waiting.delete(tab.input.uri.toString())) vscode.commands.executeCommand("reopenActiveEditorWith", "simpletex.pdf");
  };
  if (waiting.size) context.subscriptions.push(vscode.window.tabGroups.onDidChangeTabs(repair));
  repair();
}
