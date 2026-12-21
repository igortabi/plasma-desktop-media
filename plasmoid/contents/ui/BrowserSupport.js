.pragma library

function browserId(identity, desktopEntry) {
    const name = `${identity ?? ""} ${desktopEntry ?? ""}`;
    if (/\b(?:firefox|librewolf|waterfox)\b/i.test(name))
        return "firefox";
    if (/\b(?:microsoft[ -]edge|msedge|edge)\b/i.test(name))
        return "edge";
    if (/\bvivaldi\b/i.test(name))
        return "vivaldi";
    if (/\bopera\b/i.test(name))
        return "opera";
    if (/\bbrave\b/i.test(name))
        return "brave";
    if (/\bchromium\b/i.test(name))
        return "chromium";
    if (/\b(?:google[ -])?chrome\b/i.test(name))
        return "chrome";
    return "";
}

function integrationService(name) {
    return /^org\.mpris\.MediaPlayer2\.plasma-browser-integration(?:-\d+)?$/.test(name);
}

function sessionMetadata(service, metadata) {
    const value = metadata?.value ?? metadata;
    const pid = Number(value?.["kde:pid"]?.value ?? value?.["kde:pid"] ?? 0);
    const url = String(value?.["xesam:url"]?.value ?? value?.["xesam:url"] ?? "");
    return pid > 0 && url ? { pid, service, url } : null;
}
