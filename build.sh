#!/bin/bash
# Builds DiskCatalog.app (universal: arm64 + x86_64) into dist/.
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="DiskCatalog"
BUNDLE_ID="app.diskcatalog"
VERSION="0.3.0"
APP="dist/$APP_NAME.app"

# The default "swiftbuild" engine fails to start under Command Line Tools
# ("Unknown error parsing property list"), so use the native one.
swift build -c release --arch arm64 --build-system native
swift build -c release --arch x86_64 --build-system native

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

lipo -create \
    ".build/arm64-apple-macosx/release/$APP_NAME" \
    ".build/x86_64-apple-macosx/release/$APP_NAME" \
    -output "$APP/Contents/MacOS/$APP_NAME"

cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Disk Catalog</string>
    <key>CFBundleDisplayName</key><string>Disk Catalog</string>
    <key>CFBundleExecutable</key><string>$APP_NAME</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSHumanReadableCopyright</key><string>by zelomac</string>
    <key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
EOF

codesign --force --sign - "$APP"
echo "Built $APP"
lipo -info "$APP/Contents/MacOS/$APP_NAME"
