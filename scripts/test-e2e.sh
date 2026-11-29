#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

BUILD=.build/e2e
SOURCES=App/Tests/E2E
DRIVER="$BUILD/plonk-e2e"

case "${1:-smoke}" in
    build)
        [ "$#" -eq 1 ] || exit 2
        ./scripts/build.sh --e2e
        swiftc -module-cache-path "$BUILD/module-cache" "$SOURCES"/*.swift -o "$DRIVER"
        codesign --force --identifier dev.plonk.e2e.driver \
            --sign "${PLONK_SIGN_IDENTITY:-Plonk Signing}" "$DRIVER"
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
