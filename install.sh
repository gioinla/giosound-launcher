#!/bin/zsh
# One-step install: builds the app, starts it, and makes it open at login.
set -e
cd "$(dirname "$0")"
if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "First you need Apple's free developer tools. A window will pop up — click Install, then run this again."
  xcode-select --install || true
  exit 1
fi
./build.sh
AGENT="$HOME/Library/LaunchAgents/com.giosound.launcher.plist"
mkdir -p "$HOME/Library/LaunchAgents"
cat > "$AGENT" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>com.giosound.launcher</string>
  <key>ProgramArguments</key><array><string>$HOME/Applications/Giosound Launcher.app/Contents/MacOS/GioLauncher</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><dict><key>SuccessfulExit</key><false/></dict>
  <key>ProcessType</key><string>Interactive</string>
</dict></plist>
PL
launchctl bootout "gui/$(id -u)/com.giosound.launcher" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$AGENT"
echo
echo "✅ Installed. Pinch with 4 or 5 fingers, or press Control+Option+L."
echo "   Want DeepSeek / Kimi / Qwen as Mac apps too?  Run:  ChatApps/build.sh"
