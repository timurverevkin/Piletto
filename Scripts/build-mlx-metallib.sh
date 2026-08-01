#!/usr/bin/env bash
# Compile MLX Metal shaders into default.metallib / mlx.metallib for bundling.
# SwiftPM does not package .metal from the Cmlx C++ target, so we do it here.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CMLX="$ROOT/.build/checkouts/mlx-swift/Source/Cmlx"
METAL_SRC="$CMLX/mlx-generated/metal"
OUT_DIR="${1:-$ROOT/.build/mlx-metal}"
CACHE="$OUT_DIR/.cache"

if [[ ! -d "$METAL_SRC" ]]; then
  echo "error: MLX sources not found at $METAL_SRC" >&2
  echo "  Run a Swift build first so packages are checked out." >&2
  exit 1
fi

if ! xcrun -sdk macosx --find metal >/dev/null 2>&1; then
  echo "error: Metal Toolchain is not installed." >&2
  echo "  xcodebuild -downloadComponent MetalToolchain" >&2
  exit 1
fi

mkdir -p "$CACHE/air" "$OUT_DIR"
INCLUDE_FLAGS=(
  -I"$METAL_SRC"
  -I"$CMLX/mlx/mlx/backend/metal"
)

shopt -s nullglob
airs=()
for f in "$METAL_SRC"/*.metal; do
  base="$(basename "$f" .metal)"
  air="$CACHE/air/$base.air"
  if [[ ! -f "$air" || "$f" -nt "$air" ]]; then
    echo "  metal $base"
    xcrun -sdk macosx metal "${INCLUDE_FLAGS[@]}" -c "$f" -o "$air"
  fi
  airs+=("$air")
done
shopt -u nullglob

if [[ ${#airs[@]} -eq 0 ]]; then
  echo "error: no .metal sources in $METAL_SRC" >&2
  exit 1
fi

METALLIB="$OUT_DIR/default.metallib"
NEED_LINK=0
if [[ ! -f "$METALLIB" ]]; then
  NEED_LINK=1
else
  for air in "${airs[@]}"; do
    if [[ "$air" -nt "$METALLIB" ]]; then
      NEED_LINK=1
      break
    fi
  done
fi

if [[ "$NEED_LINK" -eq 1 ]]; then
  echo "  metallib default.metallib"
  xcrun -sdk macosx metallib "${airs[@]}" -o "$METALLIB"
fi

cp "$METALLIB" "$OUT_DIR/mlx.metallib"
echo "Built $METALLIB ($(du -h "$METALLIB" | awk '{print $1}'))"
