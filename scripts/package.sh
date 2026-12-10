#!/bin/bash
# Build Readback.app and zip it for a GitHub release: dist/Readback-Mac.zip
set -eu
root="$(cd "$(dirname "$0")/.." && pwd)"
rm -rf "$root/dist"; mkdir -p "$root/dist"
"$root/Source/build.sh" "$root/dist/Readback.app"
ditto -c -k --keepParent "$root/dist/Readback.app" "$root/dist/Readback-Mac.zip"
version=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$root/Source/Info.plist")
echo "Built Readback $version → dist/Readback-Mac.zip"
