#!/bin/zsh
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT_DIR/build/Network Speed.app"
DIST_DIR="$ROOT_DIR/dist"
PACKAGE_FORMAT="${PACKAGE_FORMAT:-all}"

case "$PACKAGE_FORMAT" in
    all|zip|dmg) ;;
    *) echo "不支持的打包格式：$PACKAGE_FORMAT" >&2; exit 2 ;;
esac

if [[ "${SKIP_BUILD:-0}" != "1" ]]; then
    "$ROOT_DIR/App/build.sh"
fi
if [[ ! -x "$APP_DIR/Contents/MacOS/NetworkSpeedApp" ]]; then
    echo "找不到可打包的应用：$APP_DIR" >&2
    exit 1
fi
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP_DIR/Contents/Info.plist")"
ZIP_NAME="Network-Speed-${VERSION}-macOS-universal.zip"
DMG_NAME="Network-Speed-${VERSION}-macOS-universal.dmg"
ZIP_ARCHIVE="$DIST_DIR/$ZIP_NAME"
DMG_ARCHIVE="$DIST_DIR/$DMG_NAME"
mkdir -p "$DIST_DIR"

if [[ "$PACKAGE_FORMAT" == "all" || "$PACKAGE_FORMAT" == "zip" ]]; then
    rm -f "$ZIP_ARCHIVE" "$ZIP_ARCHIVE.sha256"
    ditto -c -k --sequesterRsrc --keepParent "$APP_DIR" "$ZIP_ARCHIVE"
    (cd "$DIST_DIR" && shasum -a 256 "$ZIP_NAME" > "${ZIP_NAME}.sha256")
    echo "$ZIP_ARCHIVE"
fi

if [[ "$PACKAGE_FORMAT" == "all" || "$PACKAGE_FORMAT" == "dmg" ]]; then
    DMG_STAGE="$(mktemp -d "$DIST_DIR/.dmg-stage.XXXXXX")"
    trap 'rm -rf "$DMG_STAGE"' EXIT
    rm -f "$DMG_ARCHIVE" "$DMG_ARCHIVE.sha256"
    ditto "$APP_DIR" "$DMG_STAGE/Network Speed.app"
    ln -s /Applications "$DMG_STAGE/Applications"
    hdiutil create \
        -volname "网络速度" \
        -srcfolder "$DMG_STAGE" \
        -ov \
        -format UDZO \
        "$DMG_ARCHIVE"
    (cd "$DIST_DIR" && shasum -a 256 "$DMG_NAME" > "${DMG_NAME}.sha256")
    echo "$DMG_ARCHIVE"
fi
