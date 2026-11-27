#!/usr/bin/env bash
# build-app.sh: build "Phone Down.app", a Mac app (window + menu bar icon) that uses the camera to catch you on your phone.
#
#   ./build-app.sh               # build, install to ~/Applications, open it
#   ./build-app.sh --no-install  # build only
#
# Needs Xcode's swiftc. Signs with the "Apple Development" cert in the keychain when there is one, so the
# camera permission survives rebuilds; otherwise ad hoc (macOS may ask for the camera again after each build).

set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
APP="$HERE/dist/Phone Down.app"
C="$APP/Contents"

command -v swiftc >/dev/null || { echo "Needs Xcode (swiftc)." >&2; exit 1; }

rm -rf "$APP"
mkdir -p "$C/MacOS" "$C/Resources"

echo "Compiling…"
swiftc -swift-version 5 -parse-as-library -O -target arm64-apple-macos14.0 \
  "$HERE"/Sources/*.swift -o "$C/MacOS/PhoneDown"

cp "$HERE/AppIcon.icns" "$C/Resources/AppIcon.icns"
cp "$HERE/assets/scandalous-wordmark.svg" "$C/Resources/wordmark.svg"

# Optional fonts: anything in fonts/ is bundled and registered for this app only (Sources/Style.swift).
# The app looks for Scanline Black + Medium (the Scandalous AI pixel face) and Rajdhani Medium, SemiBold and Bold,
# and falls back to the system faces for any that are missing.
mkdir -p "$C/Resources/Fonts"
find "$HERE/fonts" -maxdepth 1 \( -name '*.otf' -o -name '*.ttf' -o -name '*.woff2' \) -exec cp {} "$C/Resources/Fonts/" \; 2>/dev/null || true

cat > "$C/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Phone Down</string>
  <key>CFBundleDisplayName</key><string>Phone Down</string>
  <key>CFBundleIdentifier</key><string>design.danielwelsh.phonedown</string>
  <key>CFBundleExecutable</key><string>PhoneDown</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSCameraUsageDescription</key><string>Phone Down looks for your phone and where your head is pointing. Frames are read in memory and dropped; nothing is saved or sent.</string>
</dict>
</plist>
PLIST

IDENTITY="$(security find-identity -v -p codesigning | awk -F'"' '/Apple Development/ {print $2; exit}')"
if [ -n "$IDENTITY" ]; then
  echo "Signing with $IDENTITY…"
  codesign --force --sign "$IDENTITY" "$APP"
else
  echo "Signing (ad hoc)…"
  codesign --force --sign - "$APP"
fi

echo "Built $APP ($(du -sh "$APP" | cut -f1))"

if [ "${1:-}" != "--no-install" ]; then
  pkill -x PhoneDown 2>/dev/null && sleep 1 || true
  mkdir -p "$HOME/Applications"
  rm -rf "$HOME/Applications/Phone Down.app"
  cp -R "$APP" "$HOME/Applications/"
  echo "Installed ~/Applications/Phone Down.app"
  open "$HOME/Applications/Phone Down.app"
fi
