#!/usr/bin/env bash
#
# Install or remove the picontainer alias in ~/.bashrc.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAUNCHER="$REPO_DIR/picontainer"
BASHRC="${HOME}/.bashrc"

START_MARK="# >>> picontainer >>>"
END_MARK="# <<< picontainer <<<"

usage() {
    cat <<'EOF'
Usage: ./install.sh [--uninstall]

Adds an idempotent, marked alias block for "picontainer" to ~/.bashrc.
With --uninstall, removes the managed block.
EOF
}

UNINSTALL=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --uninstall)
            UNINSTALL=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "install.sh: unknown option '$1'" >&2
            usage >&2
            exit 2
            ;;
    esac
done

[[ -f "$LAUNCHER" ]] || { echo "install.sh: launcher not found at $LAUNCHER" >&2; exit 1; }
chmod +x "$LAUNCHER"

touch "$BASHRC"

tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
# Strip any previously managed block, preserving all other content.
awk -v start="$START_MARK" -v end="$END_MARK" '
    $0 == start { skip = 1; next }
    $0 == end { skip = 0; next }
    !skip { print }
' "$BASHRC" > "$tmp"

if [[ "$UNINSTALL" == "1" ]]; then
    cat "$tmp" > "$BASHRC"
    echo "==> Removed picontainer alias from $BASHRC"
    exit 0
fi

# Escape single quotes for the single-quoted alias value.
escaped_launcher="${LAUNCHER//\'/\'\\\'\'}"
{
    cat "$tmp"
    printf '%s\n' "$START_MARK"
    printf '%s\n' "# Managed by picontainer/install.sh"
    printf '%s\n' "alias picontainer='${escaped_launcher}'"
    printf '%s\n' "$END_MARK"
} > "$tmp.new"
mv "$tmp.new" "$BASHRC"

echo "==> Installed alias in $BASHRC:"
echo "    alias picontainer='${LAUNCHER}'"
echo "    Run 'source $BASHRC' (or open a new shell) to use it."
