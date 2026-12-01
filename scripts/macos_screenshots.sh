#!/bin/bash
# Launch the Mac app with a screenshot scene and save 1280x800 PNGs.
# Usage: macos_screenshots.sh /path/to/Accessicook.app /path/to/output-dir
set -euo pipefail

APP="${1:?app path required}"
OUT="${2:?output directory required}"
BIN="$APP/Contents/MacOS/Accessicook"

if [ ! -x "$BIN" ]; then
  echo "No executable at $BIN" >&2
  exit 1
fi

mkdir -p "$OUT"

capture() {
  local scene="$1"
  local name="$2"
  local dest="$OUT/${name}.png"
  rm -f "$dest"
  echo "Capturing $scene -> $dest"
  "$BIN" -AccessicookScreenshot "$scene" -AccessicookScreenshotPath "$dest" &
  local pid=$!
  local i
  for i in $(seq 1 60); do
    if [ -s "$dest" ]; then
      break
    fi
    if ! kill -0 "$pid" 2>/dev/null; then
      break
    fi
    sleep 0.5
  done
  wait "$pid" || true
  if [ ! -s "$dest" ]; then
    echo "Failed to write $dest" >&2
    exit 1
  fi
  sips -g pixelWidth -g pixelHeight "$dest"
}

capture browse 01-browse
capture recipe 02-recipe
capture cook 03-cook-step-by-step
capture search 04-search
capture favorites 05-favorites
capture settings 06-settings

# App Store Connect wants exactly 1280x800. The runner's screen is shorter than that, so pad
# the window capture downward (Pillow comes from a throwaway virtual environment).
HERE="$(cd "$(dirname "$0")" && pwd)"
VENV="$(mktemp -d)/venv"
python3 -m venv "$VENV"
"$VENV/bin/pip" install --quiet pillow
"$VENV/bin/python" "$HERE/pad_mac_screenshot.py" "$OUT"/*.png
for f in "$OUT"/*.png; do
  sips -g pixelWidth -g pixelHeight "$f"
done

echo "Wrote screenshots to $OUT"
ls -la "$OUT"
