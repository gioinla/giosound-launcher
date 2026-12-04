#!/bin/zsh
# Builds "Giosound Launcher.app" into ~/Applications
set -e
mkdir -p "$HOME/Applications"
cd "$(dirname "$0")/Sources"
OUT="$HOME/Applications/Giosound Launcher.app"
mkdir -p build
clang -c -O2 -mmacosx-version-min=14.0 -arch arm64 multitouch.c -o build/multitouch.o
swiftc -swift-version 5 -O -target arm64-apple-macosx14.0 \
  -import-objc-header bridge.h \
  main.swift Groups.swift Keys.swift Player.swift Launcher.swift Art.swift Families.swift build/multitouch.o \
  -o build/GioLauncher
rm -rf "$OUT"
mkdir -p "$OUT/Contents/MacOS" "$OUT/Contents/Resources"
cp ../Resources/AppIcon.icns "$OUT/Contents/Resources/AppIcon.icns"
cp build/GioLauncher "$OUT/Contents/MacOS/GioLauncher"
cat > "$OUT/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleExecutable</key><string>GioLauncher</string>
  <key>CFBundleIdentifier</key><string>com.giosound.launcher</string>
  <key>CFBundleName</key><string>Giosound Launcher</string>
  <key>CFBundleDisplayName</key><string>Giosound Launcher</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.1</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSMicrophoneUsageDescription</key><string>Some synths and effects ask for audio input.</string>
</dict></plist>
EOF
codesign --force --sign - "$OUT"
echo "Built: $OUT"
