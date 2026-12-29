#!/usr/bin/env bash
set -euo pipefail

# Packages Cadence.app into a Sparkle-ready zip archive (with optional Apple Notarization)
# and generates a signed appcast.xml.
#
# Key env vars:
#   CADENCE_VERSION="0.0.1"
#   CADENCE_BUILD_NUMBER="1"
#   CADENCE_DOWNLOAD_BASE_URL="https://github.com/Dev-MJ/Cadence/releases/download/v0.0.1"
#   CADENCE_CODESIGN_IDENTITY="Developer ID Application: MJ Lee (FLST22XCJ3)"
#   CADENCE_NOTARY_USE_ASC=1           (uses `asc notarization submit`)
#   CADENCE_NOTARY_PROFILE="..."       (alternative: `xcrun notarytool --keychain-profile`)
#   CADENCE_SPARKLE_ACCOUNT="com.devmj.cadence"
#   SPARKLE_PRIVATE_KEY_FILE           (optional private key file for CI)

export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${CADENCE_VERSION:?Set CADENCE_VERSION (e.g. 0.0.1)}"
BUILD_NUMBER="${CADENCE_BUILD_NUMBER:-1}"
CHANNEL="${CADENCE_CHANNEL:-stable}"
DOWNLOAD_BASE_URL="${CADENCE_DOWNLOAD_BASE_URL:?Set CADENCE_DOWNLOAD_BASE_URL}"
SPARKLE_ACCOUNT="${CADENCE_SPARKLE_ACCOUNT:-com.devmj.cadence}"

"${ROOT_DIR}/scripts/build-app.sh" release

DIST_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${DIST_DIR}/Cadence.app"
ARCHIVE_NAME="Cadence-${VERSION}.zip"
ARCHIVE_PATH="${DIST_DIR}/${ARCHIVE_NAME}"

rm -f "$ARCHIVE_PATH"
echo "==> Archiving Cadence.app -> ${ARCHIVE_PATH}"
ditto -c -k --norsrc --keepParent "${APP_BUNDLE}" "$ARCHIVE_PATH"

NOTARIZED=0
if [[ "${CADENCE_NOTARY_USE_ASC:-0}" == "1" ]]; then
  echo "==> Submitting ${ARCHIVE_PATH} for Apple Notarization via asc..."
  NOTARY_JSON="${DIST_DIR}/notarization_result.json"
  asc notarization submit --file "$ARCHIVE_PATH" --wait --output json > "$NOTARY_JSON"
  cat "$NOTARY_JSON"
  NOTARIZED=1
elif [[ -n "${CADENCE_NOTARY_PROFILE:-}" ]]; then
  echo "==> Submitting ${ARCHIVE_PATH} for Apple Notarization via notarytool (profile: ${CADENCE_NOTARY_PROFILE})..."
  xcrun notarytool submit "$ARCHIVE_PATH" --keychain-profile "${CADENCE_NOTARY_PROFILE}" --wait
  NOTARIZED=1
fi

if [[ "$NOTARIZED" == "1" ]]; then
  echo "==> Stapling notarization ticket to ${APP_BUNDLE}..."
  xcrun stapler staple "${APP_BUNDLE}"
  echo "==> Re-archiving stapled Cadence.app -> ${ARCHIVE_PATH}"
  rm -f "$ARCHIVE_PATH"
  ditto -c -k --norsrc --keepParent "${APP_BUNDLE}" "$ARCHIVE_PATH"

  echo "==> Validating extracted archive (codesign + stapler + syspolicy_check)..."
  VERIFY_DIR="$(mktemp -d)"
  trap 'rm -rf "$VERIFY_DIR"' EXIT
  ditto -x -k "$ARCHIVE_PATH" "$VERIFY_DIR"
  codesign --verify --deep --strict "$VERIFY_DIR/Cadence.app"
  xcrun stapler validate "$VERIFY_DIR/Cadence.app"
  syspolicy_check distribution "$VERIFY_DIR/Cadence.app"
fi

FILE_SIZE="$(stat -f%z "$ARCHIVE_PATH")"
PUB_DATE="$(LC_ALL=C date -u +"%a, %d %b %Y %H:%M:%S +0000")"
SIGNATURE=""

SIGN_TOOL="$(find "${ROOT_DIR}/.build" -path "*/Sparkle/bin/sign_update" 2>/dev/null | head -n 1 || true)"
if [[ -n "$SIGN_TOOL" && -x "$SIGN_TOOL" ]]; then
  if [[ -n "${SPARKLE_PRIVATE_KEY_FILE:-}" && -f "${SPARKLE_PRIVATE_KEY_FILE}" ]]; then
    SIGNATURE="$("$SIGN_TOOL" --ed-key-file "$SPARKLE_PRIVATE_KEY_FILE" -p "$ARCHIVE_PATH")"
  elif [[ -z "${CI:-}" ]]; then
    SIGNATURE="$("$SIGN_TOOL" --account "$SPARKLE_ACCOUNT" -p "$ARCHIVE_PATH" 2>/dev/null || true)"
  fi
fi

CHANNEL_TAG=""
if [[ "$CHANNEL" == "beta" ]]; then
  CHANNEL_TAG="      <sparkle:channel>beta</sparkle:channel>"
fi

SIG_ATTR=""
if [[ -n "$SIGNATURE" ]]; then
  SIG_ATTR="
        sparkle:edSignature=\"${SIGNATURE}\""
fi

APPCAST_PATH="${DIST_DIR}/appcast.xml"
cat > "$APPCAST_PATH" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" xmlns:dc="http://purl.org/dc/elements/1.1/">
  <channel>
    <title>Cadence Updates</title>
    <language>en</language>
    <item>
      <title>Cadence ${VERSION}</title>
      <pubDate>${PUB_DATE}</pubDate>
      <sparkle:version>${BUILD_NUMBER}</sparkle:version>
      <sparkle:shortVersionString>${VERSION}</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>15.0</sparkle:minimumSystemVersion>
${CHANNEL_TAG}
      <description sparkle:format="markdown"><![CDATA[
### Cadence ${VERSION}
- Signed & Apple notarized release
]]></description>
      <enclosure
        url="${DOWNLOAD_BASE_URL}/${ARCHIVE_NAME}"
        length="${FILE_SIZE}"
        type="application/octet-stream"${SIG_ATTR} />
    </item>
  </channel>
</rss>
EOF

echo "==> Created archive: ${ARCHIVE_PATH} (${FILE_SIZE} bytes)"
echo "==> Generated appcast: ${APPCAST_PATH}"
if [[ -n "$SIGNATURE" ]]; then
  echo "==> Sparkle EdDSA signature embedded."
fi
