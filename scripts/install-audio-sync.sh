#!/usr/bin/env bash
set -euo pipefail

source_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
build_dir=$(mktemp -d)
trap 'rm -rf -- "$build_dir"' EXIT
destination=${XDG_DATA_HOME:-"$HOME/.local/share"}/desktop-media-audio-sync
version=1.9.6

cd -- "$build_dir"
curl -fLSs --retry 2 "https://codeload.github.com/ggml-org/whisper.cpp/tar.gz/refs/tags/v$version" -o whisper.tar.gz
curl -fLSs --retry 2 'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en-q5_1.bin' -o ggml-base.en-q5_1.bin
sha256sum -c <<'CHECKSUMS'
7ab15dc88022d2425ad94dcffd8abbf1b6d7018089b4e48d6b40780738e0b445  whisper.tar.gz
4baf70dd0d7c4247ba2b81fafd9c01005ac77c2f9ef064e00dcf195d0e2fdd2f  ggml-base.en-q5_1.bin
CHECKSUMS

tar -xzf whisper.tar.gz
cmake -S "whisper.cpp-$version" -B build -DCMAKE_BUILD_TYPE=Release \
    -DBUILD_SHARED_LIBS=OFF -DWHISPER_BUILD_TESTS=OFF -DWHISPER_BUILD_SERVER=OFF
cmake --build build --parallel "${BUILD_JOBS:-4}" --target whisper-cli
install -d "$destination"
install -m 755 build/bin/whisper-cli "$source_dir/audio-sync/match.py" "$destination/"
install -m 644 ggml-base.en-q5_1.bin "$destination/"
install -m 644 "whisper.cpp-$version/LICENSE" "$destination/LICENSE.whisper.cpp"
printf 'Installed local audio sync to %s\n' "$destination"
