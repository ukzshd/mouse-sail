#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app=.build/MouseSail.app
mkdir -p "$app/Contents/"{MacOS,Resources}
export MACOSX_DEPLOYMENT_TARGET=27.0
clang -O2 -fobjc-arc -fmodules -c Sources/Bridge.m -o .build/Bridge.o
swiftc -target "$(uname -m)-apple-macosx27.0" -swift-version 5 -parse-as-library -O -import-objc-header Sources/Bridge.h \
    Sources/*.swift .build/Bridge.o -framework IOKit -o "$app/Contents/MacOS/MouseSail"
cp Sources/Info.plist "$app/Contents/"
cp -R Resources/. "$app/Contents/Resources/"
cp LICENSE NOTICE.md "$app/Contents/Resources/"
codesign --force --timestamp=none --sign "${MOUSESAIL_SIGN_IDENTITY:--}" "$app"
codesign --verify --strict "$app"
"$app/Contents/MacOS/MouseSail" --test
