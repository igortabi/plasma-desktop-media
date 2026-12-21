pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.private.mpris as Mpris
import org.kde.plasma.workspace.dbus as DBus
import "Karaoke.js" as Karaoke
import "YouTubeCredits.js" as YouTubeCredits
import "BrowserSupport.js" as BrowserSupport
import "OutputTools" as MonitorTools

PlasmoidItem {
    id: widget
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation
    readonly property bool lyricsEnabled: Plasmoid.configuration.showLyrics
    readonly property bool controlsPinned: Plasmoid.configuration.pinnedControls
    readonly property bool automaticAudioSync: Plasmoid.configuration.automaticAudioSync
    readonly property color panelColor: Plasmoid.configuration.panelColor
    readonly property color playerTextColor: Plasmoid.configuration.playerTextColor
    readonly property color sungLyricColor: Plasmoid.configuration.sungLyricColor
    readonly property color upcomingLyricColor: Plasmoid.configuration.upcomingLyricColor
    readonly property color activeLineColor: Plasmoid.configuration.activeLineColor
    readonly property real panelAlpha: Math.min(1, Math.max(0.3, Plasmoid.configuration.panelOpacity / 100))
    readonly property int lyricTextSize: Math.min(28, Math.max(11, Plasmoid.configuration.lyricTextSize))
    readonly property bool showArtwork: Plasmoid.configuration.showArtwork
    readonly property bool followLyrics: Plasmoid.configuration.followLyrics

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: "Automatically sync lyrics from audio"
            checkable: true
            checked: widget.automaticAudioSync
            onTriggered: Plasmoid.configuration.automaticAudioSync = !widget.automaticAudioSync
        }
    ]

    function toggleControlsPin(): void {
        Plasmoid.configuration.pinnedControls = !controlsPinned;
    }


    fullRepresentation: Item {
        id: card
        Layout.preferredWidth: 344
        Layout.preferredHeight: widget.lyricsEnabled ? 360 : 180
        Layout.minimumWidth: 290
        Layout.minimumHeight: widget.lyricsEnabled ? 330 : 154

        property Mpris.PlayerContainer player: null
        property int playbackSequence: 0

        readonly property string youtubeVideo: browserId ? YouTubeCredits.videoId(browserMediaUrl) : ""
        readonly property string youtubeLookupKey: widget.lyricsEnabled ? youtubeVideo : ""
        property string requestedYouTubeVideo: ""
        property var youtubeRequest: null
        property var youtubeSongs: []
        property int youtubeSongIndex: 0
        property bool youtubeManualSelection: false
        readonly property bool youtubeHasSongTimes: youtubeSongs.some(song => Number.isFinite(song.startMs))
        readonly property int youtubePlaybackSong: youtubeHasSongTimes
            ? YouTubeCredits.songAt(youtubeSongs, playhead) : -1
        readonly property int selectedYouTubeSong: !youtubeManualSelection && youtubePlaybackSong >= 0
            ? youtubePlaybackSong : youtubeSongIndex
        readonly property var youtubeSong: requestedYouTubeVideo === youtubeLookupKey
            ? youtubeSongs[selectedYouTubeSong] : null
        readonly property bool youtubeSongTimed: Number.isFinite(youtubeSong?.startMs)
        readonly property real videoDuration: Math.round((player?.length ?? 0) / 1000000)
        readonly property bool youtubeSongInRange: !youtubeSongTimed
            || (playhead >= youtubeSong.startMs && (!Number.isFinite(youtubeSong.endMs) || playhead < youtubeSong.endMs))
        readonly property bool backgroundSong: !!youtubeSong && !youtubeSong.standalone
            && (normalizedSongName(youtubeSong.title) !== normalizedSongName(player?.track)
                || normalizedSongName(youtubeSong.artist) !== normalizedSongName(player?.artist))
        readonly property string trackTitle: (youtubeSong?.title ?? player?.track ?? "").trim()
        readonly property string trackArtist: (youtubeSong?.artist ?? player?.artist ?? "").trim()
        readonly property string lyricsQuery: widget.lyricsEnabled && trackTitle && trackArtist
            && (!youtubeLookupKey || (requestedYouTubeVideo === youtubeLookupKey && !youtubeRequest))
            ? "track_name=" + encodeURIComponent(trackTitle) + "&artist_name=" + encodeURIComponent(trackArtist)
            : ""
        readonly property string trackAlbum: (youtubeSong?.album ?? player?.album ?? "").trim()
        readonly property real trackDuration: !backgroundSong ? videoDuration
            : youtubeSongTimed && Number.isFinite(youtubeSong.endMs)
                ? (youtubeSong.endMs - youtubeSong.startMs) / 1000 : 0
        readonly property string lyricsRecording: lyricsQuery
            ? JSON.stringify([lyricsQuery, trackAlbum, trackDuration, youtubeVideo]) : ""

        function normalizedSongName(value: var): string {
            return String(value ?? "").normalize("NFC").trim().toLowerCase().replace(/[‘’]/g, "'");
        }

        onYoutubeLookupKeyChanged: {
            const previous = youtubeRequest;
            youtubeRequest = null;
            youtubeLookupTimeout.stop();
            previous?.abort();
            youtubeSongs = [];
            youtubeSongIndex = 0;
            youtubeManualSelection = false;
            requestedYouTubeVideo = "";
            if (youtubeLookupKey)
                Qt.callLater(fetchYouTubeCredits);
        }

        Timer {
            id: youtubeLookupTimeout
            interval: 6000
            onTriggered: card.finishYouTubeCredits(card.youtubeRequest, false)
        }

        function finishYouTubeCredits(request: var, receivedResponse: bool): void {
            if (!request || youtubeRequest !== request)
                return;

            youtubeLookupTimeout.stop();
            if (receivedResponse && request.status === 200) {
                try {
                    youtubeSongs = YouTubeCredits.read(request.responseText);
                } catch (error) {
                    youtubeSongs = [];
                }
            }

            youtubeRequest = null;
            if (!receivedResponse)
                request.abort();
            if (!lyricsQuery)
                lyricsStatus = "No song credits found.";
        }

        function fetchYouTubeCredits(): void {
            const video = youtubeLookupKey;
            if (!video || requestedYouTubeVideo === video)
                return;

            const request = new XMLHttpRequest();
            youtubeRequest = request;
            requestedYouTubeVideo = video;
            request.open("GET", "https://www.youtube.com/watch?v=" + video + "&hl=en");
            request.onreadystatechange = () => {
                if (request.readyState === XMLHttpRequest.DONE)
                    finishYouTubeCredits(request, true);
            };
            youtubeLookupTimeout.restart();
            request.send();
        }

        property var timedLyrics: []
        property bool timingMatchesRecording: false
        property bool estimatedRecordingMatch: false
        property bool estimatedVideoStart: false
        property bool estimatedEditTiming: false
        property real estimatedIntroMs: 0
        property bool aligningLyrics: false
        property var lyricsOffsets: ({})
        property var audioAlignments: ({})
        readonly property var audioAlignment: audioAlignments[lyricsRecording] ?? null
        readonly property bool manuallySynced: lyricsOffsets[lyricsRecording] !== undefined
        readonly property real lyricOffset: lyricsOffsets[lyricsRecording]
            ?? -(youtubeSong?.startMs ?? estimatedIntroMs)
        readonly property bool canSyncLyrics: timingMatchesRecording || estimatedRecordingMatch
            || youtubeSongTimed || estimatedVideoStart || estimatedEditTiming || manuallySynced || !!audioAlignment
        property real sampledAt: 0
        property real sampledPosition: 0
        property real playhead: 0
        readonly property real lyricPlayhead: !manuallySynced && audioAlignment
            ? audioAlignment.lyricMs + (playhead - audioAlignment.videoMs) * audioAlignment.speed
            : playhead + lyricOffset
        readonly property int activeLyric: timedLyrics.length && canSyncLyrics && !aligningLyrics
            && (youtubeSongInRange || manuallySynced)
            ? lyricIndexAt(timedLyrics, lyricPlayhead)
            : -1

        function samplePlayback(): void {
            const now = Date.now();
            const position = (player?.position ?? 0) / 1000;
            if (periodicAudioSync && lyricsRecording && lastAudioAttempt === lyricsRecording
                    && player?.playbackStatus === Mpris.PlaybackStatus.Playing) {
                const expected = sampledPosition + Math.min(800, now - sampledAt) * (player?.rate || 1);
                if (sampledAt > 0 && Math.abs(position - expected) > 2500)
                    audioRecheckRequested = true;
            }
            sampledAt = now;
            sampledPosition = position;
            playhead = position;
        }

        onPlayerChanged: samplePlayback()

        Connections {
            target: card.player
            function onPositionChanged() { card.samplePlayback(); }
            function onPlaybackStatusChanged() {
                card.samplePlayback();
                if (card.player?.playbackStatus !== Mpris.PlaybackStatus.Playing)
                    card.cancelAudioSync();
            }
        }

        FrameAnimation {
            running: widget.lyricsEnabled && (card.youtubeHasSongTimes
                || (card.timedLyrics.length > 0 && card.canSyncLyrics))
                && !card.aligningLyrics && card.player?.playbackStatus === Mpris.PlaybackStatus.Playing
            onRunningChanged: card.samplePlayback()
            onTriggered: {
                const rate = card.player?.rate || 1;
                const sinceSample = Math.max(0, Math.min(600, Date.now() - card.sampledAt));
                card.playhead = card.sampledPosition + sinceSample * rate;
            }
        }

        property string lastAudioAttempt: ""
        property real lastAudioAttemptPosition: 0
        property string stoppedAudioRecording: ""
        property bool audioRecheckRequested: false
        property bool automaticCapture: false
        readonly property bool periodicAudioSync: !!youtubeVideo
            && !/^https:\/\/music\.youtube\.com\//i.test(browserMediaUrl)
        readonly property bool audioCheckDue: lastAudioAttempt !== lyricsRecording
            || (periodicAudioSync && (audioRecheckRequested
                || playhead - lastAudioAttemptPosition >= (audioAlignment ? 26000 : 16000)))
        readonly property real firstVocalTime: timedLyrics.find(line => line.text)?.time ?? 0
        readonly property bool audioSyncSupported: MonitorTools.AudioSync.available && (!!browserId || isSpotify)
        readonly property bool canStartAudioSync: widget.lyricsEnabled && audioSyncSupported
            && !!lyricsRecording && timedLyrics.length > 0
            && player?.playbackStatus === Mpris.PlaybackStatus.Playing

        Timer {
            interval: 1400
            repeat: false
            running: widget.automaticAudioSync && card.canStartAudioSync
                && !MonitorTools.AudioSync.busy && !card.manuallySynced && !card.aligningLyrics
                && card.audioCheckDue && card.stoppedAudioRecording !== card.lyricsRecording
                && (card.audioRecheckRequested || !card.canSyncLyrics || card.lyricPlayhead >= card.firstVocalTime - 1000)
                && (!card.videoDuration || card.videoDuration * 1000 - card.playhead >= 12500)
            onTriggered: card.syncFromAudio(true)
        }

        Connections {
            target: widget
            function onAutomaticAudioSyncChanged() {
                if (!widget.automaticAudioSync && card.automaticCapture)
                    card.cancelAudioSync();
            }
        }

        property string audioStatus: ""
        property string audioRecordingKey: ""
        property real audioStartedPosition: 0
        property real audioStartedAt: 0
        property real audioPlaybackRate: 1

        function confirmedAudioSpeed(previous: var, next: var): real {
            if (!periodicAudioSync || !previous || Math.abs(next.speed - 1) < 0.06)
                return 1;

            if (previous.tempoConfirmed && Math.abs(next.speed - previous.speed) <= 0.07)
                return previous.speed;

            const span = next.videoMs - previous.videoMs;
            if (span < 10000 || Math.abs(previous.reportedSpeed - next.speed) > 0.09)
                return 1;

            const measured = (next.lyricMs - previous.lyricMs) / span;
            if (measured < 0.65 || measured > 1.55 || Math.abs(measured - next.speed) > 0.08)
                return 1;

            return (measured + next.speed + previous.reportedSpeed) / 3;
        }

        function playbackPositionNow(): real {
            const elapsed = Math.max(0, Math.min(500, Date.now() - sampledAt));
            return sampledPosition + elapsed * (player?.rate || 1);
        }

        function syncFromAudio(automatic: bool): void {
            if (MonitorTools.AudioSync.busy) {
                if (!automatic) {
                    stoppedAudioRecording = lyricsRecording;
                    cancelAudioSync();
                }
                return;
            }
            if (!canStartAudioSync)
                return;

            lastAudioAttempt = lyricsRecording;
            lastAudioAttemptPosition = playhead;
            audioRecheckRequested = false;
            if (!automatic)
                stoppedAudioRecording = "";
            const words = [];
            for (const line of timedLyrics) {
                for (const word of line.words)
                    words.push([word.text, word.start]);
            }
            if (words.length < 5)
                return;

            aligningLyrics = false;
            automaticCapture = automatic;
            audioStatus = "Listening for vocals…";
            audioRecordingKey = lyricsRecording;
            audioStartedPosition = playbackPositionNow();
            audioStartedAt = Date.now();
            audioPlaybackRate = player?.rate || 1;
            MonitorTools.AudioSync.start(JSON.stringify({
                app: browserId || "spotify",
                position: audioStartedPosition,
                rate: audioPlaybackRate,
                speedHint: audioAlignment?.speed ?? 1,
                words
            }));
        }

        function cancelAudioSync(): void {
            if (audioRecordingKey && MonitorTools.AudioSync.busy)
                MonitorTools.AudioSync.cancel();
            automaticCapture = false;
            audioRecordingKey = "";
            audioStatus = "";
        }

        Connections {
            target: MonitorTools.AudioSync

            function onResult(payload: string): void {
                if (!card.audioRecordingKey || card.audioRecordingKey !== card.lyricsRecording)
                    return;

                const elapsed = (Date.now() - card.audioStartedAt) * card.audioPlaybackRate;
                const actual = card.playbackPositionNow() - card.audioStartedPosition;
                card.audioRecordingKey = "";
                card.automaticCapture = false;
                if (Math.abs(elapsed - actual) > 1600 || (card.player?.rate || 1) !== card.audioPlaybackRate) {
                    card.audioStatus = "Playback moved. Try audio sync again.";
                    return;
                }

                try {
                    const reply = JSON.parse(payload);
                    if (Number.isFinite(reply.videoMs) && Number.isFinite(reply.lyricMs)
                            && reply.speed >= 0.65 && reply.speed <= 1.55) {
                        const alignments = Object.assign({}, card.audioAlignments);
                        const speed = card.confirmedAudioSpeed(card.audioAlignment, reply);
                        alignments[card.lyricsRecording] = {
                            videoMs: reply.videoMs,
                            lyricMs: reply.lyricMs,
                            speed,
                            reportedSpeed: reply.speed,
                            tempoConfirmed: speed !== 1
                        };
                        card.audioAlignments = alignments;
                        const offsets = Object.assign({}, card.lyricsOffsets);
                        delete offsets[card.lyricsRecording];
                        card.lyricsOffsets = offsets;
                        card.audioStatus = card.periodicAudioSync ? "Following playback audio" : "Synced to playback audio";
                    } else {
                        card.audioStatus = card.periodicAudioSync && card.canSyncLyrics
                            ? (card.audioAlignment ? "Using last audio match" : "Estimated timing · vocals unclear")
                            : reply.error || "Audio sync didn’t find a match.";
                    }
                } catch (error) {
                    card.audioStatus = "Audio sync didn’t finish.";
                }
            }
        }

        function alignLyrics(index: int): void {
            if (!aligningLyrics || !player || !timedLyrics[index])
                return;

            const offsets = Object.assign({}, lyricsOffsets);
            offsets[lyricsRecording] = timedLyrics[index].time - playhead;
            lyricsOffsets = offsets;
            aligningLyrics = false;
        }

        property string lyricsText: ""
        property string lyricsStatus: ""
        property var lyricsRequest: null

        onLyricsRecordingChanged: {
            cancelAudioSync();
            audioRecheckRequested = false;
            const previousRequest = lyricsRequest;
            lyricsRequest = null;
            previousRequest?.abort();
            lyricsLookup.stop();
            lyricsText = "";
            timedLyrics = [];
            timingMatchesRecording = false;
            estimatedRecordingMatch = false;
            estimatedVideoStart = false;
            estimatedEditTiming = false;
            estimatedIntroMs = 0;
            aligningLyrics = false;
            lyricsStatus = lyricsQuery ? "Looking up lyrics…"
                : youtubeLookupKey ? "Looking for song credits on YouTube…" : "Track title and artist are required.";
            if (lyricsQuery)
                lyricsLookup.restart();
        }

        Timer {
            id: lyricsLookup
            interval: 350
            onTriggered: card.fetchLyrics()
        }

        Timer {
            interval: 300
            repeat: true
            running: widget.lyricsEnabled && (card.timedLyrics.length > 0 || card.youtubeHasSongTimes)
                && card.player?.playbackStatus === Mpris.PlaybackStatus.Playing
            triggeredOnStart: true
            onTriggered: card.player?.updatePosition()
        }

        function parseTimedLyrics(lrc: string): var {
            const lines = [];
            const offset = Number(lrc.match(/\[offset:([+-]?\d+)\]/i)?.[1] ?? 0);
            for (const rawLine of lrc.split(/\r?\n/)) {
                const timestamps = rawLine.match(/^(?:\[\d+:\d{2}(?:[.:]\d+)?\])+/)?.[0];
                if (!timestamps)
                    continue;

                const text = rawLine.slice(timestamps.length).trim();
                const timePattern = /\[(\d+):(\d{2})(?:[.:](\d+))?\]/g;
                let match;
                while ((match = timePattern.exec(timestamps)) !== null) {
                    const seconds = Number(match[1]) * 60 + Number(match[2]);
                    const fraction = match[3] ? Number("0." + match[3]) : 0;
                    lines.push({ time: Math.round((seconds + fraction) * 1000) + offset, text });
                }
            }
            return lines.sort((first, second) => first.time - second.time);
        }

        function lyricIndexAt(lines: var, milliseconds: real): int {
            let start = 0;
            let end = lines.length;
            while (start < end) {
                const middle = Math.floor((start + end) / 2);
                if (lines[middle].time <= milliseconds)
                    start = middle + 1;
                else
                    end = middle;
            }
            return start - 1;
        }

        function fitTimedRecording(candidates: var, durationSeconds: real): var {
            if (durationSeconds <= 0)
                return null;

            // Some records carry the album duration even though their timestamps target a shorter edit.
            const durationMs = durationSeconds * 1000;
            let best = null;
            let closestEnd = Infinity;
            for (const candidate of candidates) {
                if (!candidate.syncedLyrics)
                    continue;

                const lines = parseTimedLyrics(candidate.syncedLyrics).filter(line => line.text);
                if (lines.length < 8)
                    continue;

                const lastLine = lines[lines.length - 1].time;
                const endGap = durationMs - lastLine;
                if (endGap < 1500 || endGap > 12000 || endGap >= closestEnd)
                    continue;

                best = candidate;
                closestEnd = endGap;
            }
            return best;
        }

        function fetchLyrics(): void {
            const request = new XMLHttpRequest();
            const title = normalizedSongName(trackTitle);
            const artist = normalizedSongName(trackArtist);
            lyricsRequest = request;
            request.open("GET", "https://lrclib.net/api/search?" + lyricsQuery);
            request.onreadystatechange = () => {
                if (request.readyState !== XMLHttpRequest.DONE || lyricsRequest !== request)
                    return;

                lyricsRequest = null;
                if (request.status !== 200) {
                    lyricsStatus = "Lyrics service unavailable.";
                    return;
                }

                try {
                    const matches = JSON.parse(request.responseText);
                    const candidates = matches.filter(item =>
                        normalizedSongName(item.trackName) === title && normalizedSongName(item.artistName) === artist);
                    const editionSuffix = /\s*\((?:clean(?: version)?|explicit(?: version)?|radio edit)\)\s*$/i;
                    if (!candidates.length && youtubeSong && editionSuffix.test(title)) {
                        const baseTitle = title.replace(editionSuffix, "");
                        candidates.push(...matches.filter(item => normalizedSongName(item.artistName) === artist
                            && normalizedSongName(item.trackName).replace(editionSuffix, "") === baseTitle));
                    }
                    const album = trackAlbum.toLowerCase();
                    const sameDuration = item => trackDuration > 0 && Math.abs(item.duration - trackDuration) <= 2;
                    const sameAlbum = item => album && item.albumName?.trim().toLowerCase() === album;
                    const exactMatch = candidates.find(item => sameDuration(item) && sameAlbum(item) && item.hasWordSync)
                        ?? candidates.find(item => sameDuration(item) && sameAlbum(item) && item.syncedLyrics)
                        ?? candidates.find(item => sameDuration(item) && item.hasWordSync)
                        ?? candidates.find(item => sameDuration(item) && item.syncedLyrics);
                    const timingFit = exactMatch ? null : fitTimedRecording(candidates, trackDuration);
                    const canEstimateVideo = backgroundSong && !youtubeSongTimed && youtubeSongs.length === 1;
                    const videoEstimate = canEstimateVideo ? YouTubeCredits.nearFullVideo(candidates, videoDuration) : null;
                    const shortenedEdit = canEstimateVideo && !videoEstimate
                        ? YouTubeCredits.shortenedVideo(candidates, videoDuration) : null;
                    const match = exactMatch ?? timingFit ?? videoEstimate ?? shortenedEdit
                        ?? candidates.find(sameDuration)
                        ?? candidates.find(item => sameAlbum(item) && item.syncedLyrics)
                        ?? (backgroundSong ? candidates.find(item => item.hasWordSync) : null)
                        ?? candidates.filter(item => item.syncedLyrics).sort((first, second) =>
                            trackDuration > 0 ? Math.abs(first.duration - trackDuration) - Math.abs(second.duration - trackDuration) : 0)[0]
                        ?? candidates[0];
                    lyricsText = match?.plainLyrics?.trim() ?? "";
                    timingMatchesRecording = !!exactMatch;
                    estimatedRecordingMatch = !!timingFit;
                    estimatedVideoStart = !!videoEstimate && match === videoEstimate;
                    estimatedEditTiming = !!shortenedEdit && match === shortenedEdit;
                    estimatedIntroMs = estimatedVideoStart && periodicAudioSync
                        ? Math.max(0, Math.min(8000, (player?.length ?? 0) / 1000 - match.duration * 1000))
                        : 0;
                    const lineTimings = parseTimedLyrics(match?.syncedLyrics ?? "");
                    const wordLines = match?.hasWordSync ? Karaoke.fromLyricsfile(match.lyricsfile) : [];
                    const lastWordLine = wordLines.filter(line => line.text).pop();
                    const useWordTimings = wordLines.length > 0 && (!timingFit
                        || (lastWordLine && lastWordLine.time <= trackDuration * 1000));
                    timedLyrics = Karaoke.addWordTiming(useWordTimings ? wordLines : lineTimings);
                    lyricsStatus = match?.instrumental ? "Instrumental track."
                        : youtubeLookupKey && !youtubeSong && !match
                            ? "No song credits or matching lyrics found." : "Lyrics unavailable for this track.";
                } catch (error) {
                    lyricsStatus = "Could not read the lyrics response.";
                }
            };
            request.send();
        }

        function selectPlayer(): void {
            let newest = null;
            let paused = null;
            for (let i = 0; i < sessions.count; ++i) {
                const session = sessions.objectAt(i);
                if (session?.playing && (!newest || session.started > newest.started))
                    newest = session;
                if (session?.paused && (!paused || session.started > paused.started))
                    paused = session;
            }
            player = (newest ?? paused)?.container ?? null;
        }
        readonly property string browserId: BrowserSupport.browserId(player?.identity, player?.desktopEntry)
        readonly property bool isSpotify: /spotify/i.test((player?.identity ?? "") + " " + (player?.desktopEntry ?? ""))
        property var browserSessions: ({})
        property bool browserRefreshPending: false
        readonly property var browserSession: browserSessions[player?.kdePid] ?? null
        readonly property string browserMediaUrl: browserSession?.url ?? ""

        function isYouTubeUrl(url: string): bool {
            return !!YouTubeCredits.videoId(url)
                || /^https:\/\/(?:music\.|www\.|m\.)?youtube\.com(?:[/?#]|$)/i.test(url);
        }

        readonly property bool canSetVolume: !!player && (isSpotify
            || (!!browserId && /^https:\/\/music\.youtube\.com\//i.test(browserMediaUrl)))
        readonly property real volume: player?.volume ?? 0

        DBus.DBusServiceWatcher {
            id: pinBridge
            busType: DBus.BusType.Session
            watchedService: card.browserId ? "local.DesktopVideoPin." + card.browserId : ""
        }

        DBus.DBusServiceWatcher {
            id: legacyPinBridge
            busType: DBus.BusType.Session
            watchedService: "local.DesktopVideoPin"
        }

        readonly property bool canPinVideo: pinBridge.registered
            || (browserId === "brave" && legacyPinBridge.registered)

        property string videoPinStatus: ""
        Timer {
            id: clearVideoPinStatus
            interval: 4500
            onTriggered: card.videoPinStatus = ""
        }

        Connections {
            target: MonitorTools.FirefoxVideoPin
            function onFinished(error: string): void {
                if (error && card.browserId === "firefox") {
                    card.videoPinStatus = error;
                    firefoxPinHelp.open();
                }
            }
        }

        function pinCurrentVideo(): void {
            if (!youtubeVideo)
                return;

            videoPinStatus = "";
            if (browserId === "firefox") {
                MonitorTools.FirefoxVideoPin.pin(Qt.resolvedUrl("OutputTools/desktop-firefox-pip"),
                    browserSession.service, browserMediaUrl);
                return;
            }
            if (!canPinVideo)
                return;

            const address = "https://www.youtube.com/watch?v=" + youtubeVideo;
            const reply = DBus.SessionBus.asyncCall({
                service: pinBridge.registered ? pinBridge.watchedService : legacyPinBridge.watchedService,
                path: "/VideoPin",
                iface: "local.DesktopVideoPin",
                member: pinBridge.registered ? "pinBrowserVideo" : "pinVideo",
                arguments: pinBridge.registered ? [address, browserSession.service] : [address],
                signature: pinBridge.registered ? "(ss)" : "(s)"
            });
            function applyResult() {
                if (reply.isError || reply.value === false) {
                    card.videoPinStatus = "The browser did not accept the video pin request.";
                    clearVideoPinStatus.restart();
                }
            }
            if (reply.isFinished)
                applyResult();
            else
                reply.finished.connect(applyResult);
        }

        function whenFinished(reply: var, callback: var): void {
            if (reply.isFinished)
                callback();
            else
                reply.finished.connect(callback);
        }

        function refreshBrowserSessions(): void {
            if (browserRefreshPending)
                return;

            browserRefreshPending = true;
            const names = DBus.SessionBus.asyncCall({
                service: "org.freedesktop.DBus",
                path: "/org/freedesktop/DBus",
                iface: "org.freedesktop.DBus",
                member: "ListNames"
            });
            whenFinished(names, () => {
                if (names.isError) {
                    browserRefreshPending = false;
                    return;
                }
                const services = (names.value ?? []).filter(BrowserSupport.integrationService);
                const found = {};
                let remaining = services.length;
                if (!remaining) {
                    browserSessions = found;
                    browserRefreshPending = false;
                }
                for (const service of services) {
                    const reply = DBus.SessionBus.asyncCall({
                        service: service,
                        path: "/org/mpris/MediaPlayer2",
                        iface: "org.freedesktop.DBus.Properties",
                        member: "Get",
                        arguments: ["org.mpris.MediaPlayer2.Player", "Metadata"],
                        signature: "(ss)"
                    });
                    whenFinished(reply, () => {
                        const session = reply.isError ? null : BrowserSupport.sessionMetadata(service, reply.value);
                        if (session)
                            found[session.pid] = session;
                        if (--remaining === 0) {
                            browserSessions = found;
                            browserRefreshPending = false;
                        }
                    });
                }
            });
        }

        Timer {
            interval: 1500
            running: true
            repeat: true
            triggeredOnStart: true
            onTriggered: card.refreshBrowserSessions()
        }

        function setVolume(value: real): void {
            if (canSetVolume)
                player.volume = value;
        }

        Instantiator {
            id: sessions
            model: Mpris.Mpris2Model {}
            delegate: QtObject {
                required property Mpris.PlayerContainer container
                required property bool isMultiplexer
                readonly property string playerName: (container?.identity ?? "") + " " + (container?.desktopEntry ?? "")
                readonly property bool youtubePlayer: !!BrowserSupport.browserId(container?.identity, container?.desktopEntry)
                    && card.isYouTubeUrl(card.browserSessions[container?.kdePid]?.url ?? "")
                readonly property bool supportedPlayer: /spotify/i.test(playerName) || youtubePlayer
                readonly property bool paused: !isMultiplexer && supportedPlayer
                    && container?.playbackStatus === Mpris.PlaybackStatus.Paused
                readonly property bool playing: !isMultiplexer && supportedPlayer &&
                    container?.playbackStatus === Mpris.PlaybackStatus.Playing
                property int started: 0

                onPausedChanged: Qt.callLater(card.selectPlayer)
                onPlayingChanged: {
                    if (playing)
                        started = ++card.playbackSequence;
                    Qt.callLater(card.selectPlayer);
                }
            }
            onObjectAdded: Qt.callLater(card.selectPlayer)
            onObjectRemoved: Qt.callLater(card.selectPlayer)
        }

        Window {
            id: floatingControls
            title: "Desktop Media — Pinned"
            transientParent: null
            flags: Qt.Tool | Qt.FramelessWindowHint
            property string outputName: Plasmoid.configuration.pinnedOutput
            readonly property var targetOutput: Qt.application.screens.find(output => output.name === outputName)
                ?? Qt.application.screens.find(output => output.name === card.Window.window?.screen?.name)
                ?? Qt.application.screens[0]
            property bool remapping: false
            property int topMargin: Plasmoid.configuration.pinnedTopMargin
            property int rightMargin: Plasmoid.configuration.pinnedRightMargin
            property int resizeWidth: Plasmoid.configuration.pinnedWidth
            property int resizeHeight: Plasmoid.configuration.pinnedHeight
            LayerShell.Window.layer: LayerShell.Window.LayerOverlay
            LayerShell.Window.scope: "desktop-media-controls"
            LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorRight
            LayerShell.Window.margins: ({ left: 0, top: topMargin, right: rightMargin, bottom: 0 })
            LayerShell.Window.exclusionZone: -1
            LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
            LayerShell.Window.activateOnShow: false
            LayerShell.Window.screen: MonitorTools.DisplayOutputs.byName(targetOutput?.name ?? "")
            color: "transparent"
            minimumWidth: 344
            minimumHeight: widget.lyricsEnabled ? 330 : 180
            width: resizeWidth > 0 ? resizeWidth : Math.max(minimumWidth, card.width)
            height: Math.max(minimumHeight, resizeHeight > 0
                ? resizeHeight : Math.max(widget.lyricsEnabled ? 360 : 180, card.height))
            visible: widget.controlsPinned && card.player !== null && !remapping
            onClosing: {
                if (widget.controlsPinned)
                    widget.toggleControlsPin();
            }
        }

        Window {
            id: movePreview
            flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus
            visible: moveHandle.dragging && !remapping
            property string outputName: ""
            property bool remapping: false

            function showOnOutput(name: string): void {
                if (name === outputName)
                    return;

                remapping = true;
                outputName = name;
                Qt.callLater(() => { remapping = false; });
            }
            color: "transparent"
            LayerShell.Window.layer: LayerShell.Window.LayerOverlay
            LayerShell.Window.scope: "desktop-media-drag-preview"
            LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom
                | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
            LayerShell.Window.exclusionZone: -1
            LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
            LayerShell.Window.activateOnShow: false
            LayerShell.Window.screen: MonitorTools.DisplayOutputs.byName(outputName)
        }

        MouseArea {
            id: moveHandle
            parent: floatingControls.contentItem
            anchors.fill: parent
            enabled: widget.controlsPinned
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            Accessible.name: "Move pinned media controls"
            property bool dragging: false
            property point grabPoint
            property point startTopLeft
            property var dragOutput
            property int dragRight: 0
            property int dragTop: 0

            function beginDrag(x: real, y: real): void {
                grabPoint = Qt.point(x, y);
                const output = floatingControls.targetOutput;
                if (!output)
                    return;

                dragOutput = output;
                dragRight = floatingControls.rightMargin;
                dragTop = floatingControls.topMargin;
                startTopLeft = Qt.point(output.virtualX + output.width - floatingControls.width - dragRight,
                    output.virtualY + dragTop);
            }

            onPressed: mouse => beginDrag(mouse.x, mouse.y)

            function followPointer(x: real, y: real): void {
                const dx = x - grabPoint.x;
                const dy = y - grabPoint.y;
                if (!dragging && Math.max(Math.abs(dx), Math.abs(dy)) < Qt.styleHints.startDragDistance)
                    return;

                const pointerX = startTopLeft.x + x;
                const pointerY = startTopLeft.y + y;
                const output = Qt.application.screens.find(screen =>
                    pointerX >= screen.virtualX && pointerX < screen.virtualX + screen.width
                    && pointerY >= screen.virtualY && pointerY < screen.virtualY + screen.height)
                    ?? dragOutput;
                if (!output)
                    return;

                dragOutput = output;
                const left = startTopLeft.x + dx - output.virtualX;
                const top = startTopLeft.y + dy - output.virtualY;
                dragRight = Math.round(Math.max(0, Math.min(
                    output.width - floatingControls.width, output.width - floatingControls.width - left)));
                dragTop = Math.round(Math.max(0, Math.min(output.height - floatingControls.height, top)));
                movePreview.showOnOutput(output.name);
                dragging = true;
            }

            onPositionChanged: mouse => {
                if (pressed)
                    followPointer(mouse.x, mouse.y);
            }

            function finishDrag(x: real, y: real): void {
                if (!dragging)
                    return;

                followPointer(x, y);
                const outputChanged = dragOutput.name !== floatingControls.targetOutput?.name;
                if (outputChanged)
                    floatingControls.remapping = true;

                floatingControls.outputName = dragOutput.name;
                floatingControls.rightMargin = dragRight;
                floatingControls.topMargin = dragTop;
                Plasmoid.configuration.pinnedOutput = dragOutput.name;
                Plasmoid.configuration.pinnedTopMargin = dragTop;
                Plasmoid.configuration.pinnedRightMargin = dragRight;
                dragging = false;

                if (outputChanged)
                    Qt.callLater(() => { floatingControls.remapping = false; });
                else
                    floatingControls.update();
            }

            onReleased: mouse => finishDrag(mouse.x, mouse.y)

            onCanceled: dragging = false
        }

        Rectangle {
            parent: moveHandle.dragging ? movePreview.contentItem
                : widget.controlsPinned ? floatingControls.contentItem : card
            // Keep the controls above the background drag area after reparenting.
            z: 1
            x: moveHandle.dragging ? Math.max(0, (moveHandle.dragOutput?.width ?? width) - width - moveHandle.dragRight) : 0
            y: moveHandle.dragging ? moveHandle.dragTop : 0
            width: widget.controlsPinned ? floatingControls.width : card.width
            height: widget.controlsPinned ? floatingControls.height : card.height
            visible: card.player !== null
            radius: 16
            color: Qt.rgba(widget.panelColor.r, widget.panelColor.g, widget.panelColor.b, widget.panelAlpha)
            border.color: "#667c98"

            MouseArea {
                id: resizeHandle
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                width: 20
                height: 20
                z: 1
                visible: widget.controlsPinned
                hoverEnabled: true
                cursorShape: Qt.SizeBDiagCursor
                Accessible.name: "Resize pinned media controls"

                property point pressPosition
                property int startWidth
                property int startHeight

                function pointerOnOutput(x: real, y: real): point {
                    // Layer-shell positions are expressed as margins, rather than global window coordinates.
                    const overlay = floatingControls;
                    return Qt.point(x - overlay.width - overlay.rightMargin, y + overlay.height + overlay.topMargin);
                }

                onPressed: mouse => {
                    pressPosition = pointerOnOutput(mouse.x, mouse.y);
                    startWidth = floatingControls.width;
                    startHeight = floatingControls.height;
                }

                onPositionChanged: mouse => {
                    if (!pressed)
                        return;

                    const pointer = pointerOnOutput(mouse.x, mouse.y);
                    const overlay = floatingControls;
                    const availableWidth = Math.max(overlay.minimumWidth, overlay.screen.width - overlay.rightMargin);
                    const availableHeight = Math.max(overlay.minimumHeight, overlay.screen.height - overlay.topMargin);
                    overlay.resizeWidth = Math.min(availableWidth, Math.max(
                        overlay.minimumWidth, startWidth + pressPosition.x - pointer.x));
                    overlay.resizeHeight = Math.min(availableHeight, Math.max(
                        overlay.minimumHeight, startHeight + pointer.y - pressPosition.y));
                }

                onReleased: {
                    if (floatingControls.resizeWidth > 0 && floatingControls.resizeHeight > 0) {
                        Plasmoid.configuration.pinnedWidth = floatingControls.resizeWidth;
                        Plasmoid.configuration.pinnedHeight = floatingControls.resizeHeight;
                    }
                }

                QQC.Label {
                    anchors.centerIn: parent
                    text: "◣"
                    font.pixelSize: 11
                    color: resizeHandle.containsMouse ? "#f8fbff" : "#b7c8df"
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true
                    QQC.Label {
                        Layout.fillWidth: true
                        text: "Now playing"
                        color: widget.playerTextColor
                        font.bold: true

                    }
                    QQC.Label {
                        text: card.player?.identity ?? ""
                        color: widget.playerTextColor
                        style: Text.Outline
                        styleColor: "#b0000000"
                    }
                    QQC.ToolButton {
                        text: "Lyrics"
                        checkable: true
                        checked: widget.lyricsEnabled
                        Accessible.name: "Show lyrics"
                        hoverEnabled: true
                        QQC.ToolTip.visible: hovered
                        QQC.ToolTip.text: "Look up the track title and artist on LRCLIB"
                        onClicked: Plasmoid.configuration.showLyrics = !widget.lyricsEnabled
                    }
                    QQC.ToolButton {
                        checkable: true
                        checked: widget.controlsPinned
                        icon.name: widget.controlsPinned ? "window-unpin" : "window-pin"
                        Accessible.name: widget.controlsPinned ? "Unpin media controls" : "Pin media controls"
                        hoverEnabled: true
                        QQC.ToolTip.visible: hovered
                        QQC.ToolTip.text: widget.controlsPinned ? "Return controls to desktop" : "Keep media controls on top"
                        onClicked: widget.toggleControlsPin()
                    }
                    QQC.ToolButton {
                        id: pinButton
                        readonly property bool firefox: card.browserId === "firefox"

                        visible: !!card.youtubeVideo
                        enabled: firefox || card.canPinVideo
                        icon.name: "view-restore"
                        Accessible.name: "Pin video above other windows"
                        hoverEnabled: true
                        QQC.ToolTip.visible: hovered && !firefoxPinHelp.visible
                        QQC.ToolTip.text: card.videoPinStatus || (firefox || card.canPinVideo
                            ? "Pin this video in Picture-in-Picture"
                            : "Load the Desktop Video Pin extension in this browser")
                        onClicked: card.pinCurrentVideo()

                        QQC.ToolTip {
                            id: firefoxPinHelp
                            width: 280
                            x: parent.width - width
                            y: parent.height + 4
                            timeout: 12000
                            text: (card.videoPinStatus ? card.videoPinStatus + "\n\n" : "")
                                + "In Firefox, press Ctrl+Shift+] on the video tab, or Shift-right-click the video and choose Watch in Picture-in-Picture."
                            contentItem: QQC.Label {
                                text: firefoxPinHelp.text
                                wrapMode: Text.WordWrap
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Item {
                        visible: widget.showArtwork
                        Layout.preferredWidth: 48
                        Layout.preferredHeight: 48
                        Rectangle { anchors.fill: parent; radius: 8; color: "#2b3f5b" }
                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: 23
                            height: 23
                            source: "multimedia-player"
                            visible: cover.status !== Image.Ready
                        }
                        Image {
                            id: cover
                            anchors.fill: parent
                            anchors.margins: 3
                            source: card.player?.artUrl ?? ""
                            sourceSize.width: 96
                            sourceSize.height: 96
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        QQC.Label {
                            Layout.fillWidth: true
                            text: card.player?.track || card.player?.identity || ""
                            color: widget.playerTextColor
                            font.bold: true
                            elide: Text.ElideRight
                        }
                        QQC.Label {
                            Layout.fillWidth: true
                            text: card.player?.artist || card.player?.identity || ""
                            color: widget.playerTextColor
                            style: Text.Outline
                            styleColor: "#b0000000"
                            elide: Text.ElideRight
                        }
                    }
                }

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    QQC.ToolButton {
                        icon.name: "media-skip-backward"
                        Accessible.name: "Previous track"
                        enabled: card.player?.canGoPrevious ?? false
                        onClicked: card.player?.Previous()
                    }
                    QQC.ToolButton {
                        readonly property bool playing: card.player?.playbackStatus === Mpris.PlaybackStatus.Playing

                        icon.name: playing ? "media-playback-pause" : "media-playback-start"
                        Accessible.name: playing ? "Pause" : "Play"
                        enabled: playing ? (card.player?.canPause ?? false) : (card.player?.canPlay ?? false)
                        onClicked: {
                            if (playing)
                                card.player?.Pause();
                            else
                                card.player?.Play();
                        }
                    }
                    QQC.ToolButton {
                        icon.name: "media-skip-forward"
                        Accessible.name: "Next track"
                        enabled: card.player?.canGoNext ?? false
                        onClicked: card.player?.Next()
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Kirigami.Icon {
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        source: "audio-volume-medium"
                    }
                    QQC.Slider {
                        Layout.fillWidth: true
                        from: 0
                        to: 1
                        value: card.volume
                        enabled: card.canSetVolume
                        onMoved: card.setVolume(value)
                        Accessible.name: "Player volume"
                    }
                    QQC.Label {
                        Layout.preferredWidth: 42
                        horizontalAlignment: Text.AlignRight
                        text: card.canSetVolume ? Math.round(card.volume * 100) + "%" : "—"
                        color: widget.playerTextColor
                        style: Text.Outline
                        styleColor: "#b0000000"
                    }
                }

                QQC.ComboBox {
                    visible: widget.lyricsEnabled && card.youtubeSongs.length > 1
                    Layout.fillWidth: true
                    model: card.youtubeSongs
                    textRole: "label"
                    currentIndex: card.selectedYouTubeSong
                    Accessible.name: "Select song from YouTube music credits"
                    onActivated: index => {
                        card.youtubeSongIndex = index;
                        card.youtubeManualSelection = true;
                    }
                }

                QQC.Label {
                    visible: widget.lyricsEnabled && card.youtubeSongs.length === 1 && card.backgroundSong
                    Layout.fillWidth: true
                    text: card.youtubeSong?.label ?? ""
                    color: widget.playerTextColor
                    elide: Text.ElideRight
                }

                RowLayout {
                    visible: widget.lyricsEnabled && card.timedLyrics.length > 0
                    Layout.fillWidth: true

                    QQC.Label {
                        Layout.fillWidth: true
                        text: card.audioStatus || (card.aligningLyrics ? "Click the line you hear"
                            : !card.canSyncLyrics ? (card.backgroundSong ? "Sync to the video" : "Recording timing differs")
                            : card.estimatedEditTiming && !card.manuallySynced && !card.audioAlignment
                                ? "Estimated edit timing"
                            : card.estimatedVideoStart && !card.manuallySynced && !card.audioAlignment
                                ? (card.estimatedIntroMs > 0 ? "Estimated intro delay" : "Estimated video start")
                            : card.estimatedRecordingMatch && !card.manuallySynced ? "Estimated recording timing"
                            : card.activeLyric >= 0 && !card.timedLyrics[card.activeLyric]?.exactWords
                                ? "Estimated word timing" : "")
                        color: widget.playerTextColor
                        elide: Text.ElideRight
                    }

                    QQC.ToolButton {
                        visible: card.audioSyncSupported
                        enabled: MonitorTools.AudioSync.busy || card.canStartAudioSync
                        text: MonitorTools.AudioSync.busy ? "Stop" : "Audio sync"
                        hoverEnabled: true
                        QQC.ToolTip.visible: hovered
                        QQC.ToolTip.text: "Match 12 seconds of playback audio locally"
                        onClicked: card.syncFromAudio(false)
                    }

                    QQC.ToolButton {
                        text: card.aligningLyrics ? "Cancel" : "Sync lyrics"
                        enabled: !MonitorTools.AudioSync.busy
                        onClicked: {
                            card.audioStatus = "";
                            card.aligningLyrics = !card.aligningLyrics;
                        }
                    }
                }

                ListView {
                    id: syncedLyricsView
                    visible: widget.lyricsEnabled && card.timedLyrics.length > 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 100
                    clip: true
                    spacing: 4
                    model: card.timedLyrics
                    currentIndex: -1
                    Accessible.name: "Synchronized lyrics"
                    QQC.ScrollBar.vertical: QQC.ScrollBar {}

                    function followLine(index: int): void {
                        if (index < 0 || !visible || card.aligningLyrics || !widget.followLyrics)
                            return;

                        lyricScroll.stop();
                        const start = contentY;
                        const row = itemAtIndex(index);
                        let destination;
                        if (row) {
                            const maximum = originY + Math.max(0, contentHeight - height);
                            destination = Math.max(originY, Math.min(maximum, row.y + (row.height - height) / 2));
                        } else {
                            positionViewAtIndex(index, ListView.Center);
                            destination = contentY;
                            contentY = start;
                        }

                        if (Math.abs(destination - start) < 1)
                            return;

                        lyricScroll.from = start;
                        lyricScroll.to = destination;
                        lyricScroll.start();
                    }

                    onCountChanged: {
                        lyricScroll.stop();
                        positionViewAtBeginning();
                    }
                    onMovementStarted: lyricScroll.stop()

                    Connections {
                        target: widget
                        function onFollowLyricsChanged() {
                            if (widget.followLyrics)
                                syncedLyricsView.followLine(card.activeLyric);
                            else
                                lyricScroll.stop();
                        }
                    }

                    Connections {
                        target: card
                        function onActiveLyricChanged() {
                            Qt.callLater(() => syncedLyricsView.followLine(card.activeLyric));
                        }
                    }

                    NumberAnimation {
                        id: lyricScroll
                        target: syncedLyricsView
                        property: "contentY"
                        duration: 280
                        easing.type: Easing.InOutCubic
                    }

                    delegate: QQC.Label {
                        id: lyricLine
                        required property int index
                        required property var modelData
                        width: syncedLyricsView.width - 14
                        leftPadding: 8
                        rightPadding: 6
                        topPadding: 3
                        bottomPadding: 3
                        text: index === card.activeLyric
                            ? Karaoke.markup(modelData.words, card.lyricPlayhead, String(widget.sungLyricColor), String(widget.upcomingLyricColor))
                            : Karaoke.escapeText(modelData.text)
                        textFormat: Text.StyledText
                        wrapMode: Text.Wrap
                        font.pixelSize: widget.lyricTextSize
                        font.bold: index === card.activeLyric
                        color: card.activeLyric >= 0 && index < card.activeLyric ? widget.sungLyricColor
                            : widget.upcomingLyricColor
                        MouseArea {
                            anchors.fill: parent
                            enabled: card.aligningLyrics && !!lyricLine.modelData.text
                            cursorShape: Qt.PointingHandCursor
                            onClicked: card.alignLyrics(lyricLine.index)
                        }

                        background: Rectangle {
                            radius: 5
                            color: lyricLine.index === card.activeLyric && lyricLine.modelData.text ? widget.activeLineColor : "transparent"
                        }
                    }
                }

                QQC.ScrollView {
                    visible: widget.lyricsEnabled && card.timedLyrics.length === 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 100
                    clip: true
                    contentWidth: availableWidth
                    QQC.ScrollBar.horizontal.policy: QQC.ScrollBar.AlwaysOff

                    QQC.TextArea {
                        text: card.lyricsText || card.lyricsStatus
                        textFormat: TextEdit.PlainText
                        wrapMode: TextEdit.Wrap
                        readOnly: true
                        color: widget.playerTextColor
                        font.pixelSize: widget.lyricTextSize
                        Accessible.name: "Track lyrics"
                    }
                }
            }
        }
    }
}
