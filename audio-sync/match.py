#!/usr/bin/python3
import collections
import json
import math
import os
from pathlib import Path
import re
import selectors
import signal
import statistics
import subprocess
import sys
import tempfile
import time
import wave

RATE = 16000
CAPTURE_SECONDS = 12
WORD = re.compile(r"[^\W_]+(?:['’][^\W_]+)*", re.UNICODE)
APPLICATIONS = {
    "brave": {"brave", "brave-browser"},
    "firefox": {"firefox", "firefox-bin", "firefox-esr", "librewolf", "librewolf-bin", "waterfox"},
    "chrome": {"chrome", "google-chrome", "google-chrome-stable"},
    "chromium": {"chromium", "chromium-browser"},
    "edge": {"msedge", "microsoft-edge", "microsoft-edge-stable"},
    "vivaldi": {"vivaldi", "vivaldi-bin", "vivaldi-stable"},
    "opera": {"opera", "opera-bin"},
    "spotify": {"spotify", "spotify-launcher"},
}


def pactl_list(kind):
    data = subprocess.check_output(
        ["/usr/bin/pactl", "--format=json", "list", kind], timeout=3, stderr=subprocess.DEVNULL
    )
    return json.loads(data)


def playback_stream(application):
    streams = [
        item for item in pactl_list("sink-inputs")
        if not item.get("corked") and not item.get("mute")
        and item.get("properties", {}).get("application.process.binary", "").lower() in APPLICATIONS[application]
    ]
    if len(streams) != 1:
        raise ValueError("Play one audio stream in the selected app, then try again.")
    stream = streams[0]
    sink = next(
        (item for item in pactl_list("sinks") if item.get("index") == stream["sink"]), None
    )
    monitor = sink.get("monitor_source") if sink else None
    if not monitor or not monitor.endswith(".monitor"):
        raise ValueError("The selected playback stream has no audio monitor.")
    return int(stream["index"]), monitor


def capture(application):
    stream, monitor = playback_stream(application)
    args = [
        "/usr/bin/parec", f"--monitor-stream={stream}", f"--device={monitor}",
        "--raw", f"--rate={RATE}", "--channels=1", "--format=s16le", "--latency-msec=35",
        "--client-name=Desktop Media Audio Sync"
    ]
    size = RATE * 2 * CAPTURE_SECONDS
    audio = bytearray()
    first_sample = None
    deadline = time.monotonic() + CAPTURE_SECONDS + 4
    with subprocess.Popen(args, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL) as reader:
        try:
            with selectors.DefaultSelector() as selector:
                selector.register(reader.stdout, selectors.EVENT_READ)
                while len(audio) < size:
                    remaining = deadline - time.monotonic()
                    if remaining <= 0 or not selector.select(remaining):
                        break
                    chunk = os.read(reader.stdout.fileno(), min(4096, size - len(audio)))
                    if not chunk:
                        break
                    if first_sample is None:
                        first_sample = time.monotonic() - len(chunk) / (RATE * 2)
                    audio.extend(chunk)
        finally:
            if reader.poll() is None:
                reader.terminate()
    if len(audio) != size:
        raise ValueError("The playback audio stopped before a match could be made.")
    return bytes(audio), first_sample


def words_in(text):
    return [word.group().lower().replace("’", "'") for word in WORD.finditer(text)]


def recognized_words(document):
    result = []
    for segment in document.get("transcription", []):
        text = ""
        timing = []
        for token in segment.get("tokens", []):
            value = token.get("text", "")
            if value.startswith("[_"):
                continue
            start = token.get("offsets", {}).get("from", -1)
            text += value
            timing.extend([start] * len(value))
        for word in WORD.finditer(text):
            start = timing[word.start()]
            if start >= 0:
                result.append((word.group().lower().replace("’", "'"), start))
    return result


def find_word_anchors(recognized, expected, playback_rate):
    triples = collections.defaultdict(list)
    for index in range(len(expected) - 2):
        phrase = tuple(word for word, _ in expected[index:index + 3])
        if len(set(phrase)) >= 2:
            triples[phrase].append(index)

    anchors = set()
    for heard_index in range(len(recognized) - 2):
        phrase = tuple(word for word, _ in recognized[heard_index:heard_index + 3])
        for lyric_index in triples[phrase]:
            for step in range(3):
                heard = heard_index + step
                lyric = lyric_index + step
                anchors.add((heard, lyric, recognized[heard][1] * playback_rate, expected[lyric][1]))
    return anchors


