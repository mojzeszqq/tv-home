#!/usr/bin/env bash
# One-time setup on macOS or Linux: Python ADB client, JDK 17+ and the Android SDK pieces the launcher build needs.
set -euo pipefail
cd "$(dirname "$0")"

python3 -m venv tools/venv || {
  echo "python3 -m venv failed. On Debian/Ubuntu: sudo apt install python3-venv"; exit 1; }
tools/venv/bin/pip install -q --no-cache-dir -r tools/requirements.txt
echo "✓ Python ADB client in tools/venv"

if [ "${1:-}" = "--no-launcher" ]; then exit 0; fi

if [ "$(uname)" = Darwin ]; then
  command -v brew >/dev/null || { echo "Install Homebrew first: https://brew.sh"; exit 1; }
  brew list openjdk@17 >/dev/null 2>&1 || brew install openjdk@17
  brew list --cask android-commandlinetools >/dev/null 2>&1 || brew install --cask android-commandlinetools
  SDK=/opt/homebrew/share/android-commandlinetools
  export JAVA_HOME=/opt/homebrew/opt/openjdk@17
  SDKMANAGER=sdkmanager
else
  # Linux: needs a JDK 17+ (javac, keytool), zip, unzip and curl from your package manager.
  missing=()
  javac -version >/dev/null 2>&1 || missing+=(jdk)
  for c in zip unzip curl; do command -v "$c" >/dev/null || missing+=("$c"); done
  if [ ${#missing[@]} -gt 0 ]; then
    echo "Missing: ${missing[*]}. Install them first, for example:"
    echo "  Debian/Ubuntu: sudo apt install openjdk-17-jdk-headless zip unzip curl"
    echo "  Fedora:        sudo dnf install java-17-openjdk-devel zip unzip curl"
    echo "  Arch:          sudo pacman -S jdk17-openjdk zip unzip curl"
    exit 1
  fi
  jv=$(javac -version 2>&1 | grep -oE '[0-9]+' | head -1)
  [ "$jv" -ge 17 ] || { echo "javac $jv found; the Android SDK tools need JDK 17 or newer."; exit 1; }
  SDK="${ANDROID_HOME:-$HOME/Android/Sdk}"
  SDKMANAGER="$SDK/cmdline-tools/latest/bin/sdkmanager"
  if [ ! -x "$SDKMANAGER" ]; then
    echo "Downloading Android command-line tools into $SDK …"
    tmp=$(mktemp -d)
    curl -fsSL -o "$tmp/clt.zip" https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip
    unzip -q "$tmp/clt.zip" -d "$tmp"
    mkdir -p "$SDK/cmdline-tools"
    rm -rf "$SDK/cmdline-tools/latest"
    mv "$tmp/cmdline-tools" "$SDK/cmdline-tools/latest"
    rm -rf "$tmp"
  fi
fi

# Installing the SDK packages means accepting Google's Android SDK licence.
{ yes || true; } | "$SDKMANAGER" --sdk_root="$SDK" "platforms;android-34" "build-tools;35.0.0" >/dev/null
echo "✓ JDK + Android SDK (platform 34, build-tools 35.0.0) in $SDK"
