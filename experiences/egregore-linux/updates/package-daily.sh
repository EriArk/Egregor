#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Maintainer build target, run in the cross-build environment (Wine + display).
# Use the three clean staging directories from package.py and windows/stage.py.
set -euo pipefail
publish=()
case "${1:-}" in
  --publish-private) publish=(--publish-private); shift ;;
  --publish*) echo 'Public Daily uploads are disabled. Use local builds or an explicitly authorized --publish-private archive.' >&2; exit 2 ;;
esac
here=$(cd "$(dirname "$0")" && pwd)
linux=$(realpath "${1:?Linux staging directory}")
windows=$(realpath "${2:?Windows staging directory}")
armada=$(realpath "${4:?Armada AArch64 staging directory}")
out=$(realpath -m "${3:?New output directory}")
version=$(cat "$here/build.txt")
test "$(cat "$linux/.egregore-bundle")" = "$version"
test -z "$(git -C "$here" status --porcelain)"
if ((${#publish[@]})); then
  python3 "$here/../tools/bake_shaders.py" "$linux" --compare "$windows" "$armada"
fi
test "$(cat "$armada/.egregore-bundle")" = "$version"
for file in egregore egregore-launcher; do
  readelf -h "$armada/$file" | grep -q 'AArch64'
done
test ! -e "$armada/godot" && test ! -e "$armada/records" || exit 1
mkdir "$out"
tar -C "$armada" --transform='s,^\.,Egregore,' -cf - . | gzip -2 >"$out/Egregore-Armada-aarch64.tar.gz"
cp "$here/../README.md" "$linux/README.md"
makensis -V2 "-DBUILD=$version" "-DDIST=$windows" \
  "-DOUTPUT=$out/Egregore-Setup-x64.exe" "$here/../windows/setup.nsi"
tar -C "$linux" --transform='s,^\.,Egregore,' -cf - . | gzip -2 >"$out/Egregore-Linux-x86_64.tar.gz"

# Install into a disposable Windows account. No developer DLLs on WINEPATH.
export WINEPREFIX
WINEPREFIX=$(mktemp -d)
unset WINEPATH
export WINEDLLOVERRIDES='mscoree,mshtml,winemenubuilder.exe='
trap 'wineserver -k || true; wineserver -w || true; rm -r -- "$WINEPREFIX"' EXIT
timeout 75 wineboot -i
profile="$WINEPREFIX/drive_c/users/$(id -un)"
if test -L "$profile/Desktop"; then unlink "$profile/Desktop"; fi
mkdir -p "$profile/Desktop"
test -d "$profile/AppData/Roaming" && test ! -L "$profile/AppData/Roaming" || exit 1
timeout 100 wine "$out/Egregore-Setup-x64.exe" /S
app="$profile/AppData/Local/Programs/Egregore/app-test-$version"
test -s "$app/egregore.exe" && test -s "$app/egregore-launcher.exe" || exit 1
if ((${#publish[@]})); then
  # Verify what the installer actually placed on disk before the first run.
  diff -qr "$windows" "$app"
  python3 "$here/verify_archive.py" "$linux" "$out/Egregore-Linux-x86_64.tar.gz"
  python3 "$here/verify_archive.py" "$armada" "$out/Egregore-Armada-aarch64.tar.gz"
  python3 "$here/../tools/bake_shaders.py" "$linux" --compare "$app"
fi
cp "$here/../../ship-home/tests/"{operations_training,echo_rift}.gd "$WINEPREFIX/"
(
  cd "$app"
  timeout 40 wine './records/python.exe' -I -B "$(winepath -w "$here/../tests/voice_worker.py")" '.\records\field_voice.py'
  timeout 120 wine ./godot.exe --headless --fixed-fps 60 --path '.\game' \
    --script "$(winepath -w "$WINEPREFIX/operations_training.gd")" | grep 'OPERATIONS TRAINING: PASS'
)
bash "$here/finish-daily.sh" "${publish[@]}" "$out"
