# syntax=docker/dockerfile:1

FROM docker.io/library/node:24-bookworm-slim

# Pi version can be pinned, e.g. --build-arg PI_VERSION=1.12.0.
ARG PI_VERSION=latest
# Changing REFRESH invalidates the npm-install and extension-clone layers so
# rebuilds pick up the latest Pi release and extension commits.
ARG REFRESH=0
# USE_SSH=1 clones the private extension repositories via ssh-agent/key.
ARG USE_SSH=0
ARG GIT_ORG=grantbrown

ENV DEBIAN_FRONTEND=noninteractive \
    HOME=/root \
    PI_CODING_AGENT_DIR=/root/.pi/agent \
    LANG=C.UTF-8

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        bash \
        ca-certificates \
        fd-find \
        git \
        less \
        openssh-client \
        procps \
        ripgrep \
    && ln -sf "$(command -v fdfind)" /usr/local/bin/fd \
    && rm -rf /var/lib/apt/lists/*

ARG REFRESH
RUN npm install -g --ignore-scripts "@earendil-works/pi-coding-agent@${PI_VERSION}" \
    && npm cache clean --force

# Clone the pidev extension collection and each extension repository directly
# (pidev's .gitmodules uses local relative URLs that do not resolve in a fresh
# clone). Install them into the image's Pi settings.
RUN --mount=type=ssh \
    set -eux; \
    mkdir -p /opt/pidev /root/.pi/agent /root/.ssh /workspace; \
    chmod 700 /root/.ssh; \
    if [ "${USE_SSH}" = "1" ]; then \
        export GIT_SSH_COMMAND="ssh -o StrictHostKeyChecking=accept-new"; \
        clone() { git clone --depth 1 "git@github.com:${GIT_ORG}/$1.git" "$2"; }; \
    else \
        clone() { git clone --depth 1 "https://github.com/${GIT_ORG}/$1.git" "$2"; }; \
    fi; \
    clone pidev /opt/pidev; \
    clone context_window /opt/pidev/context_window; \
    clone handoff /opt/pidev/handoff; \
    cd /opt/pidev; \
    pi install ./context_window; \
    pi install ./handoff; \
    node -e ' \
        const fs = require("fs"); \
        const p = "/root/.pi/agent/settings.json"; \
        const s = fs.existsSync(p) ? JSON.parse(fs.readFileSync(p, "utf8")) : {}; \
        Object.assign(s, { \
            defaultProvider: "ramalama", \
            defaultModel: "qwen4-35b-a3b", \
            defaultThinkingLevel: "high", \
            compaction: { enabled: false } \
        }); \
        fs.writeFileSync(p, JSON.stringify(s, null, 2) + "\n"); \
    '; \
    printf '{"providers": {}}\n' > /root/.pi/agent/models.json

WORKDIR /workspace

CMD ["pi"]
