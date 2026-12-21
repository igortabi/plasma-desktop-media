const host = "local.desktop_video_pin";
const allowedHosts = new Set(["youtube.com", "www.youtube.com", "m.youtube.com", "music.youtube.com"]);
let port;

function videoId(address) {
    try {
        const url = new URL(address);
        if (url.protocol !== "https:" || !allowedHosts.has(url.hostname)) return null;
        const id = url.pathname === "/watch" ? url.searchParams.get("v")
            : url.pathname.match(/^\/(?:shorts|live)\/([\w-]+)\/?$/)?.[1];
        return /^[\w-]{11}$/.test(id ?? "") ? id : null;
    } catch {
        return null;
    }
}

async function pin(address) {
    const id = videoId(address);
    if (!id) throw new Error("The current media session does not identify a YouTube video.");
    const tabs = (await chrome.tabs.query({})).filter(tab => videoId(tab.url) === id);
    tabs.sort((a, b) => +b.audible - +a.audible || +b.active - +a.active);
    const tab = tabs[0];
    if (!tab) throw new Error("The current YouTube video is not open in this browser.");
    const target = {tabId: tab.id};
    await chrome.debugger.attach(target, "1.3");
    try {
        const response = await chrome.debugger.sendCommand(target, "Runtime.evaluate", {
            expression: `(async () => {
                if (location.protocol !== "https:" || !${JSON.stringify([...allowedHosts])}.includes(location.hostname))
                    throw new Error("The tab navigated away from YouTube.");
                const videos = Array.from(document.querySelectorAll("video"));
                const video = videos.find(v => v.videoWidth > 0 && !v.paused)
                    ?? videos.find(v => v.videoWidth > 0 && v.readyState > 0);
                if (!video || !document.pictureInPictureEnabled || video.disablePictureInPicture)
                    throw new Error("This player has no video available for Picture-in-Picture.");
                if (document.pictureInPictureElement !== video)
                    await video.requestPictureInPicture();
            })()`,
            awaitPromise: true,
            userGesture: true,
            returnByValue: true
        });
        if (response.exceptionDetails)
            throw new Error(response.exceptionDetails.exception?.description ?? "Picture-in-Picture was unavailable.");
    } finally {
        await chrome.debugger.detach(target);
    }
}

function connect() {
    if (port) return;
    const connection = chrome.runtime.connectNative(host);
    port = connection;
    connection.onMessage.addListener(async message => {
        if (typeof message?.url !== "string") return;
        try {
            await pin(message.url);
        } catch (error) {
            console.warn("Desktop Video Pin:", error.message);
        }
    });
    connection.onDisconnect.addListener(() => {
        if (chrome.runtime.lastError) console.warn(chrome.runtime.lastError.message);
        if (port === connection) port = undefined;
    });
}

chrome.runtime.onInstalled.addListener(connect);
chrome.runtime.onStartup.addListener(connect);
chrome.alarms.onAlarm.addListener(alarm => { if (alarm.name === "desktop-pin") connect(); });
chrome.alarms.create("desktop-pin", {periodInMinutes: 0.5});
connect();
