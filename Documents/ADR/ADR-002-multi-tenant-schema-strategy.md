# ADR-002: Multi-Tenant Strategy — Shared DB, Separate Schemas, Row-Level tenant_id

**Status:** Accepted
**Date:** 2026-07-01

---

## Context

Multi-tenancy can be implemented three ways:
1. **Separate database per tenant** — strongest isolation, expensive
2. **Shared database, separate schema per tenant** — medium isolation, manageable at scale
3. **Shared database, shared schema, row-level `tenant_id`** — simplest, cheapest, requires diligent enforcement

## Decision

**Use: Shared database + separate schema per domain + row-level `tenant_id` column on every table.**

Specifically:
- Schemas are per domain (not per tenant): `booking`, `crm`, `finance` etc.
- Every table in every schema has a `tenant_id UUID NOT NULL` column
- PostgreSQL Row-Level Security (RLS) policies enforce isolation at DB level
- Application layer sets `app.current_tenant_id` per connection via session variable
- Redis cache keys prefixed with `tenant:{id}:`

## Rationale

Separate database per tenant was rejected because:
- Connection pool explosion (1 pool per tenant × N tenants = unsustainable)
- Schema migrations must run across all tenant DBs (operational nightmare)
- Cross-tenant analytics (platform admin needs) becomes impossible

Separate schema per tenant was rejected because:
- PostgreSQL struggles beyond ~1000 schemas efficiently
- Schema migration requires running per-tenant (still operational overhead)

Row-level tenant_id is chosen because:
- Single migration run, all tenants benefit instantly
- Scales to thousands of tenants
- RLS provides DB-level safety net even if application makes a bug

## Risk Mitigation

**Risk:** Developer forgets `tenant_id` in a query → cross-tenant data leak.
**Mitigation:**
- TypeORM base entity class automatically injects `tenant_id` from context
- RLS policy as a backstop: any query without `SET app.current_tenant_id` returns 0 rows
- Integration test MT-I-001 through MT-I-004 test isolation on every CI run
- Code review checklist item: "All new queries include tenant_id scope?"

## Consequences

### Positive
- Zero operational overhead for new tenant onboarding
- Single set of migrations
- Platform admin can aggregate across tenants via superuser role

### Negative
- A query bug could theoretically return cross-tenant data if RLS misconfigured
- Shared DB means one tenant's heavy queries can impact others (mitigated via connection pooling + query timeout per tenant)