def timing_candidates(anchors, recognized):
    # Two shifted bucket grids keep a coherent phrase together near a bucket boundary.
    for speed_percent in range(65, 156, 5):
        speed = speed_percent / 100
        for shift in (0, 500):
            groups = collections.defaultdict(list)
            for anchor in anchors:
                offset = anchor[3] - speed * anchor[2]
                groups[math.floor((offset + shift) / 1000)].append((offset, anchor))

            for group in groups.values():
                if len(group) < 5:
                    continue

                center = statistics.median(offset for offset, _ in group)
                by_word = {}
                for offset, anchor in sorted(group, key=lambda match: abs(match[0] - center)):
                    by_word.setdefault(anchor[0], anchor)
                runs = [[]]
                for point in sorted(by_word.values()):
                    if runs[-1]:
                        previous = runs[-1][-1]
                        heard_gap = point[2] - previous[2]
                        lyric_gap = point[3] - previous[3]
                        error = abs(lyric_gap - heard_gap * speed)
                        skipped_words = (point[1] - previous[1]) - (point[0] - previous[0])
                        if point[1] <= previous[1] or error > 650 or (skipped_words >= 3 and error > 200):
                            runs.append([])
                    runs[-1].append(point)

                for points in runs:
                    if (len(points) < 5 or points[-1][2] - points[0][2] < 1100
                            or len({recognized[point[0]][0] for point in points}) < 4):
                        continue

                    offset = statistics.median(lyric - speed * heard for _, _, heard, lyric in points)
                    residual = statistics.median(abs(lyric - (speed * heard + offset))
                                                 for _, _, heard, lyric in points)
                    yield points, speed, offset, residual


def estimate_alignment(recognized, expected, playback_rate, speed_hint=1.0):
    anchors = find_word_anchors(recognized, expected, playback_rate)
    candidates = list(timing_candidates(anchors, recognized))
    if not candidates:
        return None

    # A capture can straddle an edit. Prefer the latest well-supported phrase.
    latest = max(points[-1][2] for points, _, _, _ in candidates)
    recent = [item for item in candidates if item[0][-1][2] >= latest - 1100]
    points, speed, offset, _ = max(
        recent, key=lambda item: len(item[0]) - item[3] / 85 - 0.4 * abs(item[1] - speed_hint)
    )
    heard_words = {point[0] for point in points}
    anchor_ms = points[-1][2]
    for alternative, other_speed, other_offset, _ in recent:
        overlap = len(heard_words.intersection(point[0] for point in alternative))
        if (len(alternative) >= len(points) - 1 and overlap >= len(points) - 1
                and abs((other_speed - speed) * anchor_ms + other_offset - offset) > 1800):
            return None  # The same words occur elsewhere, such as a repeated chorus.

    # Fit the trailing phrase so earlier vocals across a cut do not pull the new timing back.
    trailing = [point for point in points if point[2] >= anchor_ms - 3000]
    fit = trailing if len(trailing) >= 5 else points
    spans = [(second[3] - first[3]) / (second[2] - first[2])
             for index, first in enumerate(fit) for second in fit[index + 1:]
             if second[2] - first[2] >= 1300]
    preferred_speed = statistics.median(spans) if spans else speed_hint
    if 0.65 <= preferred_speed <= 1.55 and abs(preferred_speed - speed) <= 0.15:
        speed = preferred_speed
    offset = statistics.median(lyric - speed * heard for _, _, heard, lyric in fit)
    return anchor_ms, speed * anchor_ms + offset, speed


def run(request):
    initiated = time.monotonic()
    application = request.get("app")
    if application not in APPLICATIONS:
        raise ValueError("This app is not supported by audio sync.")
    position = float(request["position"])
    rate = float(request["rate"])
    if not math.isfinite(position) or position < 0 or not 0.25 <= rate <= 4:
        raise ValueError("The player is not reporting a usable playback position.")

    expected = []
    for item in request["words"][:4000]:
        instant = float(item[1])
        if math.isfinite(instant) and 0 <= instant <= 7200000:
            expected.extend((word, instant) for word in words_in(str(item[0])[:200]))

    audio, first_sample = capture(application)
    assets = Path(__file__).resolve().parent
    runtime = os.environ.get("XDG_RUNTIME_DIR")
    with tempfile.TemporaryDirectory(prefix="desktop-media-sync-", dir=runtime) as directory:
        name = Path(directory) / "sample"
        with wave.open(str(name.with_suffix(".wav")), "wb") as file:
            file.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
            file.writeframes(audio)
        subprocess.run(
            ["/usr/bin/nice", "-n", "10", str(assets / "whisper-cli"),
             "-m", str(assets / "ggml-base.en-q5_1.bin"), "-f", str(name.with_suffix(".wav")),
             "-ojf", "-of", str(name), "-t", "4", "-ng", "-np"],
            check=True, timeout=22, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL
        )
        with name.with_suffix(".json").open() as file:
            recognized = recognized_words(json.load(file))

    speed_hint = float(request.get("speedHint", 1))
    if not 0.65 <= speed_hint <= 1.55:
        speed_hint = 1

    alignment = estimate_alignment(recognized, expected, rate, speed_hint)
    if alignment is None:
        raise ValueError("No clear vocal match. Try during a verse.")
    heard_ms, lyric_ms, speed = alignment
    video_ms = position + (first_sample - initiated) * 1000 * rate + heard_ms
    return {"videoMs": round(video_ms), "lyricMs": round(lyric_ms), "speed": round(speed, 4)}


def interrupted(_signum, _frame):
    raise InterruptedError()


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, interrupted)
    try:
        request = json.loads(sys.stdin.buffer.read(350000))
        print(json.dumps(run(request)))
    except ValueError as error:
        print(json.dumps({"error": str(error)}))
    except InterruptedError:
        pass
    except (OSError, KeyError, TypeError, subprocess.SubprocessError):
        print(json.dumps({"error": "Audio sync could not process this playback stream."}))
