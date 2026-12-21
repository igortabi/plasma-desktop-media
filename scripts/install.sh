#!/usr/bin/env bash
set -euo pipefail

source_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
build_dir=$(mktemp -d)
trap 'rm -rf -- "$build_dir"' EXIT
data_dir=${XDG_DATA_HOME:-"$HOME/.local/share"}

cmake -S "$source_dir" -B "$build_dir" -DCMAKE_BUILD_TYPE=Release
cmake --build "$build_dir" --parallel "${BUILD_JOBS:-4}"
cmake --install "$build_dir" --prefix "$data_dir"

if [[ ${1:-} == --brave-video-pin || ${1:-} == --video-pin ]]; then
    config_dir=${XDG_CONFIG_HOME:-"$HOME/.config"}
    browser=brave
    if [[ $1 == --video-pin ]]; then
        browser=${2:?Specify brave, chrome, chromium, edge, vivaldi, or opera}
    fi
    python3 "$source_dir/scripts/register-video-pin-host.py" "$data_dir/desktop-media-video-pin" "$config_dir" "$browser"
fi

printf 'Installed Desktop Media to %s\n' "$data_dir/plasma/plasmoids/local.desktop-media"
