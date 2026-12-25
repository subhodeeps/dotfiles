// A click in the taskbar brings a window to the current desktop (ActivationDesktopPolicy=BringToCurrentDesktop).
// KWin only adds the current desktop to it, so the window would be on both. This leaves it on the current one.
workspace.windowActivated.connect((window) => {
    if (window && window.normalWindow && !window.onAllDesktops && window.desktops.length > 1) {
        window.desktops = [workspace.currentDesktop];
    }
});
