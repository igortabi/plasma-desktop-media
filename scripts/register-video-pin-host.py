#!/usr/bin/env python3
import base64
import hashlib
import json
from pathlib import Path
import shlex
import sys

browser_configs = {
    "brave": "BraveSoftware/Brave-Browser",
    "chrome": "google-chrome",
    "chromium": "chromium",
    "edge": "microsoft-edge",
    "vivaldi": "vivaldi",
    "opera": "opera",
}

bridge_dir, config_dir = map(Path, sys.argv[1:3])
browser = sys.argv[3]
if browser not in browser_configs:
    sys.exit("Supported video pin browsers: " + ", ".join(browser_configs))

extension = json.loads((bridge_dir / "extension/manifest.json").read_text())
public_key = base64.b64decode(extension["key"])
extension_id = hashlib.sha256(public_key).hexdigest()[:32].translate(
    str.maketrans("0123456789abcdef", "abcdefghijklmnop")
)

launcher = bridge_dir / f"desktop-video-pin-{browser}"
binary = (bridge_dir / "desktop-video-pin").resolve()
launcher.write_text(f"#!/bin/sh\nexec {shlex.quote(str(binary))} --browser {browser} \"$@\"\n")
launcher.chmod(0o755)
manifest_dir = config_dir / browser_configs[browser] / "NativeMessagingHosts"
manifest_dir.mkdir(parents=True, exist_ok=True)
manifest = {
    "name": "local.desktop_video_pin",
    "description": "Forward KDE Desktop Media requests to the browser.",
    "path": str(launcher.resolve()),
    "type": "stdio",
    "allowed_origins": [f"chrome-extension://{extension_id}/"],
}
(manifest_dir / "local.desktop_video_pin.json").write_text(json.dumps(manifest, indent=2) + "\n")
print(f"Load this unpacked extension in {browser}: {bridge_dir / 'extension'}")
