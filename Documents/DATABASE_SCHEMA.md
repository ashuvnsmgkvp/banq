# BanquetPro — Database Schema Reference

**Version:** 1.0
**Database:** PostgreSQL 16
**Strategy:** Shared database, schema-per-domain, row-level tenant isolation

---

## Schema Map

```
banquetpro (database)
├── tenant          — Tenant provisioning, subscriptions, settings
├── identity        — Users, roles, permissions, sessions, MFA
├── crm             — Customers, leads, enquiries
├── booking         — Halls, bookings, quotations, packages
├── event_ops       — Event planning, checklists, timelines
├── staff           — Employees, attendance, temp staff, vendors
├── inventory       — Products, stock, transactions
├── kitchen         — Menus, food prep, raw materials
├── finance         — Invoices, payments, accounts
├── workflow        — Approval chains, instances
├── notification    — Templates, delivery logs
├── file_store      — File metadata, versions
└── audit           — Immutable change log
```

---

## Core Tables

### `tenant.tenants`
```sql
id              UUID PRIMARY KEY
name            VARCHAR(200) NOT NULL
slug            VARCHAR(100) UNIQUE NOT NULL
plan            VARCHAR(50) DEFAULT 'trial'     -- trial|starter|pro|enterprise
status          VARCHAR(20) DEFAULT 'active'    -- active|suspended|terminated
settings        JSONB DEFAULT '{}'
branding        JSONB DEFAULT '{}'              -- {logo, primary_color, domain}
trial_ends_at   TIMESTAMPTZ
created_at      TIMESTAMPTZ
updated_at      TIMESTAMPTZ
```

### `identity.users`
```sql
id              UUID PRIMARY KEY
tenant_id       UUID NOT NULL → tenant.tenants
email           VARCHAR(255) NOT NULL
mobile          VARCHAR(20)
password_hash   VARCHAR(255)
first_name      VARCHAR(100)
last_name       VARCHAR(100)
avatar_url      TEXT
is_active       BOOLEAN DEFAULT true
is_email_verified BOOLEAN DEFAULT false
mfa_enabled     BOOLEAN DEFAULT false
mfa_secret      VARCHAR(255)              -- encrypted
last_login_at   TIMESTAMPTZ
failed_attempts INTEGER DEFAULT 0
locked_until    TIMESTAMPTZ
deleted_at      TIMESTAMPTZ
created_at      TIMESTAMPTZ
updated_at      TIMESTAMPTZ

INDEX (tenant_id, email)
INDEX (tenant_id, mobile)
```

### `identity.roles`
```sql
id              UUID PRIMARY KEY
tenant_id       UUID NOT NULL
name            VARCHAR(100) NOT NULL    -- Manager, Captain, Accounts, etc.
description     TEXT
is_system       BOOLEAN DEFAULT false   -- system roles cannot be deleted
permissions     JSONB NOT NULL          -- {module: {action: boolean}}
created_at      TIMESTAMPTZ
```

### `identity.user_roles`
```sql
user_id         UUID → identity.users
role_id         UUID → identity.roles
banquet_id      UUID NULLABLE           -- scope to specific banquet
assigned_at     TIMESTAMPTZ
assigned_by     UUID → identity.users
PRIMARY KEY (user_id, role_id)
```

---

### `crm.customers`
```sql
id              UUID PRIMARY KEY
tenant_id       UUID NOT NULL
code            VARCHAR(20) UNIQUE
name            VARCHAR(200) NOT NULL
mobile          VARCHAR(20) NOT NULL
alt_mobile      VARCHAR(20)
email           VARCHAR(255)
address         TEXT
city            VARCHAR(100)
pincode         VARCHAR(10)
anniversary     DATE
birthday        DATE
lead_source     VARCHAR(50)   -- walkin|facebook|instagram|google|wedding_portal|reference|website
notes           TEXT
total_revenue   DECIMAL(14,2) DEFAULT 0
loyalty_points  INTEGER DEFAULT 0
deleted_at      TIMESTAMPTZ
created_at      TIMESTAMPTZ
updated_at      TIMESTAMPTZ

INDEX (tenant_id, mobile)
INDEX (tenant_id, name gin_trgm_ops)   -- fuzzy name search
```

