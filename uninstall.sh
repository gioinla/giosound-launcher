#!/bin/zsh
launchctl bootout "gui/$(id -u)/com.giosound.launcher" 2>/dev/null || true
rm -f "$HOME/Library/LaunchAgents/com.giosound.launcher.plist"
rm -rf "$HOME/Applications/Giosound Launcher.app"
echo "Removed. (Your settings stay in ~/Library/Application Support/GioLauncher — delete that folder too if you want.)"
