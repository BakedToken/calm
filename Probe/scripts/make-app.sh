#!/usr/bin/env bash
# Builds CalmProbe.app. Usage: make-app.sh <version> <build> <output-folder>
# SIGN_IDENTITY names the signing certificate. Without one, the app is signed for local use only.
set -euo pipefail

[ $# -eq 3 ] || { echo "usage: make-app.sh <version> <build> <output-folder>" >&2; exit 2; }
version=$1
build=$2
mkdir -p "$3"
app="$(cd "$3" && pwd)/CalmProbe.app"
probe=$(cd "$(dirname "$0")/.." && pwd)

# One app for both Apple silicon and Intel.
options=(--package-path "$probe" -c release --arch arm64 --arch x86_64)
swift build "${options[@]}"
binaries=$(swift build "${options[@]}" --show-bin-path)

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binaries/CalmProbe" "$app/Contents/MacOS/CalmProbe"
cp "$probe/Info.plist" "$app/Contents/Info.plist"
plutil -replace CFBundleShortVersionString -string "$version" "$app/Contents/Info.plist"
plutil -replace CFBundleVersion -string "$build" "$app/Contents/Info.plist"
if [ -d "$probe/Extensions/Bramble" ]; then
  cp -R "$probe/Extensions/Bramble" "$app/Contents/Resources/Bramble"
fi

codesign --force --sign "${SIGN_IDENTITY:--}" "$app"
echo "Made $app"
