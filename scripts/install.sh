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
    python3 - "$data_dir" "$manifest_dir" <<'PY'
import base64
import hashlib
import json
from pathlib import Path
import sys

data_dir, manifest_dir = map(Path, sys.argv[1:])
bridge_dir = data_dir / "desktop-media-video-pin"
extension = json.loads((bridge_dir / "extension/manifest.json").read_text())
public_key = base64.b64decode(extension["key"])
extension_id = hashlib.sha256(public_key).hexdigest()[:32].translate(
    str.maketrans("0123456789abcdef", "abcdefghijklmnop")
)
manifest_dir.mkdir(parents=True, exist_ok=True)
manifest = {
    "name": "local.desktop_video_pin",
    "description": "Forward KDE Desktop Media requests to Brave.",
    "path": str((bridge_dir / "desktop-video-pin").resolve()),
    "type": "stdio",
    "allowed_origins": [f"chrome-extension://{extension_id}/"],
}
(manifest_dir / "local.desktop_video_pin.json").write_text(json.dumps(manifest, indent=2) + "\n")
print(f"Load this unpacked extension in Brave: {bridge_dir / 'extension'}")
PY
fi

printf 'Installed Desktop Media to %s\n' "$data_dir/plasma/plasmoids/local.desktop-media"
