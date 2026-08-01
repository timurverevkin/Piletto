#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

CONFIGURATION="${1:-release}"
APP_NAME="Piletto"
BUILD_DIR="$ROOT/.build"
APP_DIR="$BUILD_DIR/${APP_NAME}.app"
CONTENTS="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RESOURCES_DIR="$CONTENTS/Resources"

echo "-> Building ${APP_NAME} (${CONFIGURATION})..."
swift build -c "$CONFIGURATION" --product "$APP_NAME"

BIN="$(swift build -c "$CONFIGURATION" --show-bin-path)/$APP_NAME"
if [[ ! -x "$BIN" ]]; then
  echo "error: binary not found at $BIN" >&2
  exit 1
fi

BIN_DIR="$(dirname "$BIN")"

echo "-> Building MLX Metal shaders..."
"$ROOT/Scripts/build-mlx-metallib.sh" "$BUILD_DIR/mlx-metal"
METALLIB="$BUILD_DIR/mlx-metal/mlx.metallib"
if [[ ! -f "$METALLIB" ]]; then
  echo "error: metallib was not produced" >&2
  exit 1
fi

echo "-> Assembling ${APP_DIR}..."
rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$BIN" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"
# MLX looks for mlx.metallib next to the executable (see mlx device.cpp).
cp "$METALLIB" "$MACOS_DIR/mlx.metallib"
cp "$ROOT/Resources/Info.plist" "$CONTENTS/Info.plist"

# App icon (temporary export from Sources/Icon)
ICON_ICNS="$ROOT/Resources/Icons/AppIcon.icns"
if [[ ! -f "$ICON_ICNS" ]]; then
  if [[ -x "$ROOT/Scripts/prepare-icons.sh" ]]; then
    "$ROOT/Scripts/prepare-icons.sh"
  fi
fi
if [[ -f "$ICON_ICNS" ]]; then
  cp "$ICON_ICNS" "$RESOURCES_DIR/AppIcon.icns"
fi

# Bundle SPM resource bundles (Localizable, Assets)
shopt -s nullglob
for bundle in "$(dirname "$BIN")"/*.bundle; do
  dest="$RESOURCES_DIR/$(basename "$bundle")"
  cp -R "$bundle" "$dest"
done
shopt -u nullglob

# Ad-hoc sign so Gatekeeper/SMAppService behave better locally
if command -v codesign >/dev/null 2>&1; then
  codesign --force --deep --sign - "$APP_DIR" 2>/dev/null || true
fi

echo "Built ${APP_DIR}"
echo "  open ${APP_DIR}"
