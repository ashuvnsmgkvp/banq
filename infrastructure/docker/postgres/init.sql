-- ─────────────────────────────────────────────────────────────────────────────
-- BanquetPro — PostgreSQL Initialization Script
-- Runs once on first container startup (postgres docker-entrypoint-initdb.d)
-- ─────────────────────────────────────────────────────────────────────────────

-- Enable required extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS "pg_trgm";       -- trigram search
CREATE EXTENSION IF NOT EXISTS "btree_gin";     -- GIN indexes for composite queries
CREATE EXTENSION IF NOT EXISTS "unaccent";      -- search without accents (for names)

-- ── Schemas (one per service for clean module isolation) ─────────────────────
CREATE SCHEMA IF NOT EXISTS identity;
CREATE SCHEMA IF NOT EXISTS tenant;
CREATE SCHEMA IF NOT EXISTS crm;
CREATE SCHEMA IF NOT EXISTS booking;
CREATE SCHEMA IF NOT EXISTS event_ops;
CREATE SCHEMA IF NOT EXISTS staff;
CREATE SCHEMA IF NOT EXISTS inventory;
CREATE SCHEMA IF NOT EXISTS kitchen;
CREATE SCHEMA IF NOT EXISTS finance;
CREATE SCHEMA IF NOT EXISTS workflow;
CREATE SCHEMA IF NOT EXISTS notification;
CREATE SCHEMA IF NOT EXISTS reporting;
CREATE SCHEMA IF NOT EXISTS file_store;
CREATE SCHEMA IF NOT EXISTS audit;

-- ── Audit log table (shared across all schemas) ───────────────────────────────
CREATE TABLE IF NOT EXISTS audit.audit_log (
    id              UUID        DEFAULT uuid_generate_v4() PRIMARY KEY,
    tenant_id       UUID        NOT NULL,
    user_id         UUID,
    action          VARCHAR(50) NOT NULL,   -- CREATE, UPDATE, DELETE, VIEW, APPROVE, REJECT
    resource_type   VARCHAR(100) NOT NULL,  -- Booking, Invoice, Staff, etc.
    resource_id     UUID,
    old_value       JSONB,
    new_value       JSONB,
    ip_address      INET,
    user_agent      TEXT,
    device_type     VARCHAR(50),
    location        VARCHAR(200),
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_audit_tenant_id    ON audit.audit_log (tenant_id);
CREATE INDEX IF NOT EXISTS idx_audit_user_id      ON audit.audit_log (user_id);
CREATE INDEX IF NOT EXISTS idx_audit_resource     ON audit.audit_log (resource_type, resource_id);
CREATE INDEX IF NOT EXISTS idx_audit_created_at   ON audit.audit_log (created_at DESC);

-- ── Tenant table (core multi-tenancy) ────────────────────────────────────────
CREATE TABLE IF NOT EXISTS tenant.tenants (
    id              UUID        DEFAULT uuid_generate_v4() PRIMARY KEY,
    name            VARCHAR(200) NOT NULL,
    slug            VARCHAR(100) UNIQUE NOT NULL,
    plan            VARCHAR(50)  DEFAULT 'trial',   -- trial, starter, pro, enterprise
    status          VARCHAR(20)  DEFAULT 'active',  -- active, suspended, terminated
    settings        JSONB        DEFAULT '{}',
    branding        JSONB        DEFAULT '{}',       -- logo, colors, domain
    trial_ends_at   TIMESTAMPTZ,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_tenants_slug   ON tenant.tenants (slug);
CREATE INDEX IF NOT EXISTS idx_tenants_status ON tenant.tenants (status);

-- ── Row-Level Security helper function ────────────────────────────────────────
-- Called in application layer to set the tenant context for each request
CREATE OR REPLACE FUNCTION set_tenant_id(p_tenant_id UUID)
RETURNS VOID AS $$
BEGIN
    PERFORM set_config('app.current_tenant_id', p_tenant_id::text, true);
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION current_tenant_id()
RETURNS UUID AS $$
BEGIN
    RETURN current_setting('app.current_tenant_id', true)::UUID;
EXCEPTION
    WHEN OTHERS THEN
        RETURN NULL;
END;
$$ LANGUAGE plpgsql STABLE;

-- ── Updated_at trigger function ───────────────────────────────────────────────
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- ── Soft delete support ───────────────────────────────────────────────────────
-- Add deleted_at to any table to enable soft delete
-- Application should always filter WHERE deleted_at IS NULL

COMMENT ON SCHEMA identity   IS 'Authentication, users, roles, permissions';
COMMENT ON SCHEMA tenant     IS 'Tenant provisioning, settings, subscription';
COMMENT ON SCHEMA crm        IS 'Customers, leads, communication history';
COMMENT ON SCHEMA booking    IS 'Hall reservations, quotations, contracts';
COMMENT ON SCHEMA event_ops  IS 'Event planning, checklists, task management';
COMMENT ON SCHEMA staff      IS 'Employees, attendance, shifts, temporary staff';
COMMENT ON SCHEMA inventory  IS 'Stock management, issues, returns, consumption';
COMMENT ON SCHEMA kitchen    IS 'Menu planning, raw material estimation, food prep';
COMMENT ON SCHEMA finance    IS 'Billing, payments, invoices, accounting';
COMMENT ON SCHEMA workflow   IS 'Configurable approvals and business rules';
COMMENT ON SCHEMA notification IS 'Email, SMS, WhatsApp, push notification logs';
COMMENT ON SCHEMA reporting  IS 'Materialized views and report caches';
COMMENT ON SCHEMA file_store IS 'File metadata, versions, access permissions';
COMMENT ON SCHEMA audit      IS 'Immutable audit trail for all entity changes';
