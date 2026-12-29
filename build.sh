#!/bin/bash
# Build build/Vinterdal.app (ad hoc signed, for this Mac only).
set -euo pipefail
cd "$(dirname "$0")"
A=build/Vinterdal.app/Contents
rm -rf build/Vinterdal.app; mkdir -p "$A/MacOS" "$A/Resources"
python3 make_page.py "$A/Resources/page.html"; cp LICENSE LICENSE-vinterdal LICENSE-snowdrift "$A/Resources/"
cat > "$A/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.kpostaagasi.vinterdal-wallpaper</string>
<key>CFBundleName</key><string>Vinterdal</string><key>CFBundleExecutable</key><string>Vinterdal</string>
<key>CFBundlePackageType</key><string>APPL</string><key>CFBundleShortVersionString</key><string>1.0</string><key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string><key>LSUIElement</key><true/>
</dict></plist>
P
swiftc -O -swift-version 5 main.swift -o "$A/MacOS/Vinterdal"
codesign --force --sign - build/Vinterdal.app