---

### `booking.banquets`
```sql
id              UUID PRIMARY KEY
tenant_id       UUID NOT NULL
name            VARCHAR(200) NOT NULL
code            VARCHAR(20) NOT NULL
address         TEXT
city            VARCHAR(100)
state           VARCHAR(100)
gst_number      VARCHAR(20)
contact_name    VARCHAR(200)
contact_phone   VARCHAR(20)
contact_email   VARCHAR(255)
manager_user_id UUID → identity.users
latitude        DECIMAL(10,8)
longitude       DECIMAL(11,8)
status          VARCHAR(20) DEFAULT 'active'
deleted_at      TIMESTAMPTZ
created_at      TIMESTAMPTZ
updated_at      TIMESTAMPTZ
```

### `booking.halls`
```sql
id              UUID PRIMARY KEY
tenant_id       UUID NOT NULL
banquet_id      UUID NOT NULL → booking.banquets
name            VARCHAR(200) NOT NULL
capacity_min    INTEGER
capacity_max    INTEGER NOT NULL
floor           VARCHAR(50)
is_ac           BOOLEAN DEFAULT true
hall_type       VARCHAR(20)   -- indoor|outdoor
rental_per_slot DECIMAL(10,2)
security_deposit DECIMAL(10,2)
images          JSONB DEFAULT '[]'       -- [{url, caption, is_primary}]
amenities       JSONB DEFAULT '[]'
status          VARCHAR(20) DEFAULT 'active'
deleted_at      TIMESTAMPTZ
created_at      TIMESTAMPTZ
updated_at      TIMESTAMPTZ
```

### `booking.bookings`
```sql
id              UUID PRIMARY KEY
tenant_id       UUID NOT NULL
booking_number  VARCHAR(30) UNIQUE NOT NULL  -- BNQ-2024-00001
banquet_id      UUID → booking.banquets
hall_id         UUID → booking.halls
customer_id     UUID → crm.customers
event_type      VARCHAR(50)   -- wedding|reception|birthday|corporate|conference|…
event_date      DATE NOT NULL
time_slot       VARCHAR(20)   -- morning|afternoon|evening|fullday
start_time      TIME
end_time        TIME
guest_count_min INTEGER
guest_count_max INTEGER
status          VARCHAR(30) DEFAULT 'enquiry'
    -- enquiry|quotation_sent|negotiation|advance_paid|confirmed|kitchen_planning
    -- staff_planning|inventory_planning|in_progress|completed|cancelled

menu_id         UUID → kitchen.menus
decoration_package_id UUID
special_instructions TEXT

-- Financials (denormalized for fast access)
hall_rent       DECIMAL(12,2) DEFAULT 0
menu_amount     DECIMAL(12,2) DEFAULT 0
decoration_amount DECIMAL(12,2) DEFAULT 0
services_amount DECIMAL(12,2) DEFAULT 0
discount_amount DECIMAL(12,2) DEFAULT 0
tax_amount      DECIMAL(12,2) DEFAULT 0
total_amount    DECIMAL(12,2) DEFAULT 0
advance_paid    DECIMAL(12,2) DEFAULT 0
balance_due     DECIMAL(12,2) DEFAULT 0

cancelled_reason TEXT
cancelled_at    TIMESTAMPTZ
cancelled_by    UUID → identity.users

created_by      UUID → identity.users
deleted_at      TIMESTAMPTZ
created_at      TIMESTAMPTZ
updated_at      TIMESTAMPTZ

INDEX (tenant_id, hall_id, event_date)
INDEX (tenant_id, customer_id)
INDEX (tenant_id, status)
INDEX (tenant_id, event_date)
```

