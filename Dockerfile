# syntax=docker/dockerfile:1

ARG PASEO_IMAGE=ghcr.io/getpaseo/paseo:latest

# Clone outside the base image's /home/paseo volume. Files created by RUN in a
# volume are not retained in the final image; COPY from this stage is retained.
FROM debian:trixie-slim AS skills
ARG MATTPOCOCK_SKILLS_REF=main
RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends ca-certificates git; \
    rm -rf /var/lib/apt/lists/*; \
    git clone --depth 1 --branch "${MATTPOCOCK_SKILLS_REF}" \
      https://github.com/mattpocock/skills.git /skills; \
    rm -rf /skills/.git; \
    test -f /skills/skills/engineering/tdd/SKILL.md

FROM ${PASEO_IMAGE}

# The Paseo entrypoint starts the daemon as root and drops privileges for the
# daemon and any agent commands. Keep the image at root for that handoff.
USER root

ARG PI_VERSION=latest

ENV PI_CODING_AGENT_DIR=/home/paseo/.pi/agent

RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
      bash \
      ca-certificates \
      curl \
      git \
      openssh-client \
      python3 \
      python3-pip \
      python3-venv \
      ripgrep; \
    rm -rf /var/lib/apt/lists/*; \
    npm install -g "@earendil-works/pi-coding-agent@${PI_VERSION}"; \
    npm cache clean --force; \
    pi --version; \
    python3 --version; \
    git --version

COPY --from=skills --chown=root:root /skills/ /opt/paseo-pi/skills/mattpocock-skills/
COPY --chown=root:root agent/extensions/ /opt/paseo-pi/extensions/
COPY --chown=root:root scripts/paseo-pi-entrypoint /usr/local/bin/paseo-pi-entrypoint

RUN chmod 0755 /usr/local/bin/paseo-pi-entrypoint \
    && test -f /opt/paseo-pi/extensions/mattpocock-engineering.ts \
    && test -f /opt/paseo-pi/extensions/minimal-footer.ts \
    && test -f /opt/paseo-pi/skills/mattpocock-skills/skills/engineering/tdd/SKILL.md

WORKDIR /workspace

ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/paseo-pi-entrypoint"]
