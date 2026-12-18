# ==============================================================================
# RUNCYRA PRODUCTION BACKEND DOCKERFILE (HARDENED DISTROLESS/ALPINE)
# Multi-stage zero-trust build running as non-privileged 'node' user (UID 1000)
# ==============================================================================

# --- Stage 0: Build & Prune Dependencies ---
FROM node:22-alpine@sha256:83d923b3c7447fd998cbada9d918d67f64efc7375a104f4ce681f0e8cd496400 AS dependencies
WORKDIR /app

COPY package*.json ./
RUN npm ci --omit=dev && npm cache clean --force

# --- Stage 2: Minimal Hardened Production Runtime ---
FROM node:22-alpine@sha256:83d923b3c7447fd998cbada9d918d67f64efc7375a104f4ce681f0e8cd496400 AS runner
WORKDIR /app

# Bundle & SHA-256 verify AWS RDS global CA root, upgrade base Alpine packages, and strip unused npm/corepack
SHELL ["/bin/ash", "-o", "pipefail", "-c"]
RUN apk upgrade --no-cache \
    && wget -qO /etc/ssl/certs/aws-rds-global-bundle.pem https://truststore.pki.rds.amazonaws.com/global/global-bundle.pem \
    && echo "90a6f1a7978a1b1b096dca6c57511ca48d3b8cf052f8e704baf358f34ea2f21b  /etc/ssl/certs/aws-rds-global-bundle.pem" | sha256sum -c - \
    && chmod 644 /etc/ssl/certs/aws-rds-global-bundle.pem \
    && rm -rf /usr/local/lib/node_modules/npm /usr/local/lib/node_modules/corepack /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack

# Security labels according to OCI image specifications
LABEL org.opencontainers.image.title="Runcyra Core Backend API" \
      org.opencontainers.image.description="Military-grade athletic performance, zero-knowledge telemetry, and sovereign security API" \
      org.opencontainers.image.version="2.1.0" \
      org.opencontainers.image.vendor="Runcyra Inc." \
      org.opencontainers.image.licenses="Proprietary"

ARG BUILD_COMMIT_SHA=unknown

# Environment configuration
ENV NODE_ENV=production \
    PORT=3001 \
    APP_COMMIT_SHA=${BUILD_COMMIT_SHA} \
    NODE_EXTRA_CA_CERTS=/etc/ssl/certs/aws-rds-global-bundle.pem \
    NODE_OPTIONS="--enable-source-maps --max-old-space-size=384"

# Copy pre-built production dependencies and application sources
COPY --chown=node:node --from=dependencies /app/node_modules ./node_modules
COPY --chown=node:node package*.json ./
COPY --chown=node:node src/ ./src/

# Security: Drop all privileges and run as non-root 'node' user
USER node

# Expose internal API port
EXPOSE 3001

# Container healthcheck for orchestrators (Kubernetes / Docker Swarm / ECS)
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD wget --no-verbose --tries=1 --spider http://localhost:3001/health/live || exit 1

CMD ["node", "src/bootstrap.js"]
