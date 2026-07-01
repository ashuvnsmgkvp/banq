# ADR-001: Start with Modular Monolith, Not Microservices

**Status:** Accepted
**Date:** 2026-07-01
**Deciders:** Architecture Team

---

## Context

BanquetPro needs to support 15 functional domains (Identity, Booking, CRM, Finance, etc.). We must decide: build as independent microservices from day one, or start as a modular monolith?

## Decision

**Phase 1 will be a NestJS modular monolith with schema-per-domain in PostgreSQL.**

Each domain is a NestJS module (`IdentityModule`, `BookingModule`, etc.) with strict internal boundaries — no module imports another module's repositories directly; all cross-domain communication happens via events or public module methods.

This keeps deployment simple (single `docker compose up`) while keeping module boundaries clean enough to extract individual services later.

## Consequences

### Positive
- Fast to build: one codebase, one deployment, shared DB connection pool
- Simpler debugging: all logs in one place, full stack traces
- Easier cross-domain transactions (needed for Booking → Finance → Inventory)
- Lower infrastructure cost during early stage

### Negative
- Services cannot be scaled independently (scale the whole monolith)
- A bug in one domain can crash all domains
- Tech debt if team grows and module boundaries are violated

### Mitigation
- ESLint rule to prevent cross-module repository imports
- Domain events via RabbitMQ for async cross-module communication (same as microservices)
- Schema-per-domain enables future extraction: move the NestJS module + its schema to a new service

## Phase 2 Extraction Plan

When a domain hits scale issues, extract it:
1. Create new independent NestJS service for the domain
2. Move its PostgreSQL schema to its own database
3. Replace direct module calls with REST/gRPC + RabbitMQ events
4. Update API Gateway routing

**Candidates for early extraction:** Identity (auth traffic), Booking (peak load), Finance (compliance isolation).
