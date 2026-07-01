# BanquetPro — Security Policy & Guidelines

**Version:** 1.0
**Classification:** Internal

---

## 1. Authentication & Session Management

### JWT Strategy
- **Access Token:** 15-minute expiry, stored in-memory on client (not localStorage)
- **Refresh Token:** 7-day expiry, stored in httpOnly Secure SameSite=Strict cookie
- **Algorithm:** RS256 (asymmetric) for verifiable tokens across services
- **Token rotation:** Refresh token is single-use and rotated on every refresh
- **Revocation:** Token blacklist in Redis with TTL matching token expiry

### Password Policy
- Minimum 10 characters
- Must include: uppercase, lowercase, digit, special character
- bcrypt hashing with cost factor 12
- No password reuse for last 5 passwords
- Password reset links expire in 1 hour
- Failed attempts: lock after 5 failures for 30 minutes

### Multi-Factor Authentication (2FA)
- TOTP (Google Authenticator / Authy) via `otplib`
- Mandatory for: Super Admin, Owner, Accounts roles
- Optional for all other roles
- Backup codes: 8 single-use codes generated at setup

### Session Rules
- Single active session per device (configurable to allow multiple)
- Force logout on password change
- Admin can terminate any session remotely

---

## 2. Authorization (RBAC)

### Permission Check Flow
```
Request → API Gateway → Extract JWT → Get user roles from Redis (or DB on miss)
        → Check module permission → Check feature permission → Allow or 403
```

### Permission Matrix (Summary)

| Role               | Booking | Finance | Staff | Inventory | Reports | Settings |
|--------------------|---------|---------|-------|-----------|---------|----------|
| Super Admin        | Full    | Full    | Full  | Full      | Full    | Full     |
| Owner              | Full    | Full    | Full  | Full      | Full    | Own Tenant |
| Regional Manager   | Full    | View    | Full  | View      | Full    | No       |
| Branch Manager     | Full    | View    | Full  | Full      | Branch  | No       |
| Sales Executive    | Create/Edit | No | No  | No        | Own     | No       |
| Receptionist       | View/Create | No | No | No        | No      | No       |
| Captain            | View    | No      | View  | Issue     | No      | No       |
| Kitchen Manager    | View    | No      | No    | Kitchen   | No      | No       |
| Accounts           | View    | Full    | No    | No        | Finance | No       |
| HR                 | No      | No      | Full  | No        | HR      | No       |
| Housekeeping       | No      | No      | No    | Housekeeping | No   | No       |
| Customer Portal    | Own Only| Own Only| No   | No        | No      | No       |

All permissions are checked dynamically on every request — no client-side permission enforcement.

---

## 3. Data Security

### Encryption at Rest
- PostgreSQL data encrypted via AWS RDS storage encryption (AES-256)
- S3 buckets encrypted with AWS KMS
- Redis persistence files encrypted at disk level

### Encryption in Transit
- All external communication: HTTPS only (TLS 1.2+)
- Internal service-to-service: HTTPS in production, HTTP acceptable within private Docker network
- HSTS header enforced with 1-year max-age + preload

### Sensitive Data Handling
Fields that are encrypted in the database (application-level encryption using AES-256-GCM):
- `identity.users.mfa_secret`
- `identity.users.password_hash` (bcrypt, not AES)
- Payment gateway credentials in tenant settings

Fields that are **never logged**:
- Passwords (any field ending in `_password`)
- JWT tokens
- Payment card data
- MFA secrets
- API keys

### PII Handling
- Customer personal data: stored with tenant isolation
- Right to deletion: soft delete removes PII fields, replaces with `[DELETED]`
- Data export: customers can request their data via Customer Portal
- Data retention: configurable per tenant; default 7 years (GST compliance)

---

## 4. Multi-Tenant Data Isolation

Every DB query MUST be scoped to `tenant_id`. This is enforced at the NestJS service level via:

1. A request-scoped `TenantContext` injected into every repository
2. TypeORM `@BeforeInsert` / query builder hooks that add `WHERE tenant_id = :tenantId`
3. PostgreSQL Row Level Security policies as a second layer

**Cross-tenant data access is considered a critical security incident.** The audit log must record any cross-tenant query attempt.

---

## 5. API Security

### Rate Limiting (nginx + application layer)
- Auth endpoints: 10 req/min per IP
- General API: 100 req/min per tenant
- Export endpoints: 5 req/min per user
- Bulk operations: 2 req/min per user

### Input Validation
- All request bodies validated with class-validator (NestJS DTOs)
- SQL injection: impossible via TypeORM parameterized queries; never use raw SQL with user input
- XSS: all response data is JSON; no server-side HTML rendering
- File uploads: MIME type validation + virus scanning via ClamAV before storage
- File size limits: 10 MB per file, 50 MB per request

### CORS Policy
```
Production:  Allow only app.banquetpro.com
UAT:         Allow only uat.banquetpro.com
Testing:     Allow only testing.banquetpro.com
Local:       Allow localhost:8080
```

### Security Headers (nginx)
```
Strict-Transport-Security: max-age=31536000; includeSubDomains; preload
X-Frame-Options: SAMEORIGIN
X-Content-Type-Options: nosniff
Content-Security-Policy: default-src 'self'
Referrer-Policy: strict-origin-when-cross-origin
X-XSS-Protection: 1; mode=block
```

---

## 6. Infrastructure Security

### Container Security
- All service containers run as non-root user (uid 1001)
- Read-only file systems where possible
- No privileged containers
- Secrets never in environment variables (use Docker secrets or mounted files for production)
- Base images: official Alpine-based, scanned weekly with Trivy

### Network Security
- All containers on an isolated Docker network (`banquetpro-network`)
- Only nginx exposed on host ports 80/443
- Database and cache ports NOT exposed to host in production
- SSH access: key-based only, no password auth, non-standard port

### Dependency Security
- `npm audit` runs on every CI build; HIGH/CRITICAL findings block the build
- Renovate or Dependabot for automated dependency updates
- Docker image scanning with Trivy on every build

---

## 7. Audit Trail

Every state-changing operation is logged to `audit.audit_log`:
```
user_id, tenant_id, action, resource_type, resource_id,
old_value (JSONB), new_value (JSONB), ip_address, user_agent, timestamp
```

Audit logs are:
- **Immutable** — no UPDATE or DELETE permitted on audit_log
- **Retained** for 7 years
- **Accessible** to Accounts and Owner roles via the Audit Report module
- **Exported** to S3 weekly for long-term archival

---

## 8. Incident Response

### Classification
| Severity | Description                                           | Response Time |
|----------|-------------------------------------------------------|---------------|
| P0       | Data breach, cross-tenant access, auth bypass         | Immediate     |
| P1       | Production down, data corruption, payment failure     | 1 hour        |
| P2       | Feature broken for multiple tenants                   | 4 hours       |
| P3       | Minor bug affecting one tenant                        | 48 hours      |

### P0 Response Steps
1. **Contain:** Disable affected tenant or feature via feature flag
2. **Assess:** Determine scope — which tenants, what data, how long
3. **Notify:** Inform affected tenants within 72 hours (GDPR requirement)
4. **Remediate:** Fix root cause, not just symptoms
5. **Review:** Post-mortem within 5 business days

---

## 9. Reporting a Security Vulnerability

**Do not report security vulnerabilities in public GitHub Issues.**

Email: security@banquetpro.com with:
- Description of the vulnerability
- Steps to reproduce
- Potential impact assessment

We commit to:
- Acknowledge within 24 hours
- Provide status update within 72 hours
- Fix critical vulnerabilities within 7 days
