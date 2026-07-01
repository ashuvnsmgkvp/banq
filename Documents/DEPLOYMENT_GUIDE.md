# BanquetPro — Deployment Guide

**Version:** 1.0
**Environments:** Local → Testing → UAT → Production

---

## Environment Overview

| Environment | Branch    | Server              | URL                          | Deployed By         |
|-------------|-----------|---------------------|------------------------------|---------------------|
| Local       | `feature/*` | Developer machine | `http://localhost`           | Manual (`make up`)  |
| Testing     | `develop` | testing-server      | `https://testing.banquetpro.com` | Auto (push to develop) |
| UAT         | `uat`     | uat-server          | `https://uat.banquetpro.com` | Auto (push to uat)  |
| Production  | `main`    | prod-server         | `https://app.banquetpro.com` | Manual approval + auto |

---

## Prerequisites

Install these on all servers:

```bash
# Docker Engine 26+
curl -fsSL https://get.docker.com | sh
sudo usermod -aG docker $USER

# Docker Compose plugin
sudo apt-get install docker-compose-plugin

# Git
sudo apt-get install git

# Make
sudo apt-get install make
```

---

## 1. Local Development Setup

```bash
# 1. Clone the repository
git clone <repo-url> banquetpro
cd banquetpro

# 2. Switch to develop branch
git checkout develop

# 3. Create your local .env
cp .env.example .env
# Edit .env — change all CHANGE_ME_* values

# 4. Start all services
make up

# 5. Run migrations and seed data
make migrate
make seed

# 6. Verify health
curl http://localhost:3000/health
```

### Local service URLs

| Service          | URL                             |
|------------------|---------------------------------|
| API Gateway      | http://localhost:3000           |
| Web Admin        | http://localhost:8080           |
| MinIO Console    | http://localhost:9001           |
| RabbitMQ Mgmt    | http://localhost:15672          |
| Prometheus       | http://localhost:9090           |
| Grafana          | http://localhost:3001           |
| Kibana           | http://localhost:5601           |

---

## 2. Testing Environment Setup

### First-Time Server Setup

```bash
# On testing server (do once)
sudo mkdir -p /opt/banquetpro
sudo chown deploy:deploy /opt/banquetpro
cd /opt/banquetpro

git init
git remote add origin <repo-url>
git fetch origin develop
git checkout FETCH_HEAD -- docker-compose.yml docker-compose.testing.yml infrastructure/ Makefile

# Create environment file (use secrets from vault)
nano .env   # Fill in from .env.testing.example

# Create data directories
mkdir -p .docker-volumes/{postgres,redis,rabbitmq,elasticsearch,minio}
```

### Manual Deployment (Testing)

```bash
cd /opt/banquetpro

# Pull latest compose files
git fetch origin develop
git checkout origin/develop -- docker-compose.yml docker-compose.testing.yml infrastructure/

# Update image tag
export IMAGE_TAG=testing-<git-sha>
export REGISTRY=ghcr.io/banquetpro

# Pull images
docker compose -f docker-compose.yml -f docker-compose.testing.yml pull

# Run migrations
docker compose -f docker-compose.yml -f docker-compose.testing.yml run --rm api-gateway npm run migration:run

# Deploy
docker compose -f docker-compose.yml -f docker-compose.testing.yml up -d --remove-orphans

# Verify
curl -sf http://localhost:3000/health && echo "OK"
```

### Automated Deployment
Push to `develop` branch triggers `.github/workflows/cd-testing.yml` automatically.

---

## 3. UAT Environment Setup

UAT uses SSL. Ensure SSL certificates are set up on the server before first deploy.

### SSL Certificate (Let's Encrypt)

```bash
sudo apt-get install certbot
sudo certbot certonly --standalone -d uat.banquetpro.com
# Certificates at: /etc/letsencrypt/live/uat.banquetpro.com/
```

### First-Time Server Setup (UAT)

Same as Testing server setup but use:
- Branch: `uat`
- Compose file: `docker-compose.uat.yml`
- Environment file from `.env.uat.example`
- Nginx config: `nginx.uat.conf`

### Seeding UAT Data

```bash
# UAT uses anonymized production-like data
cd /opt/banquetpro
docker compose -f docker-compose.yml -f docker-compose.uat.yml exec api-gateway \
  npm run seed:uat
```

---

## 4. Production Environment Setup

### Infrastructure Requirements (Production)

