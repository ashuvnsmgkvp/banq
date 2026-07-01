# ─────────────────────────────────────────────────────────────────────────────
# BanquetPro Web Admin — React + Vite Multi-Stage Dockerfile
# ─────────────────────────────────────────────────────────────────────────────

ARG NODE_VERSION=20
ARG VITE_APP_ENV=production
ARG GIT_SHA=unknown

# ── Stage 1: Development ──────────────────────────────────────────────────────
FROM node:${NODE_VERSION}-alpine AS development
WORKDIR /app
ENV NODE_ENV=development
COPY package*.json ./
RUN npm ci
COPY . .
EXPOSE 8080
CMD ["npm", "run", "dev", "--", "--host", "0.0.0.0", "--port", "8080"]

# ── Stage 2: Builder ──────────────────────────────────────────────────────────
FROM node:${NODE_VERSION}-alpine AS builder
ARG VITE_APP_ENV
ARG GIT_SHA
WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY . .
ENV VITE_GIT_SHA=${GIT_SHA}
ENV VITE_APP_ENV=${VITE_APP_ENV}
RUN npm run build

# ── Stage 3: Production (served via nginx) ────────────────────────────────────
FROM nginx:alpine AS production
ARG GIT_SHA
ARG VITE_APP_ENV
LABEL org.opencontainers.image.revision="${GIT_SHA}" \
      org.opencontainers.image.environment="${VITE_APP_ENV}" \
      org.opencontainers.image.title="banquetpro-web-admin"

COPY --from=builder /app/dist /usr/share/nginx/html
COPY nginx.conf /etc/nginx/conf.d/default.conf

EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD wget -qO- http://localhost:8080/ || exit 1

CMD ["nginx", "-g", "daemon off;"]
