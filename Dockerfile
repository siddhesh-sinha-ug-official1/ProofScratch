# Multi-stage Dockerfile for ProofScratch (Lean 4 + Flutter Web + Node 22)
ARG FLUTTER_BUILD_PLATFORM=linux/amd64

# Stage 1: Build Lean proofscratch-engine & .olean files
FROM debian:bookworm-slim AS lean-builder
ARG TARGETARCH
ARG ELAN_VERSION=4.5.0
ARG ELAN_SHA256_AMD64=797beeb1244d07a6887942f85b32b5c03339c5a69adbb24ffa6ca747eb6bd5e4
ARG ELAN_SHA256_ARM64=bcbd317af7c5b6a14c55cbaa601045f4bd2513ec36ae38cc0764bd894e270695

RUN apt-get update && apt-get install -y --no-install-recommends \
    curl ca-certificates git build-essential \
    && rm -rf /var/lib/apt/lists/*

ENV ELAN_HOME=/opt/elan
ENV PATH=/opt/elan/bin:$PATH

RUN set -eu; \
    ARCH="${TARGETARCH:-$(dpkg --print-architecture)}"; \
    case "${ARCH}" in \
      amd64) TRIPLE="x86_64-unknown-linux-gnu"; SHA="${ELAN_SHA256_AMD64}" ;; \
      arm64) TRIPLE="aarch64-unknown-linux-gnu"; SHA="${ELAN_SHA256_ARM64}" ;; \
      *) echo "Unsupported architecture: ${ARCH}" >&2; exit 1 ;; \
    esac; \
    curl -fsSL "https://github.com/leanprover/elan/releases/download/v${ELAN_VERSION}/elan-${TRIPLE}.tar.gz" -o /tmp/elan.tar.gz; \
    echo "${SHA}  /tmp/elan.tar.gz" | sha256sum -c -; \
    mkdir -p /tmp/elan-extract; \
    tar -xzf /tmp/elan.tar.gz -C /tmp/elan-extract; \
    /tmp/elan-extract/elan-init -y --default-toolchain none --no-modify-path; \
    rm -rf /tmp/elan.tar.gz /tmp/elan-extract

WORKDIR /build/lean
COPY lean/lean-toolchain lean/lakefile.toml lean/lake-manifest.json* ./
RUN set -eu; \
    TC="$(tr -d '\r\n' < lean-toolchain)"; \
    elan toolchain install "${TC}"; \
    elan default "${TC}"; \
    TC_DIR="$(printf '%s' "${TC}" | sed 's|/|--|g; s|:|---|g')"; \
    TC_LIB="/opt/elan/toolchains/${TC_DIR}/lib"; \
    mkdir -p /opt/lean-sysroot/lib/lean; \
    cp -a "${TC_LIB}"/*.so* /opt/lean-sysroot/lib/ 2>/dev/null || true; \
    cp -a "${TC_LIB}/lean"/*.so* /opt/lean-sysroot/lib/lean/ 2>/dev/null || true; \
    cp -a "${TC_LIB}/lean"/Init.olean* /opt/lean-sysroot/lib/lean/; \
    (cd "${TC_LIB}/lean" && find Init -type f -name '*.olean*' -exec cp --parents -a {} /opt/lean-sysroot/lib/lean/ \;)

COPY lean/ProofScratch.lean lean/ProofScratchConsistency.lean ./
COPY lean/ProofScratch ./ProofScratch
RUN lake build

# Stage 2: Build offline Flutter Web production UI (linux/amd64 matches official Linux Flutter SDK)
FROM --platform=${FLUTTER_BUILD_PLATFORM} debian:bookworm-slim AS flutter-builder
ARG FLUTTER_VERSION=3.50.1
ARG FLUTTER_SHA256=4ad17fc8462fbcef2ba19ff4a78c0a16b7147fde1add8578e267ea62cdb92678

RUN apt-get update && apt-get install -y --no-install-recommends \
    curl ca-certificates git xz-utils unzip \
    && rm -rf /var/lib/apt/lists/* \
    && curl -fsSL "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz" -o /tmp/flutter.tar.xz \
    && echo "${FLUTTER_SHA256}  /tmp/flutter.tar.xz" | sha256sum -c - \
    && tar -xJf /tmp/flutter.tar.xz -C /opt \
    && rm -f /tmp/flutter.tar.xz \
    && git config --global --add safe.directory /opt/flutter

ENV PATH=/opt/flutter/bin:$PATH
WORKDIR /build/app
COPY app/pubspec.yaml app/pubspec.lock app/analysis_options.yaml ./
COPY app/assets ./assets
COPY app/lib ./lib
COPY app/web ./web
RUN flutter pub get --enforce-lockfile \
    && flutter build web --release --no-web-resources-cdn --suppress-analytics \
    && find build/web -type f \( -name '*.map' -o -name '*.symbols' -o -name '.last_build_id' \) -delete

# Stage 3: Non-root production runtime (Node 22 + Lean worker + offline Flutter Web bundle)
FROM node:22-bookworm-slim AS runtime
WORKDIR /app

ENV NODE_ENV=production
ENV HOST=0.0.0.0
ENV PORT=8080
ENV POOL_SIZE=1
ENV LEAN_SYSROOT=/opt/lean-sysroot
ENV LEAN_PATH=/app/lean/.lake/build/lib/lean:/opt/lean-sysroot/lib/lean
ENV LD_LIBRARY_PATH=/opt/lean-sysroot/lib/lean:/opt/lean-sysroot/lib
ENV PROOFSCRATCH_ENGINE_BIN=/app/lean/.lake/build/bin/proofscratch-engine
ENV PROOFSCRATCH_TMP_DIR=/tmp/proofscratch

COPY --from=lean-builder /opt/lean-sysroot/lib /opt/lean-sysroot/lib
COPY --from=lean-builder /build/lean/lean-toolchain /app/lean/lean-toolchain
COPY --from=lean-builder /build/lean/.lake/build/bin/proofscratch-engine /app/lean/.lake/build/bin/proofscratch-engine
COPY --from=lean-builder /build/lean/.lake/build/lib/lean /app/lean/.lake/build/lib/lean

# Production Node server files (server/test-*.mjs and node_modules excluded via .dockerignore)
COPY server/ /app/server/
COPY --from=flutter-builder /build/app/build/web /app/app/build/web
COPY CREDITS.md LICENSE NOTICE /app/

RUN mkdir -p /tmp/proofscratch && chown -R node:node /tmp/proofscratch
USER node

# Build-time smoke test as non-root user
RUN printf '%s\n%s\n' '{"id":"smoke-ping","cmd":"ping"}' '{"id":"smoke-eval","cmd":"eval","packId":"nng4","worldId":"tutorial","levelId":1,"steps":[{"kind":"rfl"}]}' \
    | /app/lean/.lake/build/bin/proofscratch-engine > /tmp/proofscratch/smoke.out \
    && grep -q '"pong":true' /tmp/proofscratch/smoke.out \
    && grep -q '"kernelVerified":true' /tmp/proofscratch/smoke.out \
    && rm -f /tmp/proofscratch/smoke.out

HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:' + (process.env.PORT || '8080') + '/api/health').then((r) => process.exit(r.ok ? 0 : 1)).catch(() => process.exit(1))"

EXPOSE 8080
CMD ["node", "/app/server/index.mjs"]