### `booking.quotations`
```sql
id              UUID PRIMARY KEY
tenant_id       UUID NOT NULL
booking_id      UUID NOT NULL → booking.bookings
version         INTEGER DEFAULT 1
line_items      JSONB NOT NULL    -- [{description, qty, rate, amount, tax}]
discount_type   VARCHAR(20)       -- percent|fixed
discount_value  DECIMAL(10,2)
notes           TEXT
valid_until     DATE
status          VARCHAR(20)       -- draft|sent|accepted|rejected|expired
sent_at         TIMESTAMPTZ
sent_by         UUID → identity.users
created_at      TIMESTAMPTZ
updated_at      TIMESTAMPTZ
```

---

### `finance.invoices`
```sql
id              UUID PRIMARY KEY
tenant_id       UUID NOT NULL
invoice_number  VARCHAR(30) UNIQUE NOT NULL
booking_id      UUID → booking.bookings
customer_id     UUID → crm.customers
type            VARCHAR(20)   -- invoice|credit_note|debit_note
status          VARCHAR(20)   -- draft|sent|paid|partial|overdue|cancelled
issue_date      DATE
due_date        DATE
line_items      JSONB NOT NULL
subtotal        DECIMAL(12,2)
discount_amount DECIMAL(12,2) DEFAULT 0
cgst_amount     DECIMAL(10,2) DEFAULT 0
sgst_amount     DECIMAL(10,2) DEFAULT 0
igst_amount     DECIMAL(10,2) DEFAULT 0
total_amount    DECIMAL(12,2) NOT NULL
amount_paid     DECIMAL(12,2) DEFAULT 0
amount_due      DECIMAL(12,2)
notes           TEXT
deleted_at      TIMESTAMPTZ
created_at      TIMESTAMPTZ
updated_at      TIMESTAMPTZ
```

### `finance.payments`
```sql
id              UUID PRIMARY KEY
tenant_id       UUID NOT NULL
invoice_id      UUID → finance.invoices
booking_id      UUID → booking.bookings
customer_id     UUID → crm.customers
amount          DECIMAL(12,2) NOT NULL
mode            VARCHAR(30)   -- cash|card|upi|bank_transfer|cheque|online
reference       VARCHAR(200)  -- UPI txn ID, cheque number, etc.
gateway         VARCHAR(50)   -- razorpay|paytm|manual
gateway_txn_id  VARCHAR(200)
payment_date    DATE NOT NULL
payment_type    VARCHAR(30)   -- advance|partial|final|refund
notes           TEXT
received_by     UUID → identity.users
created_at      TIMESTAMPTZ
updated_at      TIMESTAMPTZ
```

---

### `staff.employees`
```sql
id              UUID PRIMARY KEY
tenant_id       UUID NOT NULL
banquet_id      UUID → booking.banquets
employee_code   VARCHAR(20) NOT NULL
user_id         UUID NULLABLE → identity.users
first_name      VARCHAR(100)
last_name       VARCHAR(100)
mobile          VARCHAR(20)
email           VARCHAR(255)
department      VARCHAR(100)
designation     VARCHAR(100)
employee_type   VARCHAR(30)   -- permanent|contract
salary_type     VARCHAR(20)   -- monthly|daily|hourly
salary_amount   DECIMAL(10,2)
join_date       DATE
exit_date       DATE
shift           VARCHAR(20)   -- morning|afternoon|evening|night
weekly_off      VARCHAR(10)   -- sun|mon|tue|wed|thu|fri|sat
status          VARCHAR(20)   DEFAULT 'active'
documents       JSONB DEFAULT '[]'
deleted_at      TIMESTAMPTZ
created_at      TIMESTAMPTZ
updated_at      TIMESTAMPTZ
```