| Component    | Recommended                                    | Minimum             |
|--------------|------------------------------------------------|---------------------|
| App servers  | 2× AWS EC2 t3.large (2 vCPU, 8 GB RAM)        | 1× t3.medium        |
| Database     | AWS RDS PostgreSQL 16 db.t3.medium Multi-AZ    | db.t3.small         |
| Cache        | AWS ElastiCache Redis 7 cache.t3.micro         | same                |
| Load balancer | AWS ALB                                       | nginx on app server |
| Storage      | AWS S3 with versioning + lifecycle             | MinIO on server     |
| Domain       | Route 53 with health checks                   | any DNS             |

### SSL (Production)

```bash
sudo certbot certonly --standalone -d app.banquetpro.com
# Auto-renewal via cron: 0 12 * * * certbot renew --quiet
```

### Production Deployment

Production **only deploys via GitHub Actions** after merge to `main` with two approvals.

Manual emergency deploy (break-glass):
```bash
cd /opt/banquetpro
export IMAGE_TAG=v1.2.0
export REGISTRY=ghcr.io/banquetpro
docker compose -f docker-compose.yml -f docker-compose.production.yml pull
docker compose -f docker-compose.yml -f docker-compose.production.yml run --rm api-gateway npm run migration:run
docker compose -f docker-compose.yml -f docker-compose.production.yml up -d --remove-orphans
```

### Rollback Procedure

```bash
# Find the previous working image tag from git history
git log --oneline --decorate main | head -5

# Set to previous tag and redeploy
export IMAGE_TAG=v1.1.3
docker compose -f docker-compose.yml -f docker-compose.production.yml up -d --no-build

# Rollback migration if needed (carefully)
docker compose -f docker-compose.yml -f docker-compose.production.yml run --rm api-gateway npm run migration:revert
```

---

## 5. GitHub Secrets Configuration

Configure these secrets in **GitHub → Settings → Secrets and Variables → Actions**:

### Repository Secrets (all environments)
```
SLACK_WEBHOOK_URL          — Slack deployment notifications
```

### Testing Environment Secrets
```
TESTING_SERVER_HOST         — IP or hostname of testing server
TESTING_SERVER_USER         — SSH user (e.g., deploy)
TESTING_SSH_PRIVATE_KEY     — Private key for SSH access
TESTING_ENV_FILE            — Full content of .env for testing
```

### UAT Environment Secrets
```
UAT_SERVER_HOST
UAT_SERVER_USER
UAT_SSH_PRIVATE_KEY
UAT_ENV_FILE
UAT_ADMIN_EMAIL             — For regression test login
UAT_ADMIN_PASSWORD          — For regression test login
```

### Production Environment Secrets
```
PRODUCTION_SERVER_HOST
PRODUCTION_SERVER_USER
PRODUCTION_SSH_PRIVATE_KEY
PRODUCTION_ENV_FILE
PRODUCTION_SMOKE_TEST_API_KEY
```

---

## 6. Database Migration Strategy

### Running Migrations
Migrations run automatically during deployment before containers start.

```bash
# Manual: run pending migrations
make migrate

# Manual: revert last migration
make migrate-revert

# Check migration status
docker compose exec api-gateway npx typeorm migration:show
```

### Migration Rules
1. All migrations must be **backward-compatible** — the old version must still work after the migration runs
2. Column renames require three steps: (1) add new column, (2) copy data + update code, (3) drop old column in next release
3. Never drop a column or table in the same release it was deprecated
4. Test migrations on a copy of production data before deploying

---

## 7. Monitoring After Deployment

After each deployment, verify:

1. **Health check:** `curl https://app.banquetpro.com/health`
2. **Error rate:** Check Grafana dashboard for spike in 5xx errors
3. **Response time:** P99 should remain < 1 second
4. **Queue depth:** RabbitMQ management — no queue depth > 100
5. **Database connections:** PostgreSQL active connections within normal range
6. **Log errors:** Kibana — filter `level:error` for last 15 minutes

Production monitoring window: **30 minutes after each deployment**.

---

## 8. Useful Commands

```bash
# View live logs
make logs

# View logs for specific service
make logs s=booking-service

# Enter a running container
make shell s=api-gateway

# Database shell
make db-shell

# Redis shell
make redis-shell

# Scale a service
make scale s=booking-service r=3

# Clean up and restart fresh (DESTROYS DATA — local only)
make clean && make up
```
