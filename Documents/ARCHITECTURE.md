# BanquetPro — System Architecture Document

**Version:** 1.0
**Status:** Approved
**Last Updated:** 2026-07-01

---

## 1. Architecture Overview

BanquetPro is a **cloud-native, multi-tenant SaaS** platform built in two phases:

- **Phase 1 (MVP):** Modular Monolith using NestJS with clearly separated domain modules. All modules share one database but with separate PostgreSQL schemas per domain. Deployed as Docker containers.
- **Phase 2:** Progressive extraction of high-traffic domains (Booking, Finance, Identity) into independent microservices as load justifies it. Orchestrated by Kubernetes.

This design avoids premature microservice complexity while keeping module boundaries clean enough for future extraction.

---

## 2. High-Level Architecture Diagram

```
┌──────────────────────────────────────────────────────────────────────────┐
│                            INTERNET                                       │
└────────────────────────────┬─────────────────────────────────────────────┘
                             │
                    ┌────────▼────────┐
                    │  Load Balancer  │  (AWS ALB / Azure LB)
                    └────────┬────────┘
                             │
                    ┌────────▼────────┐
                    │   API Gateway   │  (NestJS, port 3000)
                    │  Rate Limiting  │  JWT Validation
                    │  Routing        │  Tenant Resolution
                    └────────┬────────┘
                             │
         ┌───────────────────┼────────────────────┐
         │                   │                    │
┌────────▼──────┐  ┌─────────▼──────┐  ┌─────────▼──────┐
│  Identity     │  │  Tenant        │  │  CRM           │
│  Service      │  │  Service       │  │  Service       │
│  :3001        │  │  :3002         │  │  :3003         │
└───────────────┘  └────────────────┘  └────────────────┘
         │
┌────────▼──────┐  ┌────────────────┐  ┌────────────────┐
│  Booking      │  │  Event Ops     │  │  Staff         │
│  Service      │  │  Service       │  │  Service       │
│  :3004        │  │  :3005         │  │  :3006         │
└───────────────┘  └────────────────┘  └────────────────┘
         │
┌────────▼──────┐  ┌────────────────┐  ┌────────────────┐
│  Inventory    │  │  Kitchen       │  │  Finance       │
│  Service      │  │  Service       │  │  Service       │
│  :3007        │  │  :3008         │  │  :3009         │
└───────────────┘  └────────────────┘  └────────────────┘
         │
┌────────▼──────┐  ┌────────────────┐  ┌────────────────┐
│  Workflow     │  │  Notification  │  │  Reporting     │
│  Service      │  │  Service       │  │  Service       │
│  :3010        │  │  :3011         │  │  :3012         │
└───────────────┘  └────────────────┘  └────────────────┘
         │
┌────────▼──────┐  ┌────────────────┐
│  AI Service   │  │  File Service  │
│  :3013        │  │  :3014         │
└───────────────┘  └────────────────┘
         │
┌────────────────────────────────────────────────────────┐
│                  Data Layer                             │
│  PostgreSQL 16   Redis 7   RabbitMQ 3   Elasticsearch  │
│  (Primary DB)    (Cache)   (Async Msg)  (Search)        │
│                                         MinIO / S3      │
└────────────────────────────────────────────────────────┘
```

---

## 3. Multi-Tenant Architecture

Every paying customer is a **Tenant**. Tenants are isolated using a **shared database, separate schema** strategy.

### Tenant Hierarchy
```
Platform (Super Admin)
└── Tenant (Company/Client)
    ├── Region
    │   └── City
    │       └── Banquet (Property)
    │           └── Hall
    └── Users (with roles and permissions)
```

### Isolation Model

| Concern         | Approach                                                      |
|-----------------|---------------------------------------------------------------|
| Data isolation  | Row-level with `tenant_id` column + RLS policies in PostgreSQL |
| Schema isolation | Separate PostgreSQL schema per domain: `booking.bookings`, `crm.customers` |
| Auth            | JWT contains `tenant_id`; all queries scoped to it           |
| Storage         | Separate MinIO/S3 bucket prefix per tenant                   |
| Cache           | Redis key prefix: `tenant:{id}:{key}`                        |
| Queue           | RabbitMQ virtual hosts or per-tenant exchange prefixes        |

### Tenant Resolution
1. API Gateway extracts `tenant_id` from the JWT
2. Sets PostgreSQL session variable `app.current_tenant_id`
3. All queries use `WHERE tenant_id = current_tenant_id()`

---

## 4. Service Responsibilities

| Service              | Port  | Responsibility                                              |
|----------------------|-------|--------------------------------------------------------------|
| API Gateway          | 3000  | Auth verification, routing, rate limiting, WebSocket hub    |
| Identity Service     | 3001  | Users, roles, permissions, SSO, MFA, session management     |
| Tenant Service       | 3002  | Tenant provisioning, subscription, branding, feature flags  |
| CRM Service          | 3003  | Customers, leads, enquiries, communication history          |
| Booking Service      | 3004  | Hall availability, reservations, quotations, contracts      |
| Event Ops Service    | 3005  | Event planning, checklists, task management, timeline       |
| Staff Service        | 3006  | Employees, attendance, shifts, temp staff, vendors          |
| Inventory Service    | 3007  | Stock, issues, returns, consumption, transfers              |
| Kitchen Service      | 3008  | Menu planning, raw material estimation, cooking schedules   |
| Finance Service      | 3009  | Billing, payments, invoices, credit/debit notes, GST        |
| Workflow Service     | 3010  | Configurable approvals, business rules, escalations         |
| Notification Service | 3011  | Email, SMS, WhatsApp, push notification dispatch            |
| Reporting Service    | 3012  | Dashboards, analytics, report builder, export               |
| AI Service           | 3013  | Manpower estimation, pricing, forecasting, chatbot          |
| File Service         | 3014  | File upload, versioning, access control, metadata           |

