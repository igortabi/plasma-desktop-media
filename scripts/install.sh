#!/usr/bin/env bash
set -euo pipefail

source_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
build_dir=$(mktemp -d)
trap 'rm -rf -- "$build_dir"' EXIT
data_dir=${XDG_DATA_HOME:-"$HOME/.local/share"}

cmake -S "$source_dir" -B "$build_dir" -DCMAKE_BUILD_TYPE=Release
cmake --build "$build_dir" --parallel "${BUILD_JOBS:-4}"
cmake --install "$build_dir" --prefix "$data_dir"

if [[ ${1:-} == --brave-video-pin ]]; then
    config_dir=${XDG_CONFIG_HOME:-"$HOME/.config"}
    manifest_dir="$config_dir/BraveSoftware/Brave-Browser/NativeMessagingHosts"
    python3 "$source_dir/scripts/register-brave-host.py" "$data_dir/desktop-media-video-pin" "$manifest_dir"
fi

printf 'Installed Desktop Media to %s\n' "$data_dir/plasma/plasmoids/local.desktop-media"
