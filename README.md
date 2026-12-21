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
- **Pin video** opens the playing YouTube video in Picture-in-Picture in Firefox on Plasma Wayland, or in a Chromium browser with the optional Desktop Video Pin extension. For a YouTube Music track with a **Video** mode, switch to that mode before pinning.

## Install from a download

The prebuilt widget is for x86_64 Linux running **KDE Plasma on Wayland** with Qt 6.8 or newer and LayerShellQt 6.6 or newer. To check your session, run `echo "$XDG_SESSION_TYPE"`. If it reports `x11`, log out and choose **Plasma (Wayland)** on the login screen. The release was tested on CachyOS with Plasma 6.8.4 and Qt 6.12.1.

### One-command install

On Arch Linux, CachyOS, Fedora KDE 44 or newer with DNF, or Kubuntu 26.04 or newer, run this from a terminal as your regular user. It requires `curl` and an existing KDE Plasma desktop.

```bash
installer=$(curl -fsSL https://raw.githubusercontent.com/igortabi/plasma-desktop-media/main/scripts/install-widget.sh) && bash -c "$installer"
```

The [installer](scripts/install-widget.sh) detects your distro, verifies the latest release against its published checksum, installs the required system packages with `sudo`, and installs or upgrades the widget for your user. On Arch and CachyOS, pacman performs a full system upgrade if dependencies are missing.

On a first install, open **Add Widgets** and add **Desktop Media**. When upgrading, the installer reloads a running Plasma shell so the widget picks up the update. The desktop and panels may briefly disappear while Plasma reloads.

