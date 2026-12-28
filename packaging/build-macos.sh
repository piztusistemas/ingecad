#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Marco Sumari Tellez and IngeCAD contributors.
#
# Build dist/IngeCAD.app, and a .dmg and a .zip of it, on macOS.
#
#     PYTHON=/path/to/python3.12 packaging/build-macos.sh
#
# Needs the Xcode command line tools, cargo, and a Python from python.org:
# Homebrew's only runs on the macOS it was built for, and so would the app.
# The .app is ad-hoc signed, not notarized.
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$ROOT"
export MACOSX_DEPLOYMENT_TARGET=${MACOSX_DEPLOYMENT_TARGET:-14.0}
PY=${PYTHON:-/Library/Frameworks/Python.framework/Versions/3.12/bin/python3.12}
VENV="$ROOT/build/venv-macos"

[ -x vendor/libredwg/bin/dwg2dxf ] || tools/libredwg-patches/build-vendor.sh
[ -f native/bin/libingecad_native.so ] || native/build.sh
if [ ! -x "$VENV/bin/pyinstaller" ]; then
    "$PY" -m venv "$VENV"
    # PySide6 6.12's bindings are built for macOS 26; numpy and pyproj set
    # the minimum at 14.
    "$VENV/bin/pip" install -q -r requirements.txt PySide6==6.11.2 pyinstaller
fi

echo "==> icon"
ICONSET="$ROOT/build/macos/IngeCAD.iconset"
rm -rf "$ICONSET"; mkdir -p "$ICONSET"
ICONS=resources/icons
for size in 16 32 128 256; do
    cp "$ICONS/ingecad_$size.png" "$ICONSET/icon_${size}x${size}.png"
done
cp "$ICONS/ingecad_32.png" "$ICONSET/icon_16x16@2x.png"
cp "$ICONS/ingecad_64.png" "$ICONSET/icon_32x32@2x.png"
cp "$ICONS/ingecad_256.png" "$ICONSET/icon_128x128@2x.png"
cp "$ICONS/ingecad_512.png" "$ICONSET/icon_256x256@2x.png"
cp "$ICONS/ingecad_512.png" "$ICONSET/icon_512x512.png"
iconutil -c icns "$ICONSET" -o "$ROOT/build/macos/IngeCAD.icns"

echo "==> freezing"
INGECAD_ROOT="$ROOT" "$VENV/bin/pyinstaller" --noconfirm \
    --workpath "$ROOT/build/pyinstaller" --distpath "$ROOT/dist" \
    packaging/ingecad.spec
APP="$ROOT/dist/IngeCAD.app"
"$VENV/bin/python" -m compileall -q --invalidation-mode checked-hash \
    -s "$APP/Contents/Resources" "$APP/Contents/Resources/plugins"

echo "==> signing (ad-hoc)"
codesign --force --deep --sign - "$APP"
codesign --verify --deep --strict "$APP"

echo "==> self-check"
"$APP/Contents/MacOS/ingecad" --check

VERSION=${VERSION:-$("$VENV/bin/python" -c "from core.version import __version__; print(__version__)")}
NAME="IngeCAD-$VERSION-macos-$(uname -m)"
STAGE="$ROOT/build/macos/dmg"
rm -rf "$STAGE" "dist/$NAME.dmg" "dist/$NAME.zip"; mkdir -p "$STAGE"
ditto "$APP" "$STAGE/IngeCAD.app"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname "IngeCAD $VERSION" -srcfolder "$STAGE" -ov -format UDZO "dist/$NAME.dmg" >/dev/null
ditto -c -k --keepParent "$APP" "dist/$NAME.zip"
(cd dist && for f in "$NAME.dmg" "$NAME.zip"; do shasum -a 256 "$f" > "$f.sha256"; done)
ls -lh dist/"$NAME".*
