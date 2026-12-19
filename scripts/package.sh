#!/bin/bash
# Build and verify the exact app that will be downloaded.
set -euo pipefail
cd "$(dirname "$0")/.."
./build.sh
app=.build/MouseSail.app
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")
arch=$(lipo -archs "$app/Contents/MacOS/MouseSail")
archive="MouseSail-$version-$arch.zip"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
ditto -c -k --norsrc --noextattr --keepParent "$app" "$stage/$archive"
ditto -x -k "$stage/$archive" "$stage/verify"
codesign --verify --strict "$stage/verify/MouseSail.app"
"$stage/verify/MouseSail.app/Contents/MacOS/MouseSail" --test
mv "$stage/$archive" .build/
cd .build
shasum -a 256 "$archive" | tee "$archive.sha256"
