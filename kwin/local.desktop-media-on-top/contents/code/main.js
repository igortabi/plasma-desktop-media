function keepMediaOnTop(window) {
    const app = (window.desktopFileName ?? "") + " " + (window.resourceClass ?? "");
    if (window.caption !== "Desktop Media — Pinned" || !/plasmashell/i.test(app))
        return;

    window.keepAbove = true;
    window.skipTaskbar = true;
    window.skipSwitcher = true;
}

workspace.windowList().forEach(keepMediaOnTop);
workspace.windowAdded.connect(keepMediaOnTop);
