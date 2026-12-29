#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Cadence"
BUNDLE_ID="${CADENCE_BUNDLE_ID:-com.devmj.cadence}"
VERSION="${CADENCE_VERSION:-0.0.1}"
BUILD_NUMBER="${CADENCE_BUILD_NUMBER:-1}"
FEED_URL="${CADENCE_FEED_URL:-https://github.com/Dev-MJ/Cadence/releases/latest/download/appcast.xml}"
PUBLIC_ED_KEY="${CADENCE_PUBLIC_ED_KEY:-PkMi/gfBCqqq6HQBwAA42oJRpfgisqISFb7AGxG4nhQ=}"
CONFIG="${1:-release}"

echo "==> Building ${APP_NAME} (${CONFIG})..."
cd "$ROOT_DIR"
swift build -c "$CONFIG" --product "$APP_NAME"

BIN_DIR="$(swift build -c "$CONFIG" --show-bin-path)"
EXECUTABLE="${BIN_DIR}/${APP_NAME}"
DIST_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${DIST_DIR}/${APP_NAME}.app"

rm -rf "$APP_BUNDLE"
mkdir -p "${APP_BUNDLE}/Contents/MacOS" "${APP_BUNDLE}/Contents/Frameworks" "${APP_BUNDLE}/Contents/Resources"

cp "$EXECUTABLE" "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"

# Copy AppIcon.icns if present
if [[ -f "${ROOT_DIR}/Assets/AppIcon.icns" ]]; then
  echo "==> Embedding Assets/AppIcon.icns"
  cp "${ROOT_DIR}/Assets/AppIcon.icns" "${APP_BUNDLE}/Contents/Resources/AppIcon.icns"
fi

# Embed Sparkle.framework if present in SwiftPM build output
SPARKLE_FW="$(find "${ROOT_DIR}/.build" -name "Sparkle.framework" -type d 2>/dev/null | head -n 1 || true)"
if [[ -n "$SPARKLE_FW" && -d "$SPARKLE_FW" ]]; then
  echo "==> Embedding Sparkle.framework from ${SPARKLE_FW}"
  cp -R "$SPARKLE_FW" "${APP_BUNDLE}/Contents/Frameworks/"
  install_name_tool -add_rpath "@executable_path/../Frameworks" "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}" 2>/dev/null || true
fi

cat > "${APP_BUNDLE}/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSMinimumSystemVersion</key>
    <string>15.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>SUFeedURL</key>
    <string>${FEED_URL}</string>
    <key>SUPublicEDKey</key>
    <string>${PUBLIC_ED_KEY}</string>
    <key>SUEnableAutomaticChecks</key>
    <true/>
    <key>SUAutomaticallyUpdate</key>
    <true/>
</dict>
</plist>
EOF

SIGN_IDENTITY="${CADENCE_CODESIGN_IDENTITY:--}"
echo "==> Signing ${APP_BUNDLE} with identity '${SIGN_IDENTITY}'..."
SIGN_FLAGS=(--force)
if [[ "$SIGN_IDENTITY" != "-" ]]; then
  SIGN_FLAGS+=(--options runtime --timestamp)
fi

SPARKLE_DIR="${APP_BUNDLE}/Contents/Frameworks/Sparkle.framework"
if [[ -d "$SPARKLE_DIR" ]]; then
  SPARKLE_VER="${SPARKLE_DIR}/Versions/B"
  for nested in \
    "${SPARKLE_VER}/XPCServices/Installer.xpc" \
    "${SPARKLE_VER}/XPCServices/Downloader.xpc" \
    "${SPARKLE_VER}/Autoupdate" \
    "${SPARKLE_VER}/Updater.app"; do
    if [[ -e "$nested" ]]; then
      codesign "${SIGN_FLAGS[@]}" --sign "$SIGN_IDENTITY" "$nested"
    fi
  done
  codesign "${SIGN_FLAGS[@]}" --sign "$SIGN_IDENTITY" "$SPARKLE_DIR"
fi
codesign "${SIGN_FLAGS[@]}" --sign "$SIGN_IDENTITY" "${APP_BUNDLE}"
codesign --verify --deep --strict --verbose=2 "${APP_BUNDLE}"

echo "==> Built: ${APP_BUNDLE}"
echo "    Run with: open \"${APP_BUNDLE}\""
