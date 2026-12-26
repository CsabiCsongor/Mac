#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
APP_NAME="Snipping Tool"
BUNDLE_ID="com.csabicsongor.mac.snippingtool"
DIST_DIR="$PROJECT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
ICON_SRC="$PROJECT_DIR/Resources/AppIcon.icns"

INSTALL_TO_APPS=false
if [[ "${1:-}" == "--install" ]]; then
    INSTALL_TO_APPS=true
fi

echo "Building SnippingToolApp (release)..."
cd "$PROJECT_DIR"
swift build -c release

BIN_PATH="$(swift build -c release --show-bin-path)/SnippingToolApp"

echo "Packaging $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/SnippingToolApp"
chmod +x "$APP_BUNDLE/Contents/MacOS/SnippingToolApp"

if [[ -f "$ICON_SRC" ]]; then
    cp "$ICON_SRC" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
fi

cat > "$APP_BUNDLE/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>$APP_NAME</string>
    <key>CFBundleExecutable</key>
    <string>SnippingToolApp</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>$BUNDLE_ID</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>15.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSScreenCaptureUsageDescription</key>
    <string>Snipping Tool captures your screen in memory so you can annotate, copy, or manually save snips.</string>
</dict>
</plist>
EOF

# Ad-hoc sign so macOS LaunchServices & Gatekeeper treat the bundle cleanly
codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true

echo "Done! App bundle created at: $APP_BUNDLE"

if [[ "$INSTALL_TO_APPS" == true ]]; then
    DEST="/Applications/$APP_NAME.app"
    echo "Installing to $DEST..."
    rm -rf "$DEST"
    cp -R "$APP_BUNDLE" "$DEST"
    rm -rf "$APP_BUNDLE"
    touch "$DEST"
    /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$DEST" >/dev/null 2>&1 || true
    echo "Installed! '$APP_NAME' is now available in Applications and Spotlight."
else
    echo "Launch with: open \"$APP_BUNDLE\""
    echo "Or install into /Applications with: ./scripts/build-app.sh --install"
fi
