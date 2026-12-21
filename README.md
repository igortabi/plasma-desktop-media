# Plasma Desktop Media

Desktop Media is a KDE Plasma 6 widget for Spotify and YouTube playback on Linux. It can pin playback controls above fullscreen windows, show scrolling karaoke lyrics, and sync those lyrics to browser or Spotify playback.

## Preview

| Karaoke player | Appearance settings |
| --- | --- |
| ![Pinned Desktop Media player with highlighted karaoke lyrics](docs/screenshots/karaoke-player.png) | ![Appearance settings for player colors, background opacity, lyric size, artwork, and automatic scrolling](docs/screenshots/appearance-settings.png) |

Customize the widget from **Configure Desktop Media → Appearance**. You can change player and lyric colors, background opacity, lyric text size, album artwork visibility, and whether the lyrics pane follows the active line.

## Features

- Pin the controls, drag them from a blank area, and drop them on either monitor. Drag the bottom-left corner to resize. The widget remembers its placement and size.
- Enable lyrics from LRCLIB. The player highlights and scrolls the active line. It uses word timestamps when available and labels estimated word timing.
- On YouTube, use the video's music credits to find the song. Choose a song if the video credits several tracks. Named timestamps in the description can sync a song to the video. Shorter edits may use estimated timing until audio sync finds a match.
- Use **Audio sync** to match a short playback sample to the loaded lyrics. With automatic sync enabled, the widget listens once per new song and periodically rechecks regular YouTube videos for cuts and tempo changes. **Sync lyrics** lets you align the timing manually by selecting the line you hear.
- With the optional Chromium extension, **Pin video** opens the playing YouTube video in Picture-in-Picture. For a YouTube Music track with a **Video** mode, switch to that mode before pinning.

## Browser support

| Browser | Playback controls, YouTube lyrics, and audio sync | Picture-in-Picture |
| --- | --- | --- |
| Firefox | [Plasma Integration for Firefox](https://addons.mozilla.org/firefox/addon/plasma-integration/) | Use Firefox’s built-in Picture-in-Picture control |
| Brave, Chrome, Chromium, Edge, Vivaldi, and Opera | Plasma Integration for Chromium browsers | Optional Desktop Video Pin extension |
| Spotify desktop app | Playback and lyrics through MPRIS, with optional audio sync | — |

Install the `plasma-browser-integration` system package and the Plasma Integration extension in every browser you want the widget to see. The widget uses the browser-specific KDE media session when several browsers are open.

## Install from a download

Download [the prebuilt widget](https://github.com/igortabi/plasma-desktop-media/releases/latest/download/plasma-desktop-media-linux-x86_64.plasmoid) for Linux x86_64. In Plasma, open **Add Widgets → Get New Widgets → Install Widget From Local File**, select the `.plasmoid`, and add **Desktop Media** to the desktop.

You can also install from a terminal:

```bash
kpackagetool6 --type Plasma/Applet --install ./plasma-desktop-media-linux-x86_64.plasmoid
```

For an existing installation, use `--upgrade`. If Plasma still has an older copy loaded, log out and back in. The binary widget targets Qt 6.8 or newer and requires Plasma 6 on Wayland with its LayerShellQt QML module. The package was tested on Plasma 6.8.4 with Qt 6.12.1.

### Optional prebuilt companions

Download and extract [the companion bundle](https://github.com/igortabi/plasma-desktop-media/releases/latest/download/plasma-desktop-media-companions-linux-x86_64.tar.gz), then run the installer for the features you want:

```bash
cd plasma-desktop-media-companions
./install.sh --video-pin brave
./install.sh --audio-sync
```

For Picture-in-Picture, replace `brave` with `chrome`, `chromium`, `edge`, `vivaldi`, or `opera` as appropriate. Load the unpacked extension from the path printed by the installer and enable the **Desktop Video Pin** KWin script. The audio bundle includes the model and a CPU build of Whisper. Its audio executable requires glibc 2.43 or newer and libstdc++ with `GLIBCXX_3.4.32`. If your distro has an older runtime, you can build the optional audio component locally using the source instructions below.

## Build from source

### Requirements

- KDE Plasma 6 on Wayland, with Plasma's MPRIS and browser integration components and the LayerShellQt QML module. Tested with Plasma 6.8 and Qt 6.12.
- A C++17 compiler, CMake, and the Qt 6 Core, GUI, QML, and D-Bus development files.
- A supported browser with Plasma Integration for YouTube playback metadata, or Spotify for desktop playback.
- For optional local audio sync, Python 3, `pactl`, and `parec` with PulseAudio or PipeWire's PulseAudio compatibility service. The audio installer also uses `curl`, `tar`, and `sha256sum`.

### Install

```bash
git clone https://github.com/igortabi/plasma-desktop-media.git
cd plasma-desktop-media
./scripts/install.sh
```

The installer builds the native Qt helper and installs the widget under `${XDG_DATA_HOME:-$HOME/.local/share}`. Log out and back in if Plasma hasn't picked up the installation. Then use **Enter Edit Mode → Add Widgets** and add **Desktop Media** to the desktop.

### Enable local audio sync

```bash
./scripts/install-audio-sync.sh
```

This builds the Whisper CLI and installs an English model of about 57 MiB. Reload Plasma after installing it. Play a song with timed lyrics and turn on **Lyrics**. Use **Stop** to cancel a capture or toggle **Automatically sync lyrics from audio** in the widget's right-click menu.

### Enable Picture-in-Picture on Chromium browsers

```bash
./scripts/install.sh --video-pin brave
```

Replace `brave` with your Chromium browser’s installer name. Open its extensions page, enable **Developer mode**, and choose **Load unpacked**. Select the extension directory printed by the installer. If you already have a copy of **Desktop Video Pin** loaded, replace it with this copy. In KDE System Settings, enable the **Desktop Video Pin** KWin script for window placement. The **Pin video** button uses the selected browser when the page provides a video. In Firefox, use the browser’s built-in Picture-in-Picture control.

## Privacy and timing

Enabling **Lyrics** sends track metadata to [LRCLIB](https://lrclib.net/docs). For YouTube, the widget fetches the public watch page to read its music credits. The Chromium extension connects to a local helper and uses the browser’s debugger permission to open Picture-in-Picture on the requested YouTube tab.

Audio sync captures 12 seconds from the selected app's playback stream. It doesn't use the microphone or upload audio. The temporary sample and transcript are discarded after the attempt. Music with loud effects, dialogue, or repeated vocals may need manual alignment.

## Source layout

| Directory | Contents |
| --- | --- |
| `plasmoid/` | QML widget, lyric timing, YouTube credits, and native Qt screen and audio helpers |
| `audio-sync/` | Local playback capture, transcription bridge, and lyric alignment |
| `browser-pin/` | Chromium extension and D-Bus native messaging host |
| `kwin/` | Companion KWin scripts for pinned windows |
| `scripts/` | Build and per-user installation scripts |

The repository includes the js-yaml distribution and its license. The separate audio installer fetches [whisper.cpp](https://github.com/ggml-org/whisper.cpp) and its model from upstream.

## License

You may use, modify, fork, and share the project's code under the [MIT License with the Commons Clause](LICENSE). Keep the copyright and license notices when you redistribute it. The Commons Clause restricts selling the software and charging for a product or service whose value comes substantially from it. Third-party components retain their own license terms.
