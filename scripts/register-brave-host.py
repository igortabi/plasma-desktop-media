#!/usr/bin/env python3
import base64
import hashlib
import json
from pathlib import Path
import sys

bridge_dir, manifest_dir = map(Path, sys.argv[1:])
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
