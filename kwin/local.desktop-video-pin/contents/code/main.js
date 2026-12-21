const pinned = new Map();

function browserId(window) {
    const name = (window.desktopFileName ?? "") + " " + (window.resourceClass ?? "");
    const patterns = [
        ["firefox", /\b(?:firefox|librewolf|waterfox)\b/i],
        ["edge", /\b(?:microsoft[ -]edge|msedge)\b/i],
        ["vivaldi", /\bvivaldi\b/i],
        ["opera", /\bopera\b/i],
        ["brave", /\bbrave\b/i],
        ["chromium", /\bchromium\b/i],
        ["chrome", /\b(?:google[ -])?chrome\b/i]
    ];
    return patterns.find(([, pattern]) => pattern.test(name))?.[0] ?? "";
}

function report(browser) {
    if (!browser || browser === "firefox")
        return;

    const open = Array.from(pinned.values()).includes(browser);
    callDBus("local.DesktopVideoPin." + browser, "/VideoPin", "local.DesktopVideoPin",
             "setPictureInPictureOpen", open);
    if (browser === "brave")
        callDBus("local.DesktopVideoPin", "/VideoPin", "local.DesktopVideoPin",
                 "setPictureInPictureOpen", open);
}

function check(window) {
    const browser = browserId(window);
    if (!browser || !/^picture.in.picture$/i.test(window.caption))
        return;

    if (!pinned.has(window)) {
        pinned.set(window, browser);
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
        report(browser);
    }
}

function watch(window) {
    check(window);
    window.captionChanged.connect(() => check(window));
}
workspace.windowList().forEach(watch);
workspace.windowAdded.connect(watch);
workspace.windowRemoved.connect(window => {
    const browser = pinned.get(window);
    if (pinned.delete(window))
        report(browser);
});
