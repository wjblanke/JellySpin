#!/bin/zsh
set -e
cd "$(dirname "$0")"
APP=Jellyspin.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O -swift-version 5 Sources/main.swift -o "$APP/Contents/MacOS/Jellyspin" -framework Cocoa -framework SpriteKit
cp Info.plist "$APP/Contents/"
codesign --force -s - "$APP" >/dev/null 2>&1 || true
echo "Built $APP"
