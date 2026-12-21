#!/usr/bin/env bash
set -euo pipefail

source_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
output=${1:-"$PWD/plasma-desktop-media-linux-x86_64.plasmoid"}
build_dir=$(mktemp -d)
trap 'rm -rf -- "$build_dir"' EXIT
qt_args=()
if [[ -n ${QT_SDK:-} ]]; then
    qt_args+=("-DCMAKE_PREFIX_PATH=$QT_SDK")
fi

cmake -S "$source_dir" -B "$build_dir/build" -DCMAKE_BUILD_TYPE=Release "${qt_args[@]}"
cmake --build "$build_dir/build" --parallel "${BUILD_JOBS:-4}"
cmake --install "$build_dir/build" --prefix "$build_dir/package"
widget="$build_dir/package/plasma/plasmoids/local.desktop-media"
install -m 644 "$source_dir/LICENSE" "$widget/LICENSE"
python3 - "$widget" "$output" <<'PY'
from pathlib import Path
import sys
from zipfile import ZIP_DEFLATED, ZipFile

widget, output = map(Path, sys.argv[1:])
output.parent.mkdir(parents=True, exist_ok=True)
with ZipFile(output, "w", compression=ZIP_DEFLATED) as archive:
    for source in sorted(widget.rglob("*")):
        if source.is_file():
            archive.write(source, source.relative_to(widget))
PY
printf 'Wrote %s\n' "$output"
