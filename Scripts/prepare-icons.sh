#!/usr/bin/env bash
# Build AppIcon.icns + transparent Applications.icns from Sources/Icon export.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC_MASTER="$ROOT/Sources/Icon/main.png"
SRC_PNG="$ROOT/Sources/Icon/temp-iOS-Default-1024x1024@1x.png"
OUT_DIR="$ROOT/Resources/Icons"
ICONSET="$OUT_DIR/AppIcon.iconset"
APP_ICNS="$OUT_DIR/AppIcon.icns"
CLEAR_ICONSET="$OUT_DIR/ClearApps.iconset"
CLEAR_ICNS="$OUT_DIR/ClearApps.icns"

if [[ -f "$SRC_MASTER" ]]; then
  # Edge-to-edge artwork looks oversized in Dock; pad to ~82% like system icons.
  xcrun swift "$ROOT/Scripts/pad-icon.swift" "$SRC_MASTER" "$SRC_PNG" 0.82
elif [[ ! -f "$SRC_PNG" ]]; then
  echo "error: missing icon at $SRC_MASTER or $SRC_PNG" >&2
  exit 1
fi

mkdir -p "$OUT_DIR"
rm -rf "$ICONSET" "$CLEAR_ICONSET"
mkdir -p "$ICONSET" "$CLEAR_ICONSET"

# Normalize to 8-bit sRGB PNG for iconutil
WORK="$OUT_DIR/_master-1024.png"
sips -s format png -s formatOptions default "$SRC_PNG" --out "$WORK" >/dev/null
sips -z 1024 1024 "$WORK" --out "$WORK" >/dev/null

sizes=(16 32 128 256 512)
for size in "${sizes[@]}"; do
  sips -z "$size" "$size" "$WORK" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
  sips -z $((size * 2)) $((size * 2)) "$WORK" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
# 1024@2x not required for mac; icon_512x512@2x covers 1024

iconutil -c icns "$ICONSET" -o "$APP_ICNS"
rm -rf "$ICONSET"

# Fully transparent Applications placeholder icon
CLEAR_MASTER="$OUT_DIR/_clear-1024.png"
# 1x1 transparent → scale
python3 - <<'PY' "$CLEAR_MASTER"
import struct, zlib, sys
path = sys.argv[1]
# Minimal 1024x1024 RGBA PNG, all zeros (transparent)
w = h = 1024
raw = b"".join(b"\x00" + b"\x00\x00\x00\x00" * w for _ in range(h))
def chunk(tag, data):
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xffffffff)
ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
open(path, "wb").write(png)
PY

for size in "${sizes[@]}"; do
  sips -z "$size" "$size" "$CLEAR_MASTER" --out "$CLEAR_ICONSET/icon_${size}x${size}.png" >/dev/null
  sips -z $((size * 2)) $((size * 2)) "$CLEAR_MASTER" --out "$CLEAR_ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$CLEAR_ICONSET" -o "$CLEAR_ICNS"
rm -rf "$CLEAR_ICONSET" "$CLEAR_MASTER" "$WORK"

echo "Wrote $APP_ICNS"
echo "Wrote $CLEAR_ICNS"
