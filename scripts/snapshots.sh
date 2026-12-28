#!/bin/bash
# Screenshots of every section with real Liquid Glass: the app is launched normally
# (glass needs a LaunchServices launch) and this script, which needs screen recording
# permission for the terminal, captures each region when the app asks for it. Without
# the permission the app captures its own window: the same, minus what is behind it.
#
#   scripts/snapshots.sh <out-dir> [app] [extra app args…]
set -euo pipefail
OUT="${1:?out dir}"
APP="${2:-build/DerivedData/Build/Products/Release/SuckMyDisk.app}"
shift $(( $# >= 2 ? 2 : 1 ))
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
rm -f "$OUT"/*.png

# A copy in /tmp with its own bundle ID. Reopening it can't reach an installed SuckMyDisk
# that is running, and it writes only here: on an external disk macOS would ask first.
TMP="$(mktemp -d /tmp/smd-snapshots.XXXXXX)"
TMP="$(cd "$TMP" && pwd -P)"
COPY="$TMP/SuckMyDisk.app"
trap 'pkill -f "$COPY/Contents/MacOS/SuckMyDisk" || true; rm -rf "$TMP"' EXIT
mkdir "$TMP/out"
ditto "$APP" "$COPY"
plutil -replace CFBundleIdentifier -string com.kadaliao.SuckMyDisk.snapshots "$COPY/Contents/Info.plist"
codesign --force --deep --sign - "$COPY" 2>/dev/null

capture=()
if screencapture -x -R0,0,1,1 "$TMP/probe.png" 2>/dev/null; then capture=(--snapshot-external); fi
open -n "$COPY" --args --snapshot "$TMP/out" ${capture[@]+"${capture[@]}"} "$@"
sleep 1.5
# Launched with arguments, the app may start without its window; reopening brings it up.
open "$COPY"
deadline=$((SECONDS + 240))
while pgrep -f "$COPY/Contents/MacOS/SuckMyDisk" >/dev/null && [ $SECONDS -lt $deadline ]; do
  for r in "$TMP/out"/*.region; do
    [ -e "$r" ] || continue
    sleep 0.3
    screencapture -x -R"$(cat "$r")" "${r%.region}"
    rm -f "$r"
  done
  sleep 0.2
done
cp "$TMP/out"/*.png "$OUT"/
ls "$OUT"
