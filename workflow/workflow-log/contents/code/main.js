// One line in the journal for each change: the name of the program and the number of the desktop. Never titles, files,
// web pages or keys. "workflow.py" reads them.
const here = () => workspace.currentDesktop.x11DesktopNumber;
const log = (what, window, more) => print("WORKLOG", what, (window && String(window.resourceClass)) || "-", here(), more ?? "");
const real = (window) => window && window.normalWindow;

function watch(window) {
    if (!real(window)) return;
    let on = window.desktops.map((d) => d.x11DesktopNumber).join("+");
    window.desktopsChanged.connect(() => {
        const now = window.desktops.map((d) => d.x11DesktopNumber).join("+");
        if (now !== on) log("move", window, on + ">" + now);
        on = now;
    });
    window.minimizedChanged.connect(() => log(window.minimized ? "minimize" : "restore", window));
}
workspace.windowList().forEach(watch);
workspace.windowAdded.connect((window) => { watch(window); if (real(window)) log("open", window); });
workspace.windowRemoved.connect((window) => { if (real(window)) log("close", window); });
workspace.windowActivated.connect((window) => { if (real(window)) log("focus", window); });
workspace.currentDesktopChanged.connect((before) => log("desktop", workspace.activeWindow, before.x11DesktopNumber + ">" + here()));
log("start");
