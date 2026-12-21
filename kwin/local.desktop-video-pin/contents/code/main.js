const pinned = new Set();

function report() {
    callDBus("local.DesktopVideoPin", "/VideoPin", "local.DesktopVideoPin",
             "setPictureInPictureOpen", pinned.size > 0);
}

function check(window) {
    const brave = /brave/i.test((window.desktopFileName ?? "") + " " + (window.resourceClass ?? ""));
    if (!brave || !/^picture.in.picture$/i.test(window.caption))
        return;
    if (!pinned.has(window)) {
        pinned.add(window);
        window.keepAbove = true;

        const game = workspace.windowList().find(candidate =>
            candidate.fullScreen &&
            /^(gamescope|fortniteclient-win64-shipping\.exe)$/i.test(String(candidate.resourceClass)));
        const output = game?.output ?? workspace.activeScreen;
        if (output && window.output !== output) {
            workspace.sendClientToScreen(window, output);
        }
        if (game?.active) {
            workspace.activeWindow = window;
        }
        report();
    }
}

function watch(window) {
    check(window);
    window.captionChanged.connect(() => check(window));
}
workspace.windowList().forEach(watch);
workspace.windowAdded.connect(watch);
workspace.windowRemoved.connect(window => {
    if (pinned.delete(window))
        report();
});
report();
