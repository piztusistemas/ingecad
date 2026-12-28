#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Marco Sumari Tellez and IngeCAD contributors.
#
# Build native/bin/libingecad_native.so (ingecad_native.dll on Windows).
# Needs cargo and nothing else: no crate is downloaded. IngeCAD runs without
# the library too, slower (core/native.py).
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$PWD/target}"
if [ "$(uname -s)" = Darwin ]; then
    # Python's symbols come from the program that loads the library
    export RUSTFLAGS="${RUSTFLAGS:-} -C link-arg=-undefined -C link-arg=dynamic_lookup"
fi
cargo build --release --offline --locked
mkdir -p bin
for lib in libingecad_native.so ingecad_native.dll; do
    if [ -f "$CARGO_TARGET_DIR/release/$lib" ]; then
        # a new file, never over one a running IngeCAD has loaded
        rm -f "bin/$lib"
        cp "$CARGO_TARGET_DIR/release/$lib" "bin/$lib"
        ls -l "bin/$lib"
    fi
done
# macOS: the same name as on Linux, the one core/native.py looks for
if [ -f "$CARGO_TARGET_DIR/release/libingecad_native.dylib" ]; then
    rm -f bin/libingecad_native.so
    cp "$CARGO_TARGET_DIR/release/libingecad_native.dylib" bin/libingecad_native.so
    ls -l bin/libingecad_native.so
fi
