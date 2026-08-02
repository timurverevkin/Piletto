#!/usr/bin/env bash
# Sign .app like Melingo: Hardened Runtime + entitlements.
# Prefers Developer ID if available (or CODESIGN_IDENTITY), else ad-hoc.
# Usage: sign-app.sh /path/to/Piletto.app
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_PATH="${1:-}"
ENTITLEMENTS="$ROOT/Resources/Piletto.entitlements"

if [[ -z "$APP_PATH" || ! -d "$APP_PATH" ]]; then
  echo "usage: $0 /path/to/App.app" >&2
  exit 1
fi

if ! command -v codesign >/dev/null 2>&1; then
  echo "warning: codesign not found — skipping signature" >&2
  exit 0
fi

pick_identity() {
  if [[ -n "${CODESIGN_IDENTITY:-}" ]]; then
    echo "$CODESIGN_IDENTITY"
    return
  fi
  # Prefer Developer ID Application (distributable); fall back to Apple Development.
  local id
  id="$(security find-identity -v -p codesigning 2>/dev/null \
    | awk -F'"' '/Developer ID Application/ { print $2; exit }')"
  if [[ -n "${id:-}" ]]; then
    echo "$id"
    return
  fi
  id="$(security find-identity -v -p codesigning 2>/dev/null \
    | awk -F'"' '/Apple Development|Mac Developer/ { print $2; exit }')"
  if [[ -n "${id:-}" ]]; then
    echo "$id"
    return
  fi
  echo "-"
}

IDENTITY="$(pick_identity)"
SIGN_ARGS=(--force --deep --options runtime --timestamp)
if [[ -f "$ENTITLEMENTS" ]]; then
  SIGN_ARGS+=(--entitlements "$ENTITLEMENTS")
fi

# Finder custom icons / resource forks break hardened-runtime codesign
xattr -cr "$APP_PATH" 2>/dev/null || true
# Apple's recommended cleanup before signing
if command -v dot_clean >/dev/null 2>&1; then
  dot_clean -m "$APP_PATH" 2>/dev/null || true
fi

if [[ "$IDENTITY" == "-" ]]; then
  echo "-> Signing (ad-hoc + Hardened Runtime, Melingo-style)…"
  # Ad-hoc: no timestamp server
  codesign --force --deep --options runtime \
    ${ENTITLEMENTS:+--entitlements "$ENTITLEMENTS"} \
    --sign - \
    "$APP_PATH"
else
  echo "-> Signing with identity: $IDENTITY"
  codesign "${SIGN_ARGS[@]}" --sign "$IDENTITY" "$APP_PATH"
fi

codesign --verify --deep --strict --verbose=2 "$APP_PATH" 2>&1 | sed 's/^/   /'
echo "-> Signed: $APP_PATH"
