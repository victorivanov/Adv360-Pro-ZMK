#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")/.."

# The final two digits are optional for builds saved before we included seconds.
version_pattern='^[0-9]{12}([0-9]{2})?-[[:xdigit:]]+$'
active=""
if [ -f firmware/ACTIVE ]; then
    active=$(cat firmware/ACTIVE)
fi

expected_version() {
    # Local builds use the branch prefix from get_version_local.sh. The
    # filename only records the timestamp and commit, so assume this branch.
    echo "${active:0:8}-$(git rev-parse --abbrev-ref HEAD | cut -c1-4)-${active#*-}-."
}

halves() {
    if [ -f "firmware/$1-right.uf2" ]; then
        echo both
    else
        echo left
    fi
}

# Every deployable version has a left image. The timestamp sorts newest last.
list_builds() {
    local images version marker subject i
    shopt -s nullglob
    images=(firmware/*-left.uf2)
    for ((i=${#images[@]}-1; i>=0; i--)); do
        version=${images[i]#firmware/}
        version=${version%-left.uf2}
        [[ $version =~ $version_pattern ]] || continue
        marker=" "
        if [ "$version" = "$active" ]; then
            if [ "$1" = rollback ]; then continue; fi
            marker="*"
        fi
        subject=$(git show -s --format=%s --end-of-options "${version#*-}^{commit}" 2>/dev/null) || subject="(commit unavailable)"
        printf '%s %-24s %-6s %s\n' "$marker" "$version" "$(halves "$version")" "$subject"
    done
}

promote() {
    local version=$1
    if [[ ! $version =~ $version_pattern ]]; then
        echo "Choose a version from mise firmware:list." >&2
        exit 1
    fi
    if [ "$(halves "$version")" = left ]; then
        exec bin/promote.sh "$version" --left-only
    fi
    exec bin/promote.sh "$version"
}

case "${1:-}" in
    list)
        printf '  %-24s %-6s %s\n' VERSION HALVES "BUILD HEAD"
        list_builds list
        ;;
    status|version)
        if [ -z "$active" ]; then
            echo "No active firmware. Run mise build or mise firmware:promote <version>." >&2
            exit 1
        fi
        if [ ! -f "firmware/$active-left.uf2" ]; then
            echo "Missing firmware/$active-left.uf2. Rebuild or select another version." >&2
            exit 1
        fi
        if [ "$1" = version ]; then
            expected_version
        else
            echo "Active firmware: $active"
            echo "Halves: $(halves "$active")"
            echo "Expected Mod+V: $(expected_version)"
        fi
        ;;
    promote)
        promote "${2:-}"
        ;;
    rollback)
        choices=$(list_builds rollback)
        if [ -z "$choices" ]; then
            echo "No other saved builds to activate." >&2
            exit 1
        fi
        selection=$(fzf --no-multi --no-sort --header="Activate a saved build (no flashing)" <<< "$choices") || {
            result=$?
            if [ "$result" = 130 ]; then exit 0; fi
            exit "$result"
        }
        read -r version _ <<< "$selection"
        promote "$version"
        ;;
    *)
        echo "Usage: $0 list | status | version | promote <version> | rollback" >&2
        exit 1
        ;;
esac
