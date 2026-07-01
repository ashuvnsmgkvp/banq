# BanquetPro SaaS

> Multi-Tenant, Multi-Location Banquet & Event Management Platform

A cloud-native SaaS ERP for banquet businesses — managing bookings, events, staff, inventory, kitchen, finance, CRM, and operations across multiple properties from one centralized platform.

---

## Table of Contents

- [Overview](#overview)
- [Architecture](#architecture)
- [Tech Stack](#tech-stack)
- [Getting Started](#getting-started)
- [Environment Setup](#environment-setup)
- [Deployment](#deployment)
- [Documentation](#documentation)
- [Contributing](#contributing)

---

## Overview

BanquetPro supports:

- **Multi-Tenant SaaS** — each client is an isolated tenant with their own users, data, branding, and workflows
- **Multi-Property** — manage multiple banquet halls across cities under one account
- **End-to-End Lifecycle** — customer enquiry → quotation → booking → event execution → billing → feedback
- **Mobile-First Operations** — captains, supervisors, and staff work from Flutter mobile app offline-capable
- **Role-Based Access** — 14 configurable roles from Super Admin to Customer portal

---

## Architecture

**Phase 1:** Modular Monolith (NestJS monorepo with domain modules)
**Phase 2:** Microservices (extract high-traffic domains to independent services)

```
Internet → Load Balancer → API Gateway → Services → PostgreSQL / Redis / RabbitMQ
```

See [Documents/ARCHITECTURE.md](Documents/ARCHITECTURE.md) for the full architecture document.

---

## Tech Stack

| Layer          | Technology                                      |
|----------------|-------------------------------------------------|
| Frontend       | React 18 + TypeScript + Tailwind CSS + ShadCN UI |
| Mobile         | Flutter 3 (Android & iOS)                       |
| Backend        | NestJS (Node.js) — Modular Monolith Phase 1     |
| Database       | PostgreSQL 16                                   |
| Cache          | Redis 7                                         |
| Search         | Elasticsearch 8 / OpenSearch                   |
| Queue          | RabbitMQ 3                                      |
| Storage        | MinIO (local) / AWS S3 (cloud)                  |
| Auth           | JWT + OAuth2 (Keycloak compatible)              |
| Monitoring     | Prometheus + Grafana                            |
| Logging        | ELK Stack (Elasticsearch + Logstash + Kibana)   |
| Containerization | Docker + Docker Compose                       |
| Orchestration  | Kubernetes (K8s)                                |
| CI/CD          | GitHub Actions                                  |
| Infrastructure | AWS / Azure                                     |

---

## Getting Started

### Prerequisites

- Docker Desktop 24+
- Docker Compose 2.20+
- Git 2.40+
- Node.js 20 LTS (for local dev without Docker)
- Flutter 3.x (for mobile development)

### Quick Start (Local Development)

```bash
# Clone the repository
git clone <repo-url> banquetpro
cd banquetpro

# Copy environment file
cp .env.example .env

# Start all services
make up

# Or manually with docker-compose
docker compose up -d

# View logs
make logs

# Stop services
make down
```

The API Gateway will be available at `http://localhost:3000`
The Admin UI will be available at `http://localhost:8080`
MinIO Console at `http://localhost:9001`
RabbitMQ Management at `http://localhost:15672`
Kibana at `http://localhost:5601`

---

## Environment Setup

| Environment | Branch    | Purpose                            | URL Pattern              |
|-------------|-----------|-------------------------------------|--------------------------|
| Local       | `feature/*` | Individual developer environment  | `localhost`              |
| Testing     | `develop` | Integration testing, QA validation | `testing.banquetpro.com` |
| UAT         | `uat`     | Client acceptance testing          | `uat.banquetpro.com`     |
| Production  | `main`    | Live customer environment          | `app.banquetpro.com`     |

```bash
# Start Testing environment
make env=testing up

# Start UAT environment
make env=uat up
```

See [Documents/DEPLOYMENT_GUIDE.md](Documents/DEPLOYMENT_GUIDE.md) for full deployment instructions.

---

## Deployment

Deployments are fully automated via GitHub Actions:

| Trigger                        | Environment | Workflow                          |
|-------------------------------|-------------|-----------------------------------|
| Push to `develop`             | Testing     | `.github/workflows/cd-testing.yml` |
| Push to `uat`                 | UAT         | `.github/workflows/cd-uat.yml`    |
| Push to `main` (after approval) | Production | `.github/workflows/cd-production.yml` |

---

## Documentation

| Document                                                        | Description                             |
|-----------------------------------------------------------------|-----------------------------------------|
| [SRS.md](Documents/SRS.md)                                     | Business Requirements Document (BRD)    |
| [SDD.md](Documents/SDD.md)                                     | Software Architecture & System Design   |
| [ARCHITECTURE.md](Documents/ARCHITECTURE.md)                    | System Architecture (detailed)          |
| [DATABASE_SCHEMA.md](Documents/DATABASE_SCHEMA.md)             | Database schema & ERD                   |
| [API_SPEC.md](Documents/API_SPEC.md)                           | REST API specification                  |
| [DEPLOYMENT_GUIDE.md](Documents/DEPLOYMENT_GUIDE.md)           | Deployment guide for all environments   |
| [SECURITY.md](Documents/SECURITY.md)                           | Security policies and guidelines        |
| [TEST_PLAN.md](Documents/TEST_PLAN.md)                         | Test strategy and test plan             |
| [RUNBOOK.md](Documents/RUNBOOK.md)                             | Operations runbook                      |
| [BRANCHING_STRATEGY.md](Documents/BRANCHING_STRATEGY.md)       | Git branching and release strategy      |
| [ADR/](Documents/ADR/)                                          | Architecture Decision Records           |

---

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for the full contribution guide including:
- Branching strategy
- Commit message conventions
- Pull request process
- Code review guidelines

---

## License

Proprietary — All rights reserved. See [LICENSE](LICENSE).
