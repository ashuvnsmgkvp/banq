# ─────────────────────────────────────────────────────────────────────────────
# BanquetPro — NestJS Service Multi-Stage Dockerfile
# Stages: base → development → builder → production
# ─────────────────────────────────────────────────────────────────────────────

ARG NODE_VERSION=20
ARG BUILD_ENV=production
ARG GIT_SHA=unknown

# ── Stage 1: Base ─────────────────────────────────────────────────────────────
FROM node:${NODE_VERSION}-alpine AS base
WORKDIR /app
RUN apk add --no-cache dumb-init
RUN addgroup -g 1001 -S nodejs && adduser -S nestjs -u 1001

# ── Stage 2: Dependencies ──────────────────────────────────────────────────────
FROM base AS deps
COPY package*.json ./
RUN npm ci --only=production && cp -r node_modules /tmp/prod_modules
RUN npm ci

# ── Stage 3: Development ──────────────────────────────────────────────────────
FROM base AS development
ENV NODE_ENV=development
COPY package*.json ./
RUN npm ci
COPY . .
EXPOSE 3000
CMD ["dumb-init", "npm", "run", "start:dev"]

# ── Stage 4: Builder ──────────────────────────────────────────────────────────
FROM base AS builder
COPY package*.json ./
COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN npm run build
RUN npm prune --production

# ── Stage 5: Production ───────────────────────────────────────────────────────
FROM base AS production
ENV NODE_ENV=production
ARG BUILD_ENV
ARG GIT_SHA
LABEL org.opencontainers.image.revision="${GIT_SHA}" \
      org.opencontainers.image.environment="${BUILD_ENV}" \
      org.opencontainers.image.title="banquetpro-api-gateway"

COPY --from=builder --chown=nestjs:nodejs /tmp/prod_modules ./node_modules
COPY --from=builder --chown=nestjs:nodejs /app/dist ./dist

USER nestjs
EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
  CMD wget -qO- http://localhost:3000/health || exit 1

CMD ["dumb-init", "node", "dist/main.js"]
