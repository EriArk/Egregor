#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Final stage of every local standalone build. Only run on the maintainer's
# own packages, after the Windows installer smoke and before distributing.
set -euo pipefail
publish=()
case "${1:-}" in
  --publish-private) publish=(--publish-private); shift ;;
  --publish*) echo 'Public Daily uploads are disabled. Use local builds or an explicitly authorized --publish-private archive.' >&2; exit 2 ;;
esac
here=$(cd "$(dirname "$0")" && pwd)
out=$(realpath "${1:?Path to the completed Linux + Windows pair}")
tmp=$(mktemp -d)
trap 'rm -r -- "$tmp"' EXIT
version=$(cat "$here/build.txt")
cd "$out"
tar -xzf Egregore-Linux-x86_64.tar.gz -C "$tmp"
game=$tmp/Egregore
test "$(cat "$game/.egregore-bundle")" = "$version"
test -x "$game/egregore" && test -x "$game/egregore-launcher" || exit 1
# Make sure this build includes the same game logic on both platforms.
7z x -y -o"$tmp/win" Egregore-Setup-x64.exe "app-test-$version/game/scripts/*.gd" \
    "app-test-$version/game/title/*.gd" >/dev/null
for part in scripts title; do
    for src in "$game/game/$part/"*.gd; do
        name=${src##*/}
        cmp "$src" "$tmp/win/app-test-$version/game/$part/$name"
        if [[ "$part" == scripts ]]; then
            cmp "$src" "$here/../../ship-home/scripts/$name"
        else
            cmp "$src" "$here/../title/$name"
        fi
    done
done
export XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache" EGREGORE_TEST_DIR="$tmp/data"
mkdir -p "$XDG_DATA_HOME"
unset EGREGORE_TITLE EGREGORE_DAILY TRAINEROS_SDK_ENDPOINT OCTOFOX_DESKTOP_SESSION
check() {
    local script="$1" status=0
    timeout 120 "$game/godot" --headless --fixed-fps 60 --path "$game/game" -s "$script" >"$tmp/check.log" 2>&1 || status=$?
    cat "$tmp/check.log"
    test "$status" = "${2:-0}"
    if grep -Eq 'SCRIPT ERROR:|^ERROR:' "$tmp/check.log"; then exit 1; fi
}
check "$here/../tests/title.gd"
check "$here/../tests/field_link.gd"
check "$here/../../ship-home/tests/field_people.gd"
check "$here/../../ship-home/tests/field_radio.gd"
check "$here/../../ship-home/tests/field_audio.gd"
check "$here/../../ship-home/tests/field_invites.gd"
timeout 40 "$game/records/python3" -I -B "$here/../tests/voice_worker.py" "$game/records/field_voice.py"
check "$here/../tests/options.gd"
check "$here/../../ship-home/tests/boarding_graphics.gd"
check "$here/../../ship-home/tests/academy_flight.gd"
check "$here/../../ship-home/tests/island_settlements.gd"
check "$here/../../ship-home/tests/daily.gd" 73
if ((${#publish[@]})); then
    python3 -B "$here/daily.py" --publish-private "$out"
else
    echo "Verified locally. Nothing queued for publication."
fi
