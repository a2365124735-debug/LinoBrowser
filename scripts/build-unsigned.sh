#!/bin/bash
set -euo pipefail

# build-unsigned.sh — Build an ad-hoc signed Release Lino.app and package it into a ULMO DMG.
#
# Usage:
#   ./scripts/build-unsigned.sh
#
# Environment variables:
#   TARGET_ARCH=arm64|x86_64   Target CPU architecture (default: arm64)
#   SING_BOX_BIN=<path>        Optional override path for arch-matched sing-box binary
#   SKIP_DMG=1                 Skip DMG packaging and stop after signing build/Lino.app
#   DMG_SKIP_FINDER_LAYOUT=1   Skip Finder AppleScript window layout when creating DMG
#
# Output:
#   build/Lino.app
#   build/Lino-Browser-<version>.dmg

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

# shellcheck source=scripts/_common.sh
source "$SCRIPT_DIR/_common.sh"

VERSION="$(awk '/^[[:space:]]*MARKETING_VERSION:/ {print $2; exit}' project.yml)"
BUILD_NUMBER="$(awk '/^[[:space:]]*CURRENT_PROJECT_VERSION:/ {print $2; exit}' project.yml)"
[[ -n "$VERSION" ]] || die "Failed to read MARKETING_VERSION from project.yml"
[[ -n "$BUILD_NUMBER" ]] || die "Failed to read CURRENT_PROJECT_VERSION from project.yml"

TARGET_ARCH="${TARGET_ARCH:-arm64}"
case "$TARGET_ARCH" in
    arm64)
        DMG_NAME="Lino-Browser-${VERSION}.dmg"
        XCODE_DESTINATION="platform=macOS,arch=arm64"
        FEED_URL_OVERRIDE=""
        ;;
    x86_64)
        DMG_NAME="Lino-Browser-${VERSION}-intel.dmg"
        XCODE_DESTINATION="generic/platform=macOS"
        FEED_URL_OVERRIDE="https://github.com/the-lino/LinoBrowser/releases/latest/download/appcast-intel.xml"
        ;;
    *)
        die "Unsupported TARGET_ARCH: ${TARGET_ARCH} (expected arm64 or x86_64)"
        ;;
esac
DERIVED_DATA_PATH="${DERIVED_DATA_PATH:-$ROOT_DIR/build/DerivedData-${TARGET_ARCH}}"
ENTITLEMENTS_PATH="$ROOT_DIR/lino/Info/lino-unsigned.entitlements"
SKIP_DMG="${SKIP_DMG:-0}"
SING_BOX_BIN="${SING_BOX_BIN:-}"

[[ -f "$ENTITLEMENTS_PATH" ]] || die "Missing entitlements file: $ENTITLEMENTS_PATH"

step "Building unsigned (ad-hoc) Lino Browser v${VERSION} (${BUILD_NUMBER}) [${TARGET_ARCH}]"

mkdir -p build
rm -rf build/Lino.app "build/${DMG_NAME}" "$DERIVED_DATA_PATH/Build/Products/Release/Lino.app"

echo "Generating Xcode project..."
xcodegen

echo "Compiling Release ${TARGET_ARCH} build..."
BUILD_ARGS=(
    build
    -project Lino.xcodeproj
    -scheme lino
    -configuration Release
    -destination "$XCODE_DESTINATION"
    -derivedDataPath "$DERIVED_DATA_PATH"
    -skipPackagePluginValidation
    ARCHS="$TARGET_ARCH"
    ONLY_ACTIVE_ARCH=NO
    CODE_SIGNING_ALLOWED=NO
    CODE_SIGNING_REQUIRED=NO
    CODE_SIGN_IDENTITY=
    DEVELOPMENT_TEAM=
    PROVISIONING_PROFILE_SPECIFIER=
    ENABLE_HARDENED_RUNTIME=NO
)

if command -v xcbeautify >/dev/null 2>&1 && [[ "${CI:-}" != "true" ]]; then
    xcodebuild "${BUILD_ARGS[@]}" 2>&1 | xcbeautify
else
    xcodebuild "${BUILD_ARGS[@]}"
fi

BUILT_APP="$DERIVED_DATA_PATH/Build/Products/Release/Lino.app"
[[ -d "$BUILT_APP" ]] || die "Build failed — ${BUILT_APP} not found."

echo "Copying app bundle to build/Lino.app..."
ditto "$BUILT_APP" "build/Lino.app"

if [[ -n "$SING_BOX_BIN" ]]; then
    [[ -x "$SING_BOX_BIN" ]] || die "SING_BOX_BIN is not executable: $SING_BOX_BIN"
    rm -f "build/Lino.app/Contents/Resources/bin/sing-box"
    cp "$SING_BOX_BIN" "build/Lino.app/Contents/Resources/bin/sing-box"
    chmod +x "build/Lino.app/Contents/Resources/bin/sing-box"
fi

if [[ -n "$FEED_URL_OVERRIDE" ]]; then
    /usr/libexec/PlistBuddy -c "Set :SUFeedURL $FEED_URL_OVERRIDE" "build/Lino.app/Contents/Info.plist"
fi

# Verify critical bundled binaries exist and match TARGET_ARCH
[[ -x "build/Lino.app/Contents/Helpers/lino-agent" ]] || die "Missing bundled helper: Contents/Helpers/lino-agent"
[[ -x "build/Lino.app/Contents/Resources/bin/sing-box" ]] || die "Missing bundled binary: Contents/Resources/bin/sing-box"
while IFS= read -r bin; do
    info="$(file "$bin")"
    if [[ "$info" == *"Mach-O"* && "$info" != *"$TARGET_ARCH"* ]]; then
        die "Architecture mismatch (expected ${TARGET_ARCH}): ${info}"
    fi
done < <(find "build/Lino.app" -type f)

step "Applying ad-hoc code signatures (bottom-up)"

sign_adhoc() {
    local target="$1"
    shift || true
    codesign --force --sign - --timestamp=none "$@" "$target"
}

sign_adhoc "build/Lino.app/Contents/Helpers/lino-agent"
sign_adhoc "build/Lino.app/Contents/Resources/bin/sing-box"

SPARKLE_FW="build/Lino.app/Contents/Frameworks/Sparkle.framework"
if [[ -d "$SPARKLE_FW" ]]; then
    if [[ -d "$SPARKLE_FW/Versions/B/XPCServices" ]]; then
        for xpc in "$SPARKLE_FW"/Versions/B/XPCServices/*.xpc; do
            [[ -e "$xpc" ]] && sign_adhoc "$xpc"
        done
    fi
    for nested in \
        "$SPARKLE_FW/Versions/B/Updater.app" \
        "$SPARKLE_FW/Versions/B/Autoupdate" \
        "$SPARKLE_FW"; do
        [[ -e "$nested" ]] && sign_adhoc "$nested"
    done
fi

sign_adhoc "build/Lino.app" --entitlements "$ENTITLEMENTS_PATH"

echo "Verifying ad-hoc signature..."
codesign --verify --deep --strict --verbose=2 "build/Lino.app"

if [[ "$SKIP_DMG" == "1" ]]; then
    green "Unsigned app ready: build/Lino.app"
    exit 0
fi

step "Packaging DMG"
"$SCRIPT_DIR/make-dmg.sh" "build/Lino.app" "build/${DMG_NAME}"
[[ -f "build/${DMG_NAME}" ]] || die "DMG creation failed."

green "Build complete: build/${DMG_NAME} ($(du -h "build/${DMG_NAME}" | cut -f1))"
