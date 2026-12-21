#!/usr/bin/env bash
set -euo pipefail

package_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
data_dir=${XDG_DATA_HOME:-"$HOME/.local/share"}

case "${1:-}" in
    --brave-video-pin|--video-pin)
        bridge="$data_dir/desktop-media-video-pin"
        config_dir=${XDG_CONFIG_HOME:-"$HOME/.config"}
        install -d "$bridge/extension" "$data_dir/kwin/scripts"
        install -m 755 "$package_dir/video/desktop-video-pin" "$bridge/desktop-video-pin"
        install -m 644 "$package_dir/video/extension/"* "$bridge/extension/"
        cp -R "$package_dir/video/kwin/"* "$data_dir/kwin/scripts/"
        browser=brave
        if [[ $1 == --video-pin ]]; then
            browser=${2:?Specify brave, chrome, chromium, edge, vivaldi, or opera}
        fi
        python3 "$package_dir/video/register-video-pin-host.py" "$bridge" "$config_dir" "$browser"
        ;;
    --audio-sync)
        audio="$data_dir/desktop-media-audio-sync"
        install -d "$audio"
        install -m 755 "$package_dir/audio/whisper-cli" "$package_dir/audio/match.py" "$audio/"
        install -m 644 "$package_dir/audio/ggml-base.en-q5_1.bin" \
            "$package_dir/audio/LICENSE.whisper.cpp" "$package_dir/audio/LICENSE.whisper-model" "$audio/"
        printf 'Installed local audio sync to %s. Reload Plasma to enable it.\n' "$audio"
        ;;
    *)
        printf 'Usage: %s --video-pin BROWSER | --audio-sync\n' "${0##*/}" >&2
        exit 2
        ;;
esac