---

## 5. Data Architecture

### Primary Database (PostgreSQL 16)
- Each service domain owns a separate PostgreSQL schema
- Cross-schema queries allowed within Phase 1 monolith
- Row-level security enforced via `tenant_id`
- Soft delete everywhere (`deleted_at TIMESTAMPTZ`)
- Audit log in dedicated `audit` schema

### Caching (Redis 7)
```
tenant:{id}:user:{uid}:session         → JWT session data (TTL: refresh expiry)
tenant:{id}:hall:{hid}:availability    → Hall availability bitmap (TTL: 5 min)
tenant:{id}:dashboard:{role}           → Dashboard widget data (TTL: 2 min)
tenant:{id}:menu:{mid}                 → Menu details (TTL: 1 hour)
rate_limit:{ip}:{endpoint}             → Rate limiting counter (TTL: 1 min)
```

### Message Queue (RabbitMQ 3)
Async events published between services:

| Exchange              | Routing Key                   | Consumer              |
|-----------------------|-------------------------------|-----------------------|
| `booking.events`      | `booking.confirmed`           | Notification, Kitchen, Staff |
| `booking.events`      | `booking.cancelled`           | Notification, Finance |
| `payment.events`      | `payment.received`            | Finance, Notification |
| `staff.events`        | `staff.assigned`              | Notification          |
| `event.events`        | `event.checklist.completed`   | Reporting             |

### Search (Elasticsearch 8)
Indexed entities: Customers, Bookings, Invoices, Staff, Menus, Products

### Object Storage (MinIO / AWS S3)
```
Buckets:
  banquetpro-documents    → Agreements, ID proofs, contracts
  banquetpro-media        → Hall images, event photos, videos
  banquetpro-invoices     → Generated PDF invoices
  banquetpro-exports      → Report exports (Excel, PDF, CSV)
```

---

## 6. Security Architecture

See [SECURITY.md](SECURITY.md) for the full security specification.

### Auth Flow
```
Client → POST /api/auth/login
       → Identity Service validates credentials
       → Returns { access_token (15m JWT), refresh_token (7d JWT) }
       → Client stores access_token in memory, refresh_token in httpOnly cookie
       → All subsequent requests: Authorization: Bearer <access_token>
       → API Gateway validates JWT, extracts tenant_id + user_id + roles
       → Sets tenant context in DB session
```

### RBAC
Permissions are checked at two levels:
1. **Module level** — can the user see/access this module?
2. **Feature level** — can the user perform this specific action?

Permissions are cached in Redis per user session and invalidated on role change.

---

## 7. Real-Time Architecture (Socket.IO)

Real-time updates delivered via Socket.IO connected to the API Gateway:

- Booking status changes → connected sales/reception clients
- Payment received → accounts dashboard
- Kitchen status updates → captain app
- Attendance marking → HR dashboard
- New notifications → all connected clients

Room naming: `tenant:{id}:hall:{id}`, `tenant:{id}:event:{id}`, `tenant:{id}:user:{id}`

---

## 8. Deployment Architecture

### Phase 1: Docker Compose (per environment)
```
Testing:    develop branch → GitHub Actions → Docker Compose on testing server
UAT:        uat branch     → GitHub Actions → Docker Compose on UAT server
Production: main branch    → GitHub Actions (approval gate) → Docker Compose on prod server
```

### Phase 2: Kubernetes
Each service gets a Deployment, Service, and HorizontalPodAutoscaler.
Configurations under `infrastructure/kubernetes/{environment}/`.

---

## 9. Performance Targets

| Metric                    | Target         |
|---------------------------|----------------|
| Dashboard load time       | < 2 seconds    |
| Global search results     | < 500 ms       |
| Booking creation          | < 3 seconds    |
| API P99 response time     | < 1 second     |
| Concurrent users          | 10,000+        |
| Annual bookings           | 1,000,000+     |
| Uptime SLA                | 99.9%          |
| RTO (Recovery Time)       | < 1 hour       |
| RPO (Recovery Point)      | < 15 minutes   |

---

## 10. Observability Stack

| Layer     | Tool                          | Purpose                              |
|-----------|-------------------------------|--------------------------------------|
| Metrics   | Prometheus + Grafana          | Service health, resource utilization |
| Logging   | ELK Stack                     | Centralized structured logs          |
| Tracing   | OpenTelemetry + Jaeger        | Distributed request tracing          |
| Alerts    | Grafana Alerting              | Slack/email alerts for anomalies     |
| APM       | Sentry                        | Error tracking, performance profiling |
| Uptime    | Prometheus Blackbox Exporter  | External endpoint monitoring         |

---

## 11. Disaster Recovery

- **Database:** Automated daily backups to S3 with 30-day retention. Point-in-time recovery enabled on RDS.
- **Files:** S3 versioning + cross-region replication in production.
- **Deployment:** Rollback to previous image tag via `make rollback env=production`.
- **Runbook:** See [RUNBOOK.md](RUNBOOK.md).
