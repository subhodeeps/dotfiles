// Runs inside VS Code's main process. The window that you close stays loaded, out of sight, and the icon brings it back at
// once, as you left it. Only the last one: when you close another window, the older one is really closed.
// It uses only public functions of Electron, nothing of VS Code itself. code-ready and code-window belong to it.
"use strict";
if (process.type === "browser") {
  delete process.env.NODE_OPTIONS; // it isn't meant for the programs that VS Code starts
  setImmediate(() => {
    try { start(require("electron")); } catch (error) { console.error("keep-window:", error); }
  });
}
function start({ app, BrowserWindow }) {
  const fs = require("fs");
  const { spawnSync } = require("child_process");
  const folder = `${process.env.XDG_RUNTIME_DIR || `/run/user/${process.getuid()}`}/code-ready`;
  const really = new WeakSet(); // windows that are being closed for good
  let kept, quitting = false;

  /** Tells code-ready: our process, whether there is a kept window, and how many you can see. */
  function tell() {
    const seen = BrowserWindow.getAllWindows().filter((win) => win.isVisible()).length;
    try { fs.mkdirSync(folder, { recursive: true }); fs.writeFileSync(`${folder}/keeper`, `${process.pid} ${kept ? 1 : 0} ${seen}\n`); } catch {}
  }
  const leaving = () => String(spawnSync("busctl", ["--user", "call", "org.kde.ksmserver", "/KSMServer", "org.kde.KSMServerInterface", "isShuttingDown"], { timeout: 700 }).stdout).includes("true");
  // Unsaved text on top? VS Code has to ask now, not when you close the next window. The last window never asks: VS Code keeps the text
  const asks = (win) => win.getTitle().startsWith("●") && BrowserWindow.getAllWindows().some((other) => other !== win && other.isVisible());
  const main = (win) => /\/workbench\/workbench[^/]*\.html/.test(win.webContents.getURL()); // not a single editor in its own window

  function close(win) {
    really.add(win);
    win.close();
    // Still there? Then it asks about unsaved files, and you have to see that
    setTimeout(() => { if (!win.isDestroyed()) { really.delete(win); win.show(); tell(); } }, 5000);
  }
  function keep(win) {
    const older = kept;
    kept = win;
    win.hide();
    if (older && !older.isDestroyed()) close(older);
    tell();
  }
  function show() {
    const win = kept;
    kept = undefined;
    if (win && !win.isDestroyed()) { win.show(); win.focus(); }
    tell();
  }
  app.on("before-quit", () => (quitting = true));
  app.on("browser-window-focus", () => (quitting = false)); // you have cancelled it
  app.on("browser-window-created", (_event, win) => {
    const { emit, focus } = win;
    win.emit = function (name, ...rest) {
      try {
        if (name === "close" && !quitting && !really.has(win) && win.isVisible() && main(win) && !asks(win) && !leaving()) {
          rest[0].preventDefault();
          keep(win);
          return true;
        }
      } catch (error) { console.error("keep-window:", error); } // then it closes normally
      return emit.call(this, name, ...rest);
    };
    win.focus = function () { // VS Code itself wants to show it, for example after "code FOLDER"
      if (win === kept) { kept = undefined; win.show(); tell(); }
      return focus.call(this);
    };
    win.on("closed", () => { if (win === kept) kept = undefined; tell(); });
    win.on("show", tell);
    tell(); // not earlier: "code FILE" starts a second process for a moment, which never has a window
  });
  process.on("SIGUSR2", show); // the icon was clicked
}
