#!/usr/bin/env bash
set -euo pipefail

# Packages Cadence.app into a Sparkle-ready zip archive and generates/updates appcast.xml.
# Required env vars for signed Sparkle releases:
#   CADENCE_VERSION="1.0.1"
#   CADENCE_BUILD_NUMBER="2"
#   CADENCE_DOWNLOAD_BASE_URL="https://github.com/<user>/<repo>/releases/download/v1.0.1"
#   CADENCE_FEED_URL="https://<user>.github.io/<repo>/appcast.xml"
#   CADENCE_PUBLIC_ED_KEY="<eddsa-public-key>"
#   SPARKLE_PRIVATE_KEY_FILE (optional path to private key exported by Sparkle generate_keys)

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${CADENCE_VERSION:?Set CADENCE_VERSION (e.g. 1.0.1)}"
BUILD_NUMBER="${CADENCE_BUILD_NUMBER:-1}"
CHANNEL="${CADENCE_CHANNEL:-stable}"
DOWNLOAD_BASE_URL="${CADENCE_DOWNLOAD_BASE_URL:?Set CADENCE_DOWNLOAD_BASE_URL}"

"${ROOT_DIR}/scripts/build-app.sh" release

DIST_DIR="${ROOT_DIR}/dist"
ARCHIVE_NAME="Cadence-${VERSION}.zip"
ARCHIVE_PATH="${DIST_DIR}/${ARCHIVE_NAME}"

rm -f "$ARCHIVE_PATH"
echo "==> Archiving Cadence.app -> ${ARCHIVE_PATH}"
ditto -c -k --sequesterRsrc --keepParent "${DIST_DIR}/Cadence.app" "$ARCHIVE_PATH"

FILE_SIZE="$(stat -f%z "$ARCHIVE_PATH")"
PUB_DATE="$(LC_ALL=C date -u +"%a, %d %b %Y %H:%M:%S +0000")"
SIGNATURE=""

SIGN_TOOL="$(find "${ROOT_DIR}/.build" -path "*/Sparkle/bin/sign_update" 2>/dev/null | head -n 1 || true)"
if [[ -n "$SIGN_TOOL" && -x "$SIGN_TOOL" ]]; then
  if [[ -n "${SPARKLE_PRIVATE_KEY_FILE:-}" && -f "${SPARKLE_PRIVATE_KEY_FILE}" ]]; then
    SIGNATURE="$("$SIGN_TOOL" --ed-key-file "$SPARKLE_PRIVATE_KEY_FILE" -p "$ARCHIVE_PATH")"
  elif [[ -z "${CI:-}" ]]; then
    SIGNATURE="$("$SIGN_TOOL" -p "$ARCHIVE_PATH" 2>/dev/null || true)"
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
- Automatic update release
]]></description>
      <enclosure
        url="${DOWNLOAD_BASE_URL}/${ARCHIVE_NAME}"
        length="${FILE_SIZE}"
        type="application/octet-stream"${SIG_ATTR} />
    </item>
  </channel>
</rss>
EOF

echo "==> Created archive: ${ARCHIVE_PATH}"
echo "==> Generated appcast: ${APPCAST_PATH}"
