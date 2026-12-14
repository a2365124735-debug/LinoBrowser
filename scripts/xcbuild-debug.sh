#!/bin/bash
set -euo pipefail

BUILD_ARGS=(
    build
    -scheme lino
    -destination "platform=macOS"
    -configuration Debug
    CODE_SIGN_IDENTITY=""
    CODE_SIGNING_REQUIRED=NO
    -skipPackagePluginValidation
)

if command -v xcbeautify >/dev/null 2>&1; then
    xcodebuild "${BUILD_ARGS[@]}" 2>&1 | xcbeautify
else
    xcodebuild "${BUILD_ARGS[@]}"
fi
