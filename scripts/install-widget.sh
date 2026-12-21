#!/usr/bin/env bash
set -euo pipefail

fail() {
    printf 'Desktop Media: %s\n' "$*" >&2
    exit 1
}

plasma_owner() {
    busctl --user --timeout=2s call org.freedesktop.DBus /org/freedesktop/DBus \
        org.freedesktop.DBus GetNameOwner s org.kde.plasmashell 2>/dev/null
}

reload_plasma() {
    if systemctl --user is-active --quiet plasma-plasmashell.service 2>/dev/null; then
        printf 'Reloading Plasma to apply the widget update…\n'
        systemctl --user restart plasma-plasmashell.service
        return
    fi

    local previous_owner current_owner
    previous_owner=$(plasma_owner) || return 0
    printf 'Reloading Plasma to apply the widget update…\n'
    command -v kstart >/dev/null && kstart -- plasmashell --replace || return 1
    for attempt in {1..20}; do
        if current_owner=$(plasma_owner) && [[ $current_owner != "$previous_owner" ]]; then
            return 0
        fi
        sleep 0.25
    done
    return 1
}

(( EUID != 0 )) || fail "Run this as your regular desktop user. The installer uses sudo for system packages."
[[ $(uname -m) == x86_64 ]] || fail "The downloaded widget requires x86_64 Linux. See the README to build from source."

if [[ -r /etc/os-release ]]; then
    source /etc/os-release
elif [[ -r /usr/lib/os-release ]]; then
    source /usr/lib/os-release
else
    fail "Could not identify your Linux distribution."
fi

case ${ID:-} in
    arch|cachyos)
        packages=(kpackage layer-shell-qt qt6-declarative plasma-browser-integration)
        ;;
    fedora)
        [[ ! -e /run/ostree-booted ]] || fail "This installer supports package-based Fedora KDE. See the README for manual widget installation on Fedora Kinoite."
        [[ ${VERSION_ID:-} =~ ^[0-9]+$ ]] && (( VERSION_ID >= 44 )) ||
            fail "This installer requires Fedora KDE 44 or newer."
        packages=(kf6-kpackage layer-shell-qt plasma-browser-integration)
        ;;
    ubuntu|kubuntu)
        version=${VERSION_ID:-}
        [[ $version =~ ^([0-9]{2})\.([0-9]{2})$ ]] &&
            (( 10#${BASH_REMATCH[1]} * 100 + 10#${BASH_REMATCH[2]} >= 2604 )) ||
            fail "This installer requires Kubuntu 26.04 or newer."
        packages=(kpackagetool6 qml6-module-org-kde-layershell plasma-browser-integration)
        ;;
    *)
        fail "Unsupported distribution (${PRETTY_NAME:-${ID:-unknown}}). See the README for manual installation."
        ;;
esac

command -v plasmashell >/dev/null || fail "Install the KDE Plasma desktop first."
command -v curl >/dev/null || fail "Install curl and rerun the installer."

widget=plasma-desktop-media-linux-x86_64.plasmoid
release_url=https://github.com/igortabi/plasma-desktop-media/releases/latest/download
temp_dir=$(mktemp -d)
trap 'rm -rf -- "$temp_dir"' EXIT

printf 'Downloading Desktop Media for %s…\n' "${PRETTY_NAME:-$ID}"
(
    cd -- "$temp_dir" || exit 1
    curl -fsSL --retry 2 --proto '=https' --proto-redir '=https' \
        --remote-name "$release_url/$widget" \
        --remote-name "$release_url/SHA256SUMS" || exit 1
    awk -v file="$widget" '$2 == file || $2 == "*" file' SHA256SUMS |
        sha256sum --check --strict -
) || fail "Could not download and verify the widget. No packages were changed."

printf 'Checking system dependencies…\n'
case $ID in
    arch|cachyos)
        if ! pacman -Q "${packages[@]}" >/dev/null 2>&1; then
            sudo pacman -Syu --needed "${packages[@]}"
        fi
        ;;
    fedora)
        if ! rpm -q "${packages[@]}" >/dev/null 2>&1; then
            sudo dnf install "${packages[@]}"
        fi
        ;;
    ubuntu|kubuntu)
        sudo apt-get update
        sudo apt-get install "${packages[@]}"
        ;;
esac

data_dir=${XDG_DATA_HOME:-"$HOME/.local/share"}
action=--install
if [[ -f "$data_dir/plasma/plasmoids/local.desktop-media/metadata.json" ]]; then
    action=--upgrade
fi
kpackagetool6 --type Plasma/Applet "$action" "$temp_dir/$widget"

if [[ $action == --upgrade ]]; then
    if ! reload_plasma; then
        printf 'Desktop Media was updated. Plasma could not reload automatically. Log out and back in to load it.\n' >&2
    fi
else
    printf '\nAdd Desktop Media from Plasma’s Add Widgets menu.\n'
fi
printf 'Use the Plasma (Wayland) session.\n'
printf 'For browser playback, install the Plasma Integration extension in your browser.\n'
printf '%s\n' 'https://github.com/igortabi/plasma-desktop-media#3-connect-your-browser'
