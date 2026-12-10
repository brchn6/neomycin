#!/bin/bash
# Part of neomycin (dnamatrix), a fork of cmatrix.
# Copyright (C) 2026 Michael Sedbon
# Licensed under the GNU General Public License v3 or later; see COPYING.
# Build "DNA Matrix.saver" — the macOS screen saver build of dnamatrix.
#
#   ./build.sh            build into build/DNA Matrix.saver
#   ./build.sh install    build, then install it for the current user
#
# macOS runs one instance of the saver per connected display and handles
# idle start, the lock screen and quitting on input, so "fullscreen on every
# screen, automatically" is the system's job once this is installed.
set -euo pipefail
cd "$(dirname "$0")"

NAME="DNA Matrix"
BUNDLE="build/$NAME.saver"

echo "==> regenerating the motif table from dna_motifs.h"
python3 tools/gen_motifs.py

echo "==> compiling"
rm -rf "$BUNDLE"
mkdir -p "$BUNDLE/Contents/MacOS" "$BUNDLE/Contents/Resources"
cp Info.plist "$BUNDLE/Contents/Info.plist"

swiftc -O -swift-version 5 \
    -module-name DNAMatrix \
    -emit-library -Xlinker -bundle \
    -framework AppKit -framework ScreenSaver \
    -o "$BUNDLE/Contents/MacOS/DNAMatrix" \
    Sources/Motifs.swift Sources/RainEngine.swift \
    Sources/GridRenderer.swift Sources/DNAMatrixView.swift

# An ad-hoc signature is enough for a saver you build and run yourself;
# without it recent macOS may refuse to load the bundle.
codesign --force --sign - "$BUNDLE" || \
    echo "    (codesign failed; the saver may still load)"

echo "==> built $BUNDLE"

if [ "${1:-}" = "install" ]; then
    DEST="$HOME/Library/Screen Savers"
    mkdir -p "$DEST"
    rm -rf "$DEST/$NAME.saver"
    cp -R "$BUNDLE" "$DEST/"
    echo "==> installed to $DEST/$NAME.saver"
    echo "    Open System Settings > Screen Saver and choose \"DNA Matrix\"."
fi
