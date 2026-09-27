#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")/.."

SKIP_BUILD=false
MODE=auto
usage() {
    echo "Usage: $0 [--left-only | --both] [--skip-build]"
    echo "Default: build and flash the left half only."
    echo "With --skip-build and no side flag, flash both halves when the active"
    echo "version has a right image and the left half otherwise."
}
for arg in "$@"; do
    case "$arg" in
        --left-only) MODE=left ;;
        --both) MODE=both ;;
        --skip-build) SKIP_BUILD=true ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; exit 1 ;;
    esac
done

if [ "$SKIP_BUILD" = true ] && [ ! -f firmware/ACTIVE ]; then
    echo "--skip-build needs an active firmware version, but firmware/ACTIVE is missing." >&2
    exit 1
fi

# Without a side flag: a build is left-only (building both is a deliberate
# choice), while flashing an existing build follows the images it has, since
# a right image with the active version only exists if both were built.
if [ "$MODE" = auto ]; then
    if [ "$SKIP_BUILD" = true ] && [ -f "firmware/$(cat firmware/ACTIVE)-right.uf2" ]; then
        MODE=both
    else
        MODE=left
    fi
fi

SIDES=(left)
BUILD_ARGS=(--left-only)
target="the left half only"
if [ "$MODE" = both ]; then
    SIDES+=(right)
    BUILD_ARGS=(--both)
    target="both halves"
fi

# Check every requested image before flashing either half.
check_active_firmware() {
    local active side
    active=$(cat firmware/ACTIVE)
    for side in "${SIDES[@]}"; do
        if [ ! -f "firmware/${active}-${side}.uf2" ]; then
            echo "Active firmware file firmware/${active}-${side}.uf2 not found. Run again without --skip-build." >&2
            exit 1
        fi
    done
}
if [ "$SKIP_BUILD" = true ]; then
    check_active_firmware
fi

KEYMAP=config/adv360.keymap
if ! grep -q '&bootloader' "$KEYMAP"; then
    echo "WARNING: no &bootloader binding in $KEYMAP — Mod+macro1/3 won't work; use the physical reset buttons instead." >&2
fi
if ! grep -q '&macro_ver' "$KEYMAP"; then
    echo "WARNING: no &macro_ver binding in $KEYMAP — the Mod+V version test won't work." >&2
fi

# Reconstructs the Mod+V string baked in by bin/get_version_local.sh from the
# active version record (TIMESTAMP-COMMIT), so it is also correct with
# --skip-build. Assumes the build was made from the current branch.
expected_version() {
    local active
    active=$(cat firmware/ACTIVE)
    echo "${active:0:8}-$(git rev-parse --abbrev-ref HEAD | cut -c1-4)-${active#*-}-."
}

if [ "$SKIP_BUILD" = true ]; then
    step1="Flash active firmware $(cat firmware/ACTIVE) to $target."
else
    step1="Build and activate firmware for $target, then flash."
fi
cat <<EOF
$step1
This shortcut-based update keeps both halves on throughout.
If they fail to reconnect afterward: unplug USB, switch both off,
wait 5 seconds, switch the left on, wait 5 seconds, then the right.
For a settings reset or firmware migration, follow Kinesis's instructions:
  https://kinesis-ergo.com/support/kb360pro/#manuals

Flashing advances automatically; typing is unavailable during flashing.
EOF
printf 'Press any key to start (Ctrl-C to cancel)... '
read -rsn1
echo

if [ "$SKIP_BUILD" != true ]; then
    bin/build_and_promote.sh "${BUILD_ARGS[@]}"
    check_active_firmware
fi

cat <<'EOF'

=== Left half ===
  1. Connect USB to the LEFT half.
  2. Press Mod+macro1 (or double-click the left physical reset button).
EOF
bin/deploy.sh left

if [ "$MODE" = both ]; then
    cat <<'EOF'

=== Right half ===
  1. Move USB to the RIGHT half.
  2. Press Mod+macro3 (or double-click the right physical reset button).
EOF
    bin/deploy.sh right
fi

cat <<EOF

Done. Unplug USB for wireless use.
In a text editor, press Mod+V. Expected: $(expected_version)
EOF
