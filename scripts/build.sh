#!/bin/sh
# Build "sudo-unlock.app" (universal, ad-hoc signed) into build/.
# Needs only Apple's Command Line Tools: xcode-select --install
set -eu
cd "$(dirname "$0")/.."
version=$(cat VERSION)
app=build/sudo-unlock.app
rm -rf build && mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" build/obj

for arch in arm64 x86_64; do
  swiftc -O -target "$arch-apple-macos14.0" -o "build/obj/sudo-unlock-$arch" Sources/main.swift
done
lipo -create build/obj/sudo-unlock-arm64 build/obj/sudo-unlock-x86_64 -output "$app/Contents/MacOS/sudo-unlock-menu"

install -m 755 bin/sudo-unlock bin/sudo-unlock-askpass bin/sudo-unlock-admin "$app/Contents/Resources/"
sed -i '' "s/^VERSION=.*/VERSION=$version/" "$app/Contents/Resources/sudo-unlock"
cp assets/AppIcon.icns "$app/Contents/Resources/"

cat > "$app/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>com.ailio.sudo-unlock</string>
  <key>CFBundleName</key><string>sudo-unlock</string>
  <key>CFBundleDisplayName</key><string>sudo-unlock</string>
  <key>CFBundleExecutable</key><string>sudo-unlock-menu</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$version</string>
  <key>CFBundleVersion</key><string>$version</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSAppleEventsUsageDescription</key><string>Opens Terminal to run the one-time setup.</string>
  <key>NSHumanReadableCopyright</key><string>© Ailio Technologies Inc. MIT License.</string>
</dict>
</plist>
EOF

codesign --force --deep --sign - "$app"
echo "built $app ($version)"
