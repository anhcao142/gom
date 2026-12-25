#!/bin/bash
set -euo pipefail

version=0.1.0

cd "$(dirname "$0")/.."

swift build -c release
binaries=$(swift build -c release --show-bin-path)
app=build/Gom.app

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binaries/Gom" "$app/Contents/MacOS/Gom"
cp assets/Gom.icns "$app/Contents/Resources/"

cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>Gom</string>
    <key>CFBundleIconFile</key>
    <string>Gom</string>
    <key>CFBundleIdentifier</key>
    <string>io.github.anhcao142.gom</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Gom</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$version</string>
    <key>CFBundleVersion</key>
    <string>$version</string>
    <key>LSMinimumSystemVersion</key>
    <string>26.0</string>
    <key>LSUIElement</key>
    <true/>
</dict>
</plist>
PLIST

certificate=${GOM_CERTIFICATE:-}
if [[ -n "$certificate" ]]; then
    codesign --force --sign "$certificate" "$app"
    echo "Built $app"
else
    codesign --force --sign - "$app"
    echo "Built $app, signed ad hoc. macOS will ask for clipboard access again after each build."
fi
