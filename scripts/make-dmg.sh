#!/bin/bash
set -euo pipefail

# make-dmg.sh — Package an app bundle into a Lino disk image.
#
# Usage:
#   ./scripts/make-dmg.sh [path/to/App.app] [output.dmg]
#
# The disk image opens with the installer background, an Applications drop
# target, and a bilingual "打不开？ Can't open?" folder for first launch on
# builds that macOS may block.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT"

# shellcheck source=scripts/_common.sh
source "$SCRIPT_DIR/_common.sh"

VERSION=$(grep "MARKETING_VERSION:" project.yml | sed 's/.*MARKETING_VERSION: //' | tr -d ' ')
APP_SRC="${1:-}"
DMG_OUT="${2:-build/Lino-Browser-${VERSION}.dmg}"
DMG_SKIP_FINDER_LAYOUT="${DMG_SKIP_FINDER_LAYOUT:-0}"

find_app() {
    local candidate
    for candidate in \
        "build/Lino.app" \
        "build/export/Lino.app" \
        "build/DerivedData/Build/Products/Debug/Lino.app" \
        "build/DerivedData/Build/Products/Release/Lino.app"; do
        if [[ -d "$candidate" ]]; then
            printf '%s\n' "$candidate"
            return 0
        fi
    done

    candidate=$(ls -dt "$HOME"/Library/Developer/Xcode/DerivedData/*/Build/Products/*/Lino.app \
        2>/dev/null | head -1 || true)
    if [[ -n "$candidate" && -d "$candidate" ]]; then
        printf '%s\n' "$candidate"
        return 0
    fi
    return 1
}

if [[ -z "$APP_SRC" ]]; then
    APP_SRC="$(find_app)" || die "No Lino.app found. Pass the app path explicitly."
fi
[[ -d "$APP_SRC" ]] || die "App bundle not found: $APP_SRC"

APP_NAME="$(basename "$APP_SRC")"
VOL_NAME="Lino"
HELP_NAME="打不开？ Can't open?"

STAGE="$(mktemp -d /tmp/lino-dmg-stage.XXXXXX)"
ASSET_DIR="$(mktemp -d /tmp/lino-dmg-assets.XXXXXX)"
RW_DMG="$(mktemp -u /tmp/lino-dmg-rw.XXXXXX).dmg"
MOUNT=""

cleanup() {
    if [[ -n "${MOUNT:-}" && -d "$MOUNT" ]]; then
        hdiutil detach "$MOUNT" -quiet -force >/dev/null 2>&1 || true
    fi
    rm -rf "$STAGE" "$ASSET_DIR" "$RW_DMG"
}
trap cleanup EXIT

echo "Preparing DMG assets..."
tiffutil -cathidpicheck "$ROOT/assets/dmg/background.png" "$ROOT/assets/dmg/background@2x.png" -out "$ASSET_DIR/background.tiff" >/dev/null
iconutil -c icns "$ROOT/assets/dmg/VolumeIcon.iconset" -o "$ASSET_DIR/VolumeIcon.icns"

echo "Staging ${APP_NAME}..."
mkdir -p "$STAGE/.background"
ditto "$APP_SRC" "$STAGE/$APP_NAME"
ln -s /Applications "$STAGE/Applications"
cp "$ASSET_DIR/background.tiff" "$STAGE/.background/background.tiff"
cp "$ASSET_DIR/VolumeIcon.icns" "$STAGE/.VolumeIcon.icns"

mkdir -p "$STAGE/$HELP_NAME"
cp "$SCRIPT_DIR/dmg/help/中文.txt" "$STAGE/$HELP_NAME/中文.txt"
cp "$SCRIPT_DIR/dmg/help/English.txt" "$STAGE/$HELP_NAME/English.txt"
cp "$SCRIPT_DIR/dmg/help/打开 Lino · Open Lino.command" "$STAGE/$HELP_NAME/打开 Lino · Open Lino.command"
chmod +x "$STAGE/$HELP_NAME/打开 Lino · Open Lino.command"

# Detach a leftover volume with the same name so Finder scripting targets this image.
if [[ -d "/Volumes/${VOL_NAME}" ]]; then
    hdiutil detach "/Volumes/${VOL_NAME}" -quiet -force >/dev/null 2>&1 || true
