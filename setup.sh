#!/usr/bin/env bash
# Appium + Mobile-MCP setup for Kloud eSIM Android app testing.
# Target: Windows laptop (incl. ARM64/Snapdragon) via Git Bash, driving a real
# Android device over USB. See README.md for why this skips the emulator.
#
# Usage: ./setup.sh
# Safe to re-run — each step checks before installing.

set -euo pipefail

SDK_ROOT="${LOCALAPPDATA}/Android/Sdk"
JDK_ID="Microsoft.OpenJDK.17"
PKG="com.kloudstack.esim.android"

log() { printf '\n==> %s\n' "$1"; }

# 1. JDK 17
log "Checking JDK 17"
JAVA_HOME_DIR=$(find "/c/Program Files/Microsoft" -maxdepth 1 -type d -iname 'jdk-17*' 2>/dev/null | head -n1 || true)
if [ -z "$JAVA_HOME_DIR" ]; then
  log "Installing JDK 17 via winget"
  winget install --id "$JDK_ID" -e --accept-package-agreements --accept-source-agreements
  JAVA_HOME_DIR=$(find "/c/Program Files/Microsoft" -maxdepth 1 -type d -iname 'jdk-17*' | head -n1)
else
  log "JDK 17 already installed: $JAVA_HOME_DIR"
fi
export JAVA_HOME="$JAVA_HOME_DIR"
export PATH="$JAVA_HOME/bin:$PATH"
java -version

# 2. Android SDK cmdline-tools + platform-tools
log "Checking Android SDK cmdline-tools"
mkdir -p "$SDK_ROOT"
if [ ! -f "$SDK_ROOT/cmdline-tools/latest/bin/sdkmanager.bat" ]; then
  log "Downloading Android SDK cmdline-tools"
  TMP_ZIP="$(mktemp -u).zip"
  curl -L -o "$TMP_ZIP" "https://dl.google.com/android/repository/commandlinetools-win-13114758_latest.zip"
  TMP_EXTRACT=$(mktemp -d)
  unzip -q "$TMP_ZIP" -d "$TMP_EXTRACT"
  mkdir -p "$SDK_ROOT/cmdline-tools"
  rm -rf "$SDK_ROOT/cmdline-tools/latest"
  mv "$TMP_EXTRACT/cmdline-tools" "$SDK_ROOT/cmdline-tools/latest"
  rm -f "$TMP_ZIP"
else
  log "cmdline-tools already present"
fi

export ANDROID_HOME="$SDK_ROOT"
export ANDROID_SDK_ROOT="$SDK_ROOT"
export PATH="$SDK_ROOT/platform-tools:$PATH"

SDKMANAGER="$SDK_ROOT/cmdline-tools/latest/bin/sdkmanager.bat"

log "Pre-accepting SDK license"
mkdir -p "$SDK_ROOT/licenses"
echo "24333f8a63b6825ea9c5514f83c2829b004d1fee" > "$SDK_ROOT/licenses/android-sdk-license"
echo "84831b9409646a918e30573bab4c9c91346d8abd" > "$SDK_ROOT/licenses/android-sdk-preview-license"

if [ ! -f "$SDK_ROOT/platform-tools/adb.exe" ]; then
  log "Installing platform-tools"
  yes | "$SDKMANAGER" "platform-tools" "platforms;android-34" --sdk_root="$SDK_ROOT"
else
  log "platform-tools already installed"
fi

adb version

# NOTE: the Android Emulator package is not published for Windows-on-ARM64
# hosts (checked stable + canary channels — it simply doesn't list). This
# script intentionally does NOT attempt to install it. Use a real device
# over USB instead — see README.md "Enable Developer Options" section.

# 3. Appium + uiautomator2 driver
log "Checking Appium"
if ! command -v appium >/dev/null 2>&1; then
  log "Installing Appium"
  npm install -g appium
else
  log "Appium already installed: $(appium --version 2>/dev/null || echo unknown)"
fi

if ! appium driver list --installed 2>/dev/null | grep -q uiautomator2; then
  log "Installing uiautomator2 driver"
  appium driver install uiautomator2
else
  log "uiautomator2 driver already installed"
fi

# 4. Verify connected device
log "Checking for connected Android device"
adb devices -l
DEVICE_STATE=$(adb devices | awk 'NR==2{print $2}')
if [ "$DEVICE_STATE" = "device" ]; then
  log "Device authorized. Checking for Kloud eSIM app..."
  if adb shell pm list packages | grep -q "$PKG"; then
    echo "$PKG is installed."
  else
    echo "WARNING: $PKG not found on device. Install it from the Play Store."
  fi
elif [ "$DEVICE_STATE" = "unauthorized" ]; then
  echo "WARNING: device is unauthorized. Check the phone screen for the"
  echo "'Allow USB debugging?' prompt and tap Allow, then re-run this script."
else
  echo "WARNING: no device detected. Plug in your Android phone with USB"
  echo "debugging enabled (see README.md for Samsung-specific steps)."
fi

# 5. Register Mobile-MCP with Claude Code
log "Registering Mobile-MCP as a user-scoped MCP server"
if command -v claude >/dev/null 2>&1; then
  if ! claude mcp list 2>/dev/null | grep -q '^mobile-mcp'; then
    claude mcp add mobile-mcp -s user -- npx -y @mobilenext/mobile-mcp@latest
    echo "Registered. Restart Claude Code for the new MCP server to load."
  else
    echo "mobile-mcp already registered."
  fi
else
  echo "WARNING: claude CLI not found in PATH — skipping Mobile-MCP registration."
  echo "Run manually: claude mcp add mobile-mcp -s user -- npx -y @mobilenext/mobile-mcp@latest"
fi

log "Done."
