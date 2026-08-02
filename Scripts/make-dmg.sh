#!/usr/bin/env bash
# Build a styled Piletto.dmg with custom background + transparent Applications drop target.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

CONFIGURATION="${1:-release}"
APP_NAME="Piletto"
VOL_NAME="Piletto"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$ROOT/Resources/Info.plist" 2>/dev/null || echo "1.0.0")"
BUILD_DIR="$ROOT/.build"
APP_DIR="$BUILD_DIR/${APP_NAME}.app"
DMG_DIR="$BUILD_DIR/dmg"
STAGE="$DMG_DIR/stage"
RW_DMG="$DMG_DIR/${APP_NAME}-rw.dmg"
FINAL_DMG="$BUILD_DIR/${APP_NAME}-${VERSION}.dmg"
BG_SRC="$ROOT/Resources/DMG/background.png"
BG_PNG="$DMG_DIR/background.png"
ICONS="$ROOT/Resources/Icons"
APP_ICNS="$ICONS/AppIcon.icns"
CLEAR_ICNS="$ICONS/ClearApps.icns"

# Matches Resources/DMG/background.png (800×500)
# Applications sits in the dashed frame on the right
WINDOW_W=800
WINDOW_H=500
ICON_SIZE=168
APP_ICON_X=155
APP_ICON_Y=270
APPS_ICON_X=640
APPS_ICON_Y=270

echo "-> Preparing icons…"
chmod +x "$ROOT/Scripts/prepare-icons.sh"
"$ROOT/Scripts/prepare-icons.sh"

# Avoid stale /Volumes/Piletto from a previous run
hdiutil detach "/Volumes/${VOL_NAME}" -force >/dev/null 2>&1 || true
hdiutil detach "/Volumes/${VOL_NAME} 1" -force >/dev/null 2>&1 || true

echo "-> Building app (${CONFIGURATION})…"
"$ROOT/Scripts/build.sh" "$CONFIGURATION"

if [[ ! -d "$APP_DIR" ]]; then
  echo "error: missing $APP_DIR" >&2
  exit 1
fi

echo "-> Using provided DMG background…"
if [[ ! -f "$BG_SRC" ]]; then
  echo "error: missing background at $BG_SRC" >&2
  exit 1
fi
mkdir -p "$DMG_DIR"
cp "$BG_SRC" "$BG_PNG"

echo "-> Staging volume contents…"
rm -rf "$STAGE" "$RW_DMG" "$FINAL_DMG"
mkdir -p "$STAGE/.background"
cp -R "$APP_DIR" "$STAGE/${APP_NAME}.app"
ln -s /Applications "$STAGE/Applications"
cp "$BG_PNG" "$STAGE/.background/background.png"
# Do not set-icon on the .app — Finder custom icons leave resource forks
# that codesign (Hardened Runtime) rejects. Dock icon comes from AppIcon.icns.
chmod +x "$ROOT/Scripts/sign-app.sh"
"$ROOT/Scripts/sign-app.sh" "$STAGE/${APP_NAME}.app"

echo "-> Creating read-write DMG…"
# Leave headroom for Finder alias + DS_Store
hdiutil create \
  -volname "$VOL_NAME" \
  -srcfolder "$STAGE" \
  -ov \
  -format UDRW \
  -fs HFS+ \
  -size 220m \
  "$RW_DMG" >/dev/null

echo "-> Mounting and styling Finder window…"
MOUNT_OUT="$(hdiutil attach -readwrite -noverify -noautoopen "$RW_DMG")"
MOUNT_DIR="$(echo "$MOUNT_OUT" | awk '/\/Volumes\// {print $3; exit}')"
if [[ -z "${MOUNT_DIR:-}" || ! -d "$MOUNT_DIR" ]]; then
  echo "error: failed to mount $RW_DMG" >&2
  echo "$MOUNT_OUT"
  exit 1
fi

cleanup() {
  hdiutil detach "$MOUNT_DIR" -force >/dev/null 2>&1 || true
}
trap cleanup EXIT

mkdir -p "$MOUNT_DIR/.background"
cp "$BG_PNG" "$MOUNT_DIR/.background/background.png"

# Symlink to /Applications — Finder aliases with a transparent custom icon
# often refuse drops ("nothing happens"). Symlink is the reliable install target.
rm -f "$MOUNT_DIR/Applications" "$MOUNT_DIR/Applications " "$MOUNT_DIR/ "
ln -s /Applications "$MOUNT_DIR/Applications"

osascript <<EOF
tell application "Finder"
  tell disk "$VOL_NAME"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set the bounds of container window to {200, 120, $((200 + WINDOW_W)), $((120 + WINDOW_H))}
    set theViewOptions to the icon view options of container window
    set arrangement of theViewOptions to not arranged
    set icon size of theViewOptions to $ICON_SIZE
    set background picture of theViewOptions to file ".background:background.png"
    set position of item "${APP_NAME}.app" to {$APP_ICON_X, $APP_ICON_Y}
    set position of item "Applications" to {$APPS_ICON_X, $APPS_ICON_Y}
    update without registering applications
    delay 1
    close
    open
    delay 1
    set position of item "${APP_NAME}.app" to {$APP_ICON_X, $APP_ICON_Y}
    set position of item "Applications" to {$APPS_ICON_X, $APPS_ICON_Y}
    close
  end tell
end tell
EOF

sync
sleep 1

echo "-> Compressing final DMG…"
trap - EXIT
hdiutil detach "$MOUNT_DIR" >/dev/null

# ULMO = lzma compressed UDIF (modern, smaller). Fall back to UDZO if needed.
if ! hdiutil convert "$RW_DMG" -format ULMO -o "$FINAL_DMG" -ov >/dev/null 2>&1; then
  hdiutil convert "$RW_DMG" -format UDZO -imagekey zlib-level=9 -o "$FINAL_DMG" -ov >/dev/null
fi
rm -f "$RW_DMG"

# Sign the disk image itself (ad-hoc or Developer ID if set)
if command -v codesign >/dev/null 2>&1; then
  DMG_ID="${CODESIGN_IDENTITY:-}"
  if [[ -z "$DMG_ID" ]]; then
    DMG_ID="$(security find-identity -v -p codesigning 2>/dev/null \
      | awk -F'"' '/Developer ID Application/ { print $2; exit }')"
  fi
  if [[ -n "${DMG_ID:-}" ]]; then
    codesign --force --sign "$DMG_ID" "$FINAL_DMG" 2>/dev/null || true
  else
    codesign --force --sign - "$FINAL_DMG" 2>/dev/null || true
  fi
fi
xattr -cr "$FINAL_DMG" 2>/dev/null || true

echo "Built $FINAL_DMG"
echo "  open $FINAL_DMG"
ls -lh "$FINAL_DMG"