fi

echo "Creating writable disk image..."
hdiutil create \
    -volname "$VOL_NAME" \
    -srcfolder "$STAGE" \
    -fs APFS \
    -format UDRW \
    -ov \
    "$RW_DMG" >/dev/null

ATTACH_OUT="$(hdiutil attach -readwrite -noverify -noautoopen "$RW_DMG")"
MOUNT="$(printf '%s\n' "$ATTACH_OUT" | awk -F'\t' '/\/Volumes\// {print $NF}' | tail -1)"
[[ -n "$MOUNT" && -d "$MOUNT" ]] || die "Failed to mount writable DMG."

# Prefer the mounted volume name if macOS appended a suffix.
MOUNTED_NAME="$(basename "$MOUNT")"

cp "$ASSET_DIR/VolumeIcon.icns" "$MOUNT/.VolumeIcon.icns"
SetFile -a V "$MOUNT/.VolumeIcon.icns" || true
SetFile -a C "$MOUNT" || true
osascript "$SCRIPT_DIR/dmg/set-icon.applescript" "$ROOT/assets/dmg/VolumeIcon.iconset/icon_512x512@2x.png" "$MOUNT" || true
SetFile -a C "$MOUNT" || true
chflags hidden "$MOUNT/.background" || true
chflags hidden "$MOUNT/.VolumeIcon.icns" || true

if [[ "$DMG_SKIP_FINDER_LAYOUT" == "1" ]]; then
    echo "Skipping Finder layout (DMG_SKIP_FINDER_LAYOUT=1)."
else
    echo "Applying Finder layout..."
    if ! osascript <<EOF
with timeout of 20 seconds
    tell application "Finder"
        tell disk "${MOUNTED_NAME}"
            open
            delay 0.6
            set current view of container window to icon view
            set toolbar visible of container window to false
            set statusbar visible of container window to false
            try
                set sidebar width of container window to 0
            end try
            set the bounds of container window to {180, 100, 940, 702}
            set viewOptions to the icon view options of container window
            set arrangement of viewOptions to not arranged
            set icon size of viewOptions to 96
            set text size of viewOptions to 12
            set background picture of viewOptions to POSIX file "${MOUNT}/.background/background.tiff"
            set position of item "${APP_NAME}" of container window to {190, 285}
            set position of item "Applications" of container window to {570, 285}
            set position of item "${HELP_NAME}" of container window to {190, 498}
            delay 0.4
            close
            open
            delay 0.8
            set position of item "${APP_NAME}" of container window to {190, 285}
            set position of item "Applications" of container window to {570, 285}
            set position of item "${HELP_NAME}" of container window to {190, 498}
            try
                set selection to {}
            end try
            update without registering applications
            delay 1
            close
        end tell

        try
            set helpFolder to folder "${HELP_NAME}" of disk "${MOUNTED_NAME}"
            open helpFolder
            delay 0.6
            set helpWindow to container window of helpFolder
            set current view of helpWindow to icon view
            set toolbar visible of helpWindow to false
            set statusbar visible of helpWindow to false
            set the bounds of helpWindow to {260, 180, 860, 470}
            set viewOptions to the icon view options of helpWindow
            set arrangement of viewOptions to not arranged
            set icon size of viewOptions to 72
            set text size of viewOptions to 12
            delay 0.4
            close helpWindow
        end try

        tell disk "${MOUNTED_NAME}"
            delay 0.2
        end tell
    end tell
end timeout
EOF
    then
        if [[ "${CI:-}" == "true" ]]; then
            echo "Warning: Finder layout failed in headless CI; continuing without custom Finder window layout."
        else
            die "Failed to apply Finder layout."
        fi
    fi
fi

sync
sleep 0.4
hdiutil detach "$MOUNT" -quiet || hdiutil detach "$MOUNT" -force
MOUNT=""

mkdir -p "$(dirname "$DMG_OUT")"
rm -f "$DMG_OUT"
echo "Compressing disk image..."
hdiutil convert "$RW_DMG" -format ULMO -imagekey zlib-level=9 -o "$DMG_OUT" >/dev/null

echo "DMG ready: ${DMG_OUT}"
