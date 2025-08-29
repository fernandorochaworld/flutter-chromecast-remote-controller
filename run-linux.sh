#!/bin/bash

# Chromecast Remote Control - Linux Launcher
# This script makes it easy to run the Chromecast remote on Linux

set -e

echo "🎬 Chromecast Remote Control - Linux Launcher"
echo "=============================================="

# Check if Flutter is installed
if ! command -v flutter &> /dev/null; then
    echo "❌ Flutter is not installed or not in PATH"
    echo "Please install Flutter: https://docs.flutter.dev/get-started/install/linux"
    exit 1
fi

# Navigate to project directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" &> /dev/null && pwd)"
cd "$SCRIPT_DIR"

echo "📂 Project directory: $SCRIPT_DIR"

# Check if Linux device is available
echo "🔍 Checking available devices..."
if ! flutter devices | grep -q "Linux"; then
    echo "❌ Linux device not available"
    echo "Please ensure Flutter desktop support is enabled:"
    echo "  flutter config --enable-linux-desktop"
    exit 1
fi

echo "✅ Linux device found"

# Install dependencies if needed
if [ ! -d "build" ] || [ ! -f "pubspec.lock" ]; then
    echo "📦 Installing dependencies..."
    flutter pub get
fi

# Choose run mode
echo ""
echo "Select run mode:"
echo "1) Debug mode (hot reload enabled)"
echo "2) Release mode (optimized performance)"
echo "3) Profile mode (performance analysis)"
read -p "Enter choice (1-3) [default: 1]: " choice

case $choice in
    2)
        echo "🚀 Running in release mode..."
        flutter run -d linux --release
        ;;
    3)
        echo "📊 Running in profile mode..."
        flutter run -d linux --profile
        ;;
    *)
        echo "🔥 Running in debug mode (hot reload enabled)..."
        flutter run -d linux --debug
        ;;
esac
