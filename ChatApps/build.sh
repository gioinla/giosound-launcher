#!/bin/zsh
# Builds DeepSeek / Kimi / Qwen as real Mac apps in ~/Applications
set -e
cd "$(dirname "$0")"; mkdir -p "$HOME/Applications"
swiftc -O -swift-version 5 -target arm64-apple-macosx14.0 WebApp.swift -o WebApp.bin
swiftc -O -swift-version 5 -target arm64-apple-macosx14.0 Icon.swift -o Icon.bin
make_app() { # name url id color letter
  local app="$HOME/Applications/$1.app"
  rm -rf "$app"; mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
  cp WebApp.bin "$app/Contents/MacOS/$1"
  ./Icon.bin /tmp/gio_icon_$3.png "$4" "$5"
  local set=/tmp/gio_$3.iconset; rm -rf $set; mkdir $set
  for s in 16 32 128 256 512; do
    sips -z $s $s /tmp/gio_icon_$3.png --out $set/icon_${s}x${s}.png >/dev/null
    sips -z $((s*2)) $((s*2)) /tmp/gio_icon_$3.png --out $set/icon_${s}x${s}@2x.png >/dev/null
  done
  iconutil -c icns $set -o "$app/Contents/Resources/AppIcon.icns"
  cat > "$app/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>$1</string>
<key>CFBundleDisplayName</key><string>$1</string>
<key>CFBundleExecutable</key><string>$1</string>
<key>CFBundleIdentifier</key><string>com.giosound.web.$3</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSMicrophoneUsageDescription</key><string>For voice input in the chat.</string>
<key>NSCameraUsageDescription</key><string>For photo input in the chat.</string>
<key>GioURL</key><string>$2</string>
</dict></plist>
PL
  codesign --force -s - "$app" >/dev/null 2>&1
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
  echo "built $app"
}
make_app "DeepSeek" "https://chat.deepseek.com" deepseek 4D6BFE D
make_app "Kimi"     "https://www.kimi.com"      kimi     1A1A1A K
make_app "Qwen"     "https://chat.qwen.ai"      qwen     615CED Q
