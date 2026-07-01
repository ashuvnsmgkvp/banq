# Changelog

All notable changes to BanquetPro are documented here.

Format follows [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).
Versioning follows [Semantic Versioning](https://semver.org/).

---

## [Unreleased]

### Added
- Initial project scaffolding and repository setup
- Docker Compose environment configuration (Local, Testing, UAT, Production)
- GitHub Actions CI/CD pipelines
- Complete documentation suite (ARCHITECTURE, DATABASE_SCHEMA, API_SPEC, DEPLOYMENT_GUIDE, SECURITY, TEST_PLAN, RUNBOOK)
- Architecture Decision Records (ADR-001, ADR-002, ADR-003)
- Git branching strategy and contribution guidelines
- Microservice directory scaffold (15 services)

---

## [1.0.0] — Planned: Phase 1 MVP

### Scope
Modular Monolith with core booking and operations modules.

### Modules
- [ ] Identity & Authentication (JWT, RBAC, 2FA)
- [ ] Tenant Provisioning (multi-tenant schema isolation)
- [ ] Banquet & Hall Master Data
- [ ] Menu & Decoration Master
- [ ] CRM (Customers, Leads, Communication)
- [ ] Booking Wizard (6-step: Customer → Event → Hall → Menu → Decoration → Payment)
- [ ] Calendar (Google Calendar-style, drag & drop)
- [ ] Quotation & PDF Generation
- [ ] Payment Management (advance, partial, final, refund)
- [ ] Event Operations & Checklist
- [ ] Basic Reporting Dashboard
- [ ] Email / SMS Notifications
- [ ] Web Admin (React + TypeScript)

---

## [1.1.0] — Planned: Phase 2 Operations

### Scope
Add operational modules.

### Modules
- [ ] Staff & HR Management (attendance, leave, payroll)
- [ ] Temporary Staff & Vendor Management
- [ ] Inventory Management (stock, issue, return, consumption)
- [ ] Kitchen Planning (food prep sheets, raw material estimation)
- [ ] Housekeeping & Maintenance
- [ ] Purchase Management (PR → PO → GRN → Invoice → Payment)
- [ ] WhatsApp Business API integration
- [ ] Flutter Mobile App (Captain & Manager views)
- [ ] Offline mobile sync

---

## [1.2.0] — Planned: Phase 3 Finance & Analytics

### Modules
- [ ] Full Finance Module (billing, credit/debit notes, GST)
- [ ] Tally integration
- [ ] Microsoft Dynamics 365 Business Central integration
- [ ] Advanced Reporting (self-service report builder)
- [ ] Customer Portal (booking, payment, invoice, feedback)
- [ ] Configurable Workflow Engine (multi-level approvals)
- [ ] Biometric Attendance integration
- [ ] QR Code check-in

---

## [2.0.0] — Planned: Phase 4 AI & Scale

### Modules
- [ ] Microservice migration (extract Identity, Booking, Finance to independent services)
- [ ] Kubernetes deployment
- [ ] AI Service (manpower estimation, pricing, revenue forecasting, chatbot)
- [ ] Elasticsearch-powered global search
- [ ] Real-time dashboard (Socket.IO)
- [ ] Dynamic pricing engine
- [ ] Customer repeat probability prediction
- [ ] Voice-enabled booking assistant
