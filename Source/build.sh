#!/bin/bash
set -eu
cd "$(dirname "$0")"
bundle="${1:-$PWD/Readback.app}"
mkdir -p "$bundle/Contents/MacOS"
swiftc -swift-version 5 -O -parse-as-library -target arm64-apple-macos13.0 -module-cache-path "${TMPDIR:-/tmp}/readback-swift-cache" Keys.swift KeySetup.swift Engine.swift PDFMath.swift Stream.swift Reader.swift Shortcut.swift UI.swift Main.swift -o "$bundle/Contents/MacOS/Readback"
mkdir -p "$bundle/Contents/Resources"
cp Readback.icns "$bundle/Contents/Resources/"
cp Info.plist "$bundle/Contents/Info.plist"
codesign --force --sign - "$bundle"
