#!/usr/bin/env bash
# Packages the Magisk module zip.
# usage: tools/package.sh <path to arm64 maxguardd binary> [suffix]
set -euo pipefail

BIN=${1:?usage: tools/package.sh <maxguardd binary> [suffix]}
SUFFIX=${2:-}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
VERSION=$(grep '^version=' "$ROOT/module/module.prop" | cut -d= -f2)
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT

cp -r "$ROOT/module/." "$STAGE/"
mkdir -p "$STAGE/bin"
cp "$BIN" "$STAGE/bin/maxguardd"
chmod 0755 "$STAGE/bin/maxguardd" "$STAGE/tools/"*.sh "$STAGE/"*.sh

# Magisk expects LF line endings in scripts and module.prop.
if grep -rlI $'\r' "$STAGE" --include='*.sh' --include='module.prop' --include='update-binary'; then
  echo "error: CRLF line endings found in the files above" >&2
  exit 1
fi

mkdir -p "$ROOT/dist"
OUT="$ROOT/dist/MaxGuard-${VERSION}${SUFFIX:+-$SUFFIX}.zip"
rm -f "$OUT"
(cd "$STAGE" && zip -qr9 "$OUT" .)
echo "$OUT"
