#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${1:-}"
if [ -z "$VERSION" ] || [ "$#" -gt 2 ]; then
    echo "Usage: $0 <version> [--left-only]  (e.g. 20260717164032-ed3256e)" >&2
    exit 1
fi

SIDES=(left right)
case "${2:-}" in
    --left-only) SIDES=(left) ;;
    "") ;;
    *) echo "Usage: $0 <version> [--left-only]" >&2; exit 1 ;;
esac

for side in "${SIDES[@]}"; do
    if [ ! -f "firmware/${VERSION}-${side}.uf2" ]; then
        echo "firmware/${VERSION}-${side}.uf2 not found — refusing to promote." >&2
        exit 1
    fi
done

echo "$VERSION" > firmware/ACTIVE
echo "Active firmware version: $VERSION"