### `staff.attendance`
```sql
id              UUID PRIMARY KEY
tenant_id       UUID NOT NULL
employee_id     UUID NOT NULL → staff.employees
attendance_date DATE NOT NULL
check_in        TIMESTAMPTZ
check_out       TIMESTAMPTZ
status          VARCHAR(20)   -- present|absent|half_day|leave|holiday
overtime_hours  DECIMAL(4,2) DEFAULT 0
remarks         TEXT
created_at      TIMESTAMPTZ

UNIQUE (tenant_id, employee_id, attendance_date)
```

---

### `inventory.products`
```sql
id              UUID PRIMARY KEY
tenant_id       UUID NOT NULL
banquet_id      UUID → booking.banquets
code            VARCHAR(50)
name            VARCHAR(200) NOT NULL
category        VARCHAR(100)  -- kitchen|decoration|furniture|electrical|housekeeping|consumables
unit            VARCHAR(20)
reorder_level   INTEGER DEFAULT 0
current_stock   INTEGER DEFAULT 0
unit_cost       DECIMAL(10,2)
location        VARCHAR(200)
deleted_at      TIMESTAMPTZ
created_at      TIMESTAMPTZ
updated_at      TIMESTAMPTZ
```

### `inventory.stock_transactions`
```sql
id              UUID PRIMARY KEY
tenant_id       UUID NOT NULL
product_id      UUID NOT NULL → inventory.products
transaction_type VARCHAR(20)  -- opening|receipt|issue|return|transfer|damage|loss|adjustment
quantity        INTEGER NOT NULL    -- positive=in, negative=out
reference_type  VARCHAR(50)         -- booking|purchase_order|adjustment
reference_id    UUID
unit_cost       DECIMAL(10,2)
total_cost      DECIMAL(12,2)
remarks         TEXT
performed_by    UUID → identity.users
transaction_date DATE NOT NULL
created_at      TIMESTAMPTZ
```

---

### `workflow.approval_chains`
```sql
id              UUID PRIMARY KEY
tenant_id       UUID NOT NULL
name            VARCHAR(200) NOT NULL
entity_type     VARCHAR(100)  -- Booking|Invoice|PurchaseOrder|Discount|Refund
trigger_condition JSONB         -- {field: 'amount', operator: '>', value: 10000}
levels          JSONB NOT NULL  -- [{level: 1, role_id, timeout_hours, escalate_to_role}]
is_active       BOOLEAN DEFAULT true
created_at      TIMESTAMPTZ
updated_at      TIMESTAMPTZ
```

### `workflow.approval_instances`
```sql
id              UUID PRIMARY KEY
tenant_id       UUID NOT NULL
chain_id        UUID → workflow.approval_chains
entity_type     VARCHAR(100)
entity_id       UUID NOT NULL
current_level   INTEGER DEFAULT 1
status          VARCHAR(20)   -- pending|approved|rejected|escalated|expired
requested_by    UUID → identity.users
approved_by     UUID
comments        TEXT
created_at      TIMESTAMPTZ
resolved_at     TIMESTAMPTZ
```

---

## Indexing Strategy

All tables have:
- `tenant_id` index (data isolation and performance)
- `created_at DESC` index (timeline queries)
- `deleted_at` partial index `WHERE deleted_at IS NULL` (soft delete filtering)
- GIN index on JSONB columns queried frequently

---

## Migration Strategy

All schema changes go through versioned migration files:

```
services/api-gateway/src/migrations/
  1700000001-create-schemas.ts
  1700000002-create-tenant-tables.ts
  1700000003-create-identity-tables.ts
  1700000004-create-crm-tables.ts
  ...
```

Rules:
- All migrations must be **backward-compatible** with the previous version (no breaking renames or drops in the same release)
- Destructive changes (column removal) require two releases: deprecate in v1.x, remove in v1.(x+1)
- Migrations run automatically before service startup in CI and deployment pipelines
