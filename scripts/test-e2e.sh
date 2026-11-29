#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
PWD=$(/bin/pwd -P)
export PWD

BUILD=.build/e2e
SOURCES=App/Tests/E2E
DRIVER_APP="$BUILD/PlonkE2EDriver.app"
DRIVER="$DRIVER_APP/Contents/MacOS/plonk-e2e"

case "${1:-smoke}" in
    build)
        [ "$#" -eq 1 ] || exit 2
        ./scripts/build.sh --e2e
        mkdir -p "$DRIVER_APP/Contents/MacOS"
        # Clang modules record absolute paths, including checkout path casing.
        MODULE_CACHE=$(mktemp -d "$PWD/$BUILD/driver-cache.XXXXXX")
        trap 'rm -rf "$MODULE_CACHE"' EXIT
        swiftc -module-cache-path "$MODULE_CACHE" -o "$DRIVER" \
            "$SOURCES/main.swift" "$SOURCES"/Support/*.swift "$SOURCES"/Cases/*.swift "$SOURCES"/Cases/*/*.swift
        cat > "$DRIVER_APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key>
    <string>dev.plonk.e2e.driver</string>
    <key>CFBundleName</key>
    <string>Plonk E2E Driver</string>
    <key>CFBundleExecutable</key>
    <string>plonk-e2e</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>LSUIElement</key>
    <true/>
</dict>
</plist>
PLIST
        codesign --force --sign "${PLONK_SIGN_IDENTITY:-Plonk Signing}" "$DRIVER_APP"
        ;;
    --list)
        plutil -p "$SOURCES/plans.json"
        ;;
    *)
        if [ ! -x "$DRIVER" ]; then
            echo "Build the signed E2E app and driver first: ./scripts/test-e2e.sh build" >&2
            exit 2
        fi
        PLONK_E2E_REVISION=$(git rev-parse HEAD)
        export PLONK_E2E_REVISION
        exec "$DRIVER" "$@"
        ;;
esac
