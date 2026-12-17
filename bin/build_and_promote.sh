#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")/.."

BUILD_TARGET=all
if [ "$#" -gt 1 ]; then
    echo "Usage: $0 [--left-only | --both]" >&2
    exit 1
fi
case "${1:---both}" in
    --left-only) BUILD_TARGET=left ;;
    --both) ;;
    *) echo "Usage: $0 [--left-only | --both]" >&2; exit 1 ;;
esac

# Pass TIMESTAMP/COMMIT explicitly so the produced filenames are known in
# advance instead of guessed from the newest files in firmware/.
TIMESTAMP=$(date -u +"%Y%m%d%H%M%S")
COMMIT=$(git rev-parse --short HEAD)

make "$BUILD_TARGET" TIMESTAMP="$TIMESTAMP" COMMIT="$COMMIT"

if [ "$BUILD_TARGET" = left ]; then
    bin/promote.sh "${TIMESTAMP}-${COMMIT}" --left-only
else
    bin/promote.sh "${TIMESTAMP}-${COMMIT}"
fi
