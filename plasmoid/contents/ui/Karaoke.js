.pragma library
.import "vendor/js-yaml.mjs" as Yaml

function fromLyricsfile(source) {
    if (!source || source.length > 250000)
        return [];

    try {
        const document = Yaml.load(source, { schema: Yaml.JSON_SCHEMA });
        if (!Array.isArray(document?.lines))
            return [];

        return document.lines.slice(0, 1000).filter(line =>
            line && typeof line.text === "string" && Number.isFinite(line.start_ms)
        ).map(line => ({
            time: line.start_ms,
            end: line.end_ms,
            text: line.text,
            wordTimings: Array.isArray(line.words) ? line.words.slice(0, 150) : []
        })).sort((first, second) => first.time - second.time);
    } catch (error) {
        return [];
    }
}

function addWordTiming(lines) {
    return lines.map((line, index) => {
        const nextStart = lines[index + 1]?.time;
        const end = Number.isFinite(line.end) ? line.end
            : nextStart > line.time ? nextStart : line.time + 2500;
        const words = timedWords(line, end);
        return Object.assign({}, line, {
            exactWords: words.length > 0,
            words: words.length ? words : estimatedWords(line, end)
        });
    });
}

function timedWords(line, lineEnd) {
    const source = line.wordTimings ?? [];
    const words = [];
    let cursor = 0;
    for (let index = 0; index < source.length; ++index) {
        const word = source[index];
        if (!word || typeof word.text !== "string" || !word.text.trim() || !Number.isFinite(word.start_ms))
            continue;

        const found = line.text.indexOf(word.text, cursor);
        if (found < 0)
            return [];

        const after = found + word.text.length;
        const end = Number.isFinite(word.end_ms) && word.end_ms > word.start_ms
            ? word.end_ms : source[index + 1]?.start_ms ?? lineEnd;
        words.push({
            text: line.text.slice(cursor, after),
            start: word.start_ms,
            end: Math.max(word.start_ms + 1, end)
        });
        cursor = after;
    }

    if (words.length && line.text.slice(cursor).trim())
        words[words.length - 1].text += line.text.slice(cursor);
    return words;
}

function estimatedWords(line, lineEnd) {
    const parts = line.text.match(/\s*\S+\s*/gu) ?? [];
    const weight = part => Math.max(1, Array.from(part.trim()).length);
    const total = parts.reduce((sum, part) => sum + weight(part), 0);
    const duration = Math.min(Math.max(1, lineEnd - line.time), 850 + total * 125);
    let elapsed = 0;
    return parts.map(part => {
        const start = line.time + elapsed;
        elapsed += duration * weight(part) / total;
        return { text: part, start, end: line.time + elapsed };
    });
}

function escapeText(text) {
    return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}

var sungColor = "#ffda75";
var upcomingColor = "#e0e8f4";

function markup(words, milliseconds, sung = sungColor, upcoming = upcomingColor) {
    let result = "";
    for (const word of words) {
        if (milliseconds >= word.end) {
            result += '<font color="' + sung + '">' + escapeText(word.text) + '</font>';
        } else if (milliseconds <= word.start) {
            result += escapeText(word.text);
        } else {
            const letters = Array.from(word.text);
            const first = letters.findIndex(letter => !/\s/u.test(letter));
            const last = letters.length - 1 - [...letters].reverse().findIndex(letter => !/\s/u.test(letter));
            const progress = (milliseconds - word.start) / (word.end - word.start) * (last - first + 1);
            const complete = first + Math.floor(progress);
            const fraction = progress % 1;
            const channel = (from, to) => Math.round(from + (to - from) * fraction).toString(16).padStart(2, "0");
            const colorValue = (color, index) => parseInt(color.slice(index, index + 2), 16);
            const tint = "#" + [1, 3, 5].map(index =>
                channel(colorValue(upcoming, index), colorValue(sung, index))).join("");
            result += '<font color="' + sung + '">' + escapeText(letters.slice(0, complete).join("")) + '</font>'
                + '<font color="' + (fraction ? tint : upcoming) + '">' + escapeText(letters[complete] ?? "") + '</font>'
                + escapeText(letters.slice(complete + 1).join(""));
        }
    }
    return result;
}