For YouTube, follow [Connect your browser](#3-connect-your-browser) to install the browser extension. Video pinning and local audio sync are available under [Optional companions](#optional-companions).

The steps below are also available for manual installation.

### 1. Install system packages

Use the commands for your distro. The `plasma-browser-integration` package is needed for browser playback. If you only use the Spotify desktop app, you can omit it.

**Arch Linux and CachyOS**

```bash
sudo pacman -Syu --needed kpackage layer-shell-qt qt6-declarative plasma-browser-integration
```

[Arch LayerShellQt package](https://archlinux.org/packages/extra/x86_64/layer-shell-qt/) · [Arch browser integration package](https://archlinux.org/packages/extra/x86_64/plasma-browser-integration/)

**Fedora KDE Plasma Desktop 44 or newer**

```bash
sudo dnf install kf6-kpackage layer-shell-qt plasma-browser-integration
```

[Fedora KPackage package](https://packages.fedoraproject.org/pkgs/kf6-kpackage/kf6-kpackage/) · [Fedora LayerShellQt package](https://packages.fedoraproject.org/pkgs/layer-shell-qt/layer-shell-qt/) · [Fedora browser integration package](https://packages.fedoraproject.org/pkgs/plasma-browser-integration/plasma-browser-integration/)

**Kubuntu 26.04 LTS**

```bash
sudo apt update
sudo apt install kpackagetool6 qml6-module-org-kde-layershell plasma-browser-integration
```

[Ubuntu KPackage tool](https://packages.ubuntu.com/resolute/kpackagetool6) · [Ubuntu LayerShellQt QML package](https://packages.ubuntu.com/resolute/qml6-module-org-kde-layershell) · [Ubuntu browser integration package](https://packages.ubuntu.com/resolute/plasma-browser-integration)

Debian 13 ships LayerShellQt 6.3, which lacks the screen-selection API this release uses for pinned windows. Use a Plasma environment with LayerShellQt 6.6 or newer. [Debian 13 LayerShellQt package](https://packages.debian.org/trixie/qml6-module-org-kde-layershell) · [LayerShellQt 6.6 API](https://github.com/KDE/layer-shell-qt/blob/v6.6.4/src/interfaces/window.h)

### 2. Add the widget

1. Download [plasma-desktop-media-linux-x86_64.plasmoid](https://github.com/igortabi/plasma-desktop-media/releases/latest/download/plasma-desktop-media-linux-x86_64.plasmoid).
2. Right-click the desktop, choose **Enter Edit Mode → Add Widgets**, then choose **Get New Widgets → Install Widget From Local File**. Select the downloaded `.plasmoid`.
3. Search for **Desktop Media** in **Add Widgets** and drag it onto the desktop or panel.

If you prefer the terminal, open it in your download directory and run this as your regular user.

```bash
kpackagetool6 --type Plasma/Applet --install ./plasma-desktop-media-linux-x86_64.plasmoid
```

For an existing installation, use `--upgrade` in place of `--install`. If Plasma still displays the old version, log out and back in.

### 3. Connect your browser

Install KDE’s **Plasma Integration** extension in each browser you want the widget to control. It forwards the browser’s media session to Plasma for playback controls and YouTube track detection.

| Browser | Official extension |
| --- | --- |
| Firefox | [Plasma Integration on Firefox Add-ons](https://addons.mozilla.org/en-US/firefox/addon/plasma-integration/) |
| Chrome, Chromium, Brave, Vivaldi, and Opera | [Plasma Integration on the Chrome Web Store](https://chromewebstore.google.com/detail/plasma-integration/cimiefiiaegbelhefglklhhakcgmhkai) |
| Microsoft Edge | [Plasma Integration on Microsoft Edge Add-ons](https://microsoftedge.microsoft.com/addons/detail/plasma-integration/dnnckbejblnejeabhcmhklcaljjpdjeh) |

1. Open the store link in your browser and choose **Add to Firefox**, **Add to Chrome**, or **Get**. Approve the installation when prompted.
2. Restart the browser after installing the distro package and extension. Play a YouTube video and check that its title appears in Plasma’s **Media Player** system tray applet, then in **Desktop Media**.
3. If Plasma Integration reports that it cannot connect to its host, check that `command -v plasma-browser-integration-host` finds it. For a Snap or Flatpak browser, consult KDE’s native messaging instructions for your package. [KDE Plasma Browser Integration](https://community.kde.org/Plasma/Browser_Integration)

Spotify’s desktop app connects through MPRIS and needs no extension. See [Picture-in-Picture in Firefox](#picture-in-picture-in-firefox) for Firefox setup. For the widget’s **Pin video** button in a Chromium browser, install **Desktop Video Pin** below.

## Optional companions

Download the [companion bundle](https://github.com/igortabi/plasma-desktop-media/releases/latest/download/plasma-desktop-media-companions-linux-x86_64.tar.gz) into the same directory and extract it.

```bash
tar -xzf plasma-desktop-media-companions-linux-x86_64.tar.gz
cd plasma-desktop-media-companions
```

### Picture-in-Picture in Firefox

Install [Plasma Integration for Firefox](https://addons.mozilla.org/en-US/firefox/addon/plasma-integration/) and its system package, then play a YouTube video. Click **Pin video** in Desktop Media. The widget brings the playing tab forward and sends Firefox’s Picture-in-Picture shortcut after KWin confirms that Firefox has focus. This works in the Plasma Wayland session and uses the Firefox helper bundled with the widget.

If Firefox cannot take focus or the shortcut is unavailable on your keyboard layout, open Picture-in-Picture from the video tab.

- Press **Ctrl+Shift+]**.
- **Shift-right-click** the YouTube video and choose **Watch in Picture-in-Picture**. Exit video fullscreen first if you use the menu.
- Hover over the video and click Firefox’s Picture-in-Picture toggle. If the toggle is hidden, search for **Picture-in-Picture** in Firefox Settings and enable the video controls.

On YouTube Music, switch to **Video** if there’s a **Song / Video** switch. [Mozilla’s Picture-in-Picture guide](https://support.mozilla.org/en-US/kb/about-picture-picture-firefox)

### Pin YouTube video from the widget in Chromium browsers

1. Install Python 3 if `python3 --version` fails. Use `sudo pacman -S --needed python` on Arch or CachyOS, `sudo dnf install python3` on Fedora, or `sudo apt install python3` on Kubuntu.
2. From the extracted bundle, run `./install.sh --video-pin brave`, substituting your browser’s name from the table. The installer prints the full extension folder path.
3. Open your browser’s extensions page, enable **Developer mode**, click **Load unpacked**, and select the printed folder. If **Desktop Video Pin** is already installed from a different folder, remove that copy first. Use a native browser package with its default profile location for the installer’s native messaging registration.
4. In KDE **System Settings**, search for **KWin Scripts**, enable **Desktop Video Pin**, and apply the change. Play a YouTube video and click **Pin video** in the widget. For YouTube Music, switch to **Video** first if the track has that mode.

| Browser | Installer name | Extensions page |
| --- | --- | --- |
| Brave | `brave` | `brave://extensions` |
| Chrome | `chrome` | `chrome://extensions` |
| Chromium | `chromium` | `chrome://extensions` |
| Edge | `edge` | `edge://extensions` |
| Vivaldi | `vivaldi` | `vivaldi://extensions` |
| Opera | `opera` | `opera://extensions` |

### Sync lyrics from local audio

Install the playback capture tools and Python 3 for your distro.

| Distro | Command |
| --- | --- |
| Arch Linux and CachyOS | `sudo pacman -S --needed libpulse python` |
| Fedora KDE | `sudo dnf install pulseaudio-utils python3` |
| Kubuntu | `sudo apt install pulseaudio-utils python3` |

Run `pactl info` to confirm that PulseAudio or PipeWire’s PulseAudio service is reachable. The bundled audio executable requires glibc 2.43 or newer and libstdc++ with `GLIBCXX_3.4.32`. Check glibc with `getconf GNU_LIBC_VERSION`. If the runtime is older, follow [Build the audio helper locally](#build-the-audio-helper-locally) and keep using the prebuilt widget.

```bash
./install.sh --audio-sync
```

Log out and back in to reload Plasma. Play a song with timed lyrics, turn on **Lyrics**, and try **Audio sync**. To start sync when a new track plays, enable **Automatically sync lyrics from audio** in the widget’s right-click menu.

## Build from source

Use the same Plasma, LayerShellQt, and browser requirements as the download. Install a C and C++17 toolchain, CMake, Git, Qt 6 development files, and the Wayland development tools and Plasma protocol definitions.

| Distro | Build packages |
| --- | --- |
| Arch Linux and CachyOS | `sudo pacman -S --needed base-devel cmake git qt6-base qt6-declarative wayland plasma-wayland-protocols` |
| Fedora KDE | `sudo dnf install gcc gcc-c++ cmake make git pkgconf-pkg-config qt6-qtbase-devel qt6-qtdeclarative-devel wayland-devel plasma-wayland-protocols-devel` |
| Kubuntu | `sudo apt install build-essential cmake git pkg-config qt6-base-dev qt6-declarative-dev libwayland-dev libwayland-bin plasma-wayland-protocols` |

```bash
git clone https://github.com/igortabi/plasma-desktop-media.git
cd plasma-desktop-media
./scripts/install.sh
```

The installer builds the native Qt helper and installs the widget under `${XDG_DATA_HOME:-$HOME/.local/share}`. Log out and back in if Plasma hasn't picked up the installation, then add **Desktop Media** from **Add Widgets**.

To build and register the Chromium video pin helper too, run `./scripts/install.sh --video-pin brave` with the installer name for your browser. Continue with the **Load unpacked** and **KWin Scripts** steps in [Pin YouTube video from the widget](#pin-youtube-video-from-the-widget-in-chromium-browsers).

### Build the audio helper locally

This builds only the optional audio helper. It works with either a downloaded or a locally built widget. Install the [playback capture tools](#sync-lyrics-from-local-audio) first, then install the toolchain for your distro.

| Distro | Build packages |
| --- | --- |
| Arch Linux and CachyOS | `sudo pacman -S --needed base-devel cmake git curl` |
| Fedora KDE | `sudo dnf install gcc-c++ cmake make git curl tar` |
| Kubuntu | `sudo apt install build-essential cmake git curl` |

From a terminal, clone the source and run the audio installer. If you already have the source checked out, open a terminal there and run the last command.

```bash
git clone https://github.com/igortabi/plasma-desktop-media.git
cd plasma-desktop-media
./scripts/install-audio-sync.sh
```

This compiles Whisper for your system and downloads an English model of about 57 MiB. Log out and back in to make the helper available to the widget.

## Privacy and timing

Enabling **Lyrics** sends track metadata to [LRCLIB](https://lrclib.net/docs). For YouTube, the widget fetches the public watch page to read its music credits. The Chromium extension connects to a local helper and uses the browser’s debugger permission to open Picture-in-Picture on the requested YouTube tab. The Firefox helper sends the browser’s built-in shortcut through KWin when you click **Pin video**.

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
