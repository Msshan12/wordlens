#!/bin/bash
# Builds WordLens.app in this folder.
set -e
cd "$(dirname "$0")"
APP=WordLens.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
SDK=""; [ -d /Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk ] && SDK="-sdk /Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk"
swiftc $SDK -O Sources/main.swift -o "$APP/Contents/MacOS/WordLens" -framework Cocoa -framework CoreServices
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>WordLens</string>
  <key>CFBundleIdentifier</key><string>local.wordlens</string>
  <key>CFBundleExecutable</key><string>WordLens</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSUIElement</key><true/>
  <key>LSMinimumSystemVersion</key><string>12.0</string>
</dict></plist>
PLIST
codesign --force --sign - "$APP"
echo "Built $(pwd)/$APP"
