#!/usr/bin/env bash
# Integrate the sViewer chart plugin into the Superset tree this sViewer is
# vendored in (git submodule at <superset-core>/vendor/sviewer)
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"   # <superset-core>/vendor/sviewer/ext/superset
SC="$(cd "$HERE/../../../.." && pwd)"   # <superset-core>
PL="$SC/superset-frontend/plugins/plugin-chart-sviewer"

if [ ! -f "$SC/superset-frontend/package.json" ]; then
  echo "No Superset tree at $SC (superset-frontend/package.json not found)." >&2
  echo "This script must be run from the submodule <superset-core>/vendor/sviewer." >&2
  exit 1
fi

mkdir -p "$PL"
rm -rf "$PL/src"
cp -r "$HERE/src" "$PL/src"
cp "$HERE/superset-package.json" "$PL/package.json"

if ! grep -q 'superset-plugin-chart-sviewer' "$SC/superset-frontend/package.json"; then
  git -C "$SC" apply "$HERE/dev/superset-core.patch"
fi

(cd "$SC/superset-frontend" && npx npm@10 install --package-lock-only)
