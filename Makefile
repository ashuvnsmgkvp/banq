# ─────────────────────────────────────────────────────────────────────────────
# BanquetPro — Makefile
# Simplifies common Docker Compose and development commands across environments
#
# Usage:
#   make up                    Start local dev environment
#   make env=testing up        Start testing environment
#   make env=uat up            Start UAT environment
#   make env=production up     Start production environment
# ─────────────────────────────────────────────────────────────────────────────

.PHONY: help up down restart logs ps build pull clean test lint migrate seed

# Default environment
env ?= local

# Compose file selection
ifeq ($(env),testing)
  COMPOSE_FILES := -f docker-compose.yml -f docker-compose.testing.yml
  ENV_FILE      := .env.testing
else ifeq ($(env),uat)
  COMPOSE_FILES := -f docker-compose.yml -f docker-compose.uat.yml
  ENV_FILE      := .env.uat
else ifeq ($(env),production)
  COMPOSE_FILES := -f docker-compose.yml -f docker-compose.production.yml
  ENV_FILE      := .env.production
else
  COMPOSE_FILES := -f docker-compose.yml
  ENV_FILE      := .env
endif

DC := docker compose $(COMPOSE_FILES) --env-file $(ENV_FILE)

# ── Help ──────────────────────────────────────────────────────────────────────
help:
	@echo ""
	@echo "BanquetPro — Make Commands"
	@echo "────────────────────────────────────────────────────"
	@echo "  make up              Start all services (local dev)"
	@echo "  make down            Stop and remove containers"
	@echo "  make restart         Restart all services"
	@echo "  make logs            Tail logs from all services"
	@echo "  make logs s=booking  Tail logs from a specific service"
	@echo "  make ps              Show running containers"
	@echo "  make build           Build all images"
	@echo "  make pull            Pull latest base images"
	@echo "  make clean           Remove containers, volumes, networks"
	@echo ""
	@echo "  make migrate         Run database migrations"
	@echo "  make seed            Seed development data"
	@echo "  make test            Run unit + integration tests"
	@echo "  make test-e2e        Run end-to-end tests"
	@echo "  make lint            Run linter across all services"
	@echo ""
	@echo "  make env=testing up  Start testing environment"
	@echo "  make env=uat up      Start UAT environment"
	@echo ""

# ── Core Commands ─────────────────────────────────────────────────────────────
up:
	@echo "Starting BanquetPro [$(env)] ..."
	$(DC) up -d
	@echo ""
	@echo "Services started:"
	@echo "  API Gateway   → http://localhost:3000"
	@echo "  Web Admin     → http://localhost:8080"
	@echo "  MinIO         → http://localhost:9001"
	@echo "  RabbitMQ      → http://localhost:15672"
	@echo "  Grafana       → http://localhost:3001"
	@echo "  Kibana        → http://localhost:5601"

down:
	$(DC) down

restart:
	$(DC) restart

# ── Logs ──────────────────────────────────────────────────────────────────────
logs:
ifdef s
	$(DC) logs -f $(s)
else
	$(DC) logs -f
endif

# ── Status ────────────────────────────────────────────────────────────────────
ps:
	$(DC) ps

# ── Build ─────────────────────────────────────────────────────────────────────
build:
	$(DC) build --parallel

build-no-cache:
	$(DC) build --no-cache --parallel

pull:
	$(DC) pull

# ── Cleanup ───────────────────────────────────────────────────────────────────
clean:
	@echo "WARNING: This will remove all containers, networks, and volumes!"
	@read -p "Are you sure? [y/N] " confirm; \
	if [ "$$confirm" = "y" ]; then \
		$(DC) down -v --remove-orphans; \
	fi

clean-images:
	docker image prune -f

# ── Database ──────────────────────────────────────────────────────────────────
migrate:
	$(DC) exec api-gateway npx nestjs-command migration:run

migrate-revert:
	$(DC) exec api-gateway npx nestjs-command migration:revert

seed:
	$(DC) exec api-gateway npx nestjs-command seed:run

db-shell:
	$(DC) exec postgres psql -U banquetpro -d banquetpro

redis-shell:
	$(DC) exec redis redis-cli -a $$REDIS_PASSWORD

# ── Testing ───────────────────────────────────────────────────────────────────
test:
	$(DC) exec api-gateway npm run test

test-watch:
	$(DC) exec api-gateway npm run test:watch

test-cov:
	$(DC) exec api-gateway npm run test:cov

test-e2e:
	$(DC) exec api-gateway npm run test:e2e

# ── Code Quality ──────────────────────────────────────────────────────────────
lint:
	$(DC) exec api-gateway npm run lint

format:
	$(DC) exec api-gateway npm run format

# ── Service Management ────────────────────────────────────────────────────────
shell:
ifdef s
	$(DC) exec $(s) sh
else
	@echo "Usage: make shell s=<service-name>"
endif

scale:
	@echo "Usage: make scale s=booking-service r=3"
ifdef s
	$(DC) up -d --scale $(s)=$(r)
endif
