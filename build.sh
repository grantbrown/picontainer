#!/usr/bin/env bash
#
# Build the picontainer image.
#
# Extensions and (unless pinned) Pi are refreshed on every build. Base OS/npm
# layers are cached by Podman; the REFRESH build arg invalidates the layers
# that fetch Pi and the extension repositories.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

IMAGE="${PICONTAINER_IMAGE:-localhost/picontainer:latest}"
PI_VERSION="${PICONTAINER_PI_VERSION:-latest}"
USE_SSH=0
SSH_KEY=""
NO_CACHE=0
PULL_POLICY="missing"

usage() {
    cat <<'EOF'
Usage: ./build.sh [options]

Builds the picontainer Podman image.

Options:
  --ssh              Clone the pidev extension repos over SSH using the host
                     SSH agent (SSH_AUTH_SOCK), or ~/.ssh/id_rsa if no agent.
  --ssh-key PATH     Clone the pidev extension repos over SSH using PATH.
  --pi-version VER   Pi version to install (default: latest).
  --tag IMAGE        Image tag (default: localhost/picontainer:latest).
  --pull             Always pull the base image.
  --no-cache         Build without Podman's build cache.
  --no-refresh       Reuse cached Pi/extension layers instead of refreshing.
  -h, --help         Show this help.

Without --ssh, the public GitHub repositories are cloned over HTTPS.
The host ~/.ssh and ~/.pi/agent/models.json are mounted read-only at container
run time by the picontainer launcher (not baked into the image).
EOF
}

REFRESH="$(date +%s)"
while [[ $# -gt 0 ]]; do
    case "$1" in
        --ssh)
            USE_SSH=1
            shift
            ;;
        --ssh-key)
            [[ $# -ge 2 ]] || { echo "build.sh: --ssh-key requires a path" >&2; exit 2; }
            USE_SSH=1
            SSH_KEY="$2"
            shift 2
            ;;
        --pi-version)
            [[ $# -ge 2 ]] || { echo "build.sh: --pi-version requires a value" >&2; exit 2; }
            PI_VERSION="$2"
            shift 2
            ;;
        --tag)
            [[ $# -ge 2 ]] || { echo "build.sh: --tag requires a value" >&2; exit 2; }
            IMAGE="$2"
            shift 2
            ;;
        --pull)
            PULL_POLICY="always"
            shift
            ;;
        --no-cache)
            NO_CACHE=1
            shift
            ;;
        --no-refresh)
            REFRESH=0
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "build.sh: unknown option '$1'" >&2
            usage >&2
            exit 2
            ;;
    esac
done

command -v podman >/dev/null 2>&1 || { echo "build.sh: podman is required" >&2; exit 1; }

build_opts=(
    --tag "$IMAGE"
    --file "$REPO_DIR/Dockerfile"
    --pull="$PULL_POLICY"
)

if [[ "$NO_CACHE" == "1" ]]; then
    build_opts+=(--no-cache)
fi

if [[ "$USE_SSH" == "1" ]]; then
    if [[ -n "$SSH_KEY" ]]; then
        [[ -r "$SSH_KEY" ]] || { echo "build.sh: cannot read SSH key '$SSH_KEY'" >&2; exit 1; }
        build_opts+=(--ssh "default=$SSH_KEY")
    elif [[ -n "${SSH_AUTH_SOCK:-}" && -S "${SSH_AUTH_SOCK}" ]]; then
        build_opts+=(--ssh default)
    elif [[ -r "${HOME}/.ssh/id_rsa" ]]; then
        build_opts+=(--ssh "default=${HOME}/.ssh/id_rsa")
    else
        echo "build.sh: --ssh requested but no SSH agent socket or ~/.ssh/id_rsa found" >&2
        exit 1
    fi
fi

echo "==> Building $IMAGE (Pi $PI_VERSION, extensions refresh=$REFRESH, ssh=$USE_SSH)"
podman build \
    "${build_opts[@]}" \
    --build-arg "PI_VERSION=$PI_VERSION" \
    --build-arg "REFRESH=$REFRESH" \
    --build-arg "USE_SSH=$USE_SSH" \
    "$REPO_DIR"

echo "==> Built $IMAGE"
