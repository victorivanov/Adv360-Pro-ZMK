#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")/.."

SKIP_BUILD=false
if [ "${1:-}" = "--skip-build" ]; then
    SKIP_BUILD=true
elif [ -n "${1:-}" ]; then
    echo "Usage: $0 [--skip-build]" >&2
    exit 1
fi

if [ "$SKIP_BUILD" = true ] && [ ! -f firmware/ACTIVE ]; then
    echo "--skip-build needs an active firmware version, but firmware/ACTIVE is missing." >&2
    exit 1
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
    step1="Flash active firmware $(cat firmware/ACTIVE) to both halves."
else
    step1="Build and activate firmware, then flash both halves."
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
    bin/build_and_promote.sh
fi

cat <<'EOF'

=== Left half ===
  1. Connect USB to the LEFT half.
  2. Press Mod+macro1 (or double-click the left physical reset button).
EOF
bin/deploy.sh left

cat <<'EOF'

=== Right half ===
  1. Move USB to the RIGHT half.
  2. Press Mod+macro3 (or double-click the right physical reset button).
EOF
bin/deploy.sh right

cat <<EOF

Done. Unplug USB for wireless use.
In a text editor, press Mod+V. Expected: $(expected_version)
EOF
