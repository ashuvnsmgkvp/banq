# BanquetPro — Test Plan

**Version:** 1.0
**Scope:** Phase 1 MVP

---

## 1. Testing Strategy

```
Unit Tests          → Individual functions/services (Jest)
Integration Tests   → Service + DB + Cache (Jest + real containers)
E2E Tests           → Full flows via API (Playwright/Supertest)
Smoke Tests         → Critical paths after every deployment
Regression Tests    → Full suite before UAT sign-off
Performance Tests   → Load testing before production release (k6)
Security Tests      → OWASP checks, dependency audit (Trivy, npm audit)
```

**Coverage Target:** 80% line coverage on all services.

---

## 2. Test Environments

| Test Type      | Environment  | Database               | External Services  |
|----------------|--------------|------------------------|--------------------|
| Unit           | CI (GitHub Actions) | In-memory / mocked | All mocked    |
| Integration    | CI (GitHub Actions) | Real PostgreSQL + Redis (service containers) | Mocked |
| E2E            | Testing server | Testing DB           | Mocked/sandbox |
| Smoke          | Each env after deploy | Live env DB   | Live (sandbox/prod) |
| Regression     | UAT server   | UAT DB                 | Sandbox integrations |
| Performance    | Load test env | Copy of prod data     | Mocked            |

---

## 3. Unit Test Cases

### 3.1 Identity Service

| Test ID   | Description                                      | Expected Result             |
|-----------|--------------------------------------------------|-----------------------------|
| ID-U-001  | Login with valid credentials                     | Returns access + refresh token |
| ID-U-002  | Login with invalid password                      | 401 INVALID_CREDENTIALS     |
| ID-U-003  | Account locked after 5 failed attempts           | 423 ACCOUNT_LOCKED          |
| ID-U-004  | Access token validation                          | Extracts correct claims     |
| ID-U-005  | Expired access token                             | 401 TOKEN_EXPIRED           |
| ID-U-006  | Refresh token rotation                           | New access + refresh returned, old refresh invalidated |
| ID-U-007  | Permission check — allowed action                | Returns true                |
| ID-U-008  | Permission check — denied action                 | Returns false               |
| ID-U-009  | MFA token validation — correct TOTP              | Passes                      |
| ID-U-010  | MFA token validation — incorrect TOTP            | 401 INVALID_MFA_TOKEN       |

### 3.2 Booking Service

| Test ID   | Description                                      | Expected Result             |
|-----------|--------------------------------------------------|-----------------------------|
| BK-U-001  | Hall availability — empty date                   | All slots available         |
| BK-U-002  | Hall availability — slot already booked          | Slot shows as unavailable   |
| BK-U-003  | Hall availability — cancelled booking            | Slot shows as available     |
| BK-U-004  | Create booking — valid data                      | Booking created, status=enquiry |
| BK-U-005  | Create booking — double booking conflict         | 409 HALL_NOT_AVAILABLE      |
| BK-U-006  | Create booking — invalid hall for banquet        | 400 VALIDATION_ERROR        |
| BK-U-007  | Calculate booking total — hall + menu + decoration | Correct total with taxes |
| BK-U-008  | Apply percentage discount                        | Discount calculated correctly |
| BK-U-009  | Apply fixed discount > total                     | 400 DISCOUNT_EXCEEDS_TOTAL  |
| BK-U-010  | Cancel confirmed booking                         | Status=cancelled, refund triggered |
| BK-U-011  | Tenant isolation — booking from tenant A not visible to tenant B | 404 |

### 3.3 Finance Service

| Test ID   | Description                                      | Expected Result             |
|-----------|--------------------------------------------------|-----------------------------|
| FN-U-001  | Generate invoice from booking                    | Correct line items, taxes   |
| FN-U-002  | GST calculation — CGST + SGST (same state)       | 9% + 9% = 18%               |
| FN-U-003  | GST calculation — IGST (different state)         | 18% IGST                    |
| FN-U-004  | Record advance payment                           | Invoice balance_due reduced |
| FN-U-005  | Payment amount > balance_due                     | 400 OVERPAYMENT_NOT_ALLOWED |
| FN-U-006  | Generate credit note                             | Correct negative amounts    |
| FN-U-007  | Payment reminder — days until due                | Correct reminder schedule   |

### 3.4 Workflow Service

| Test ID   | Description                                      | Expected Result             |
|-----------|--------------------------------------------------|-----------------------------|
| WF-U-001  | Create approval chain — 3 levels                 | Chain persisted correctly   |
| WF-U-002  | Trigger approval — amount exceeds threshold      | Approval instance created, level 1 notified |
| WF-U-003  | Level 1 approves — 3 level chain                 | Moves to level 2            |
| WF-U-004  | All levels approve                               | Instance status=approved, entity updated |
| WF-U-005  | Level 2 rejects                                  | Instance status=rejected, requester notified |
| WF-U-006  | Timeout — escalate                               | Escalated to next approver  |

---

## 4. Integration Test Cases

### 4.1 Booking End-to-End Flow

| Test ID   | Description                                      |
|-----------|--------------------------------------------------|
| BK-I-001  | Customer created → Hall checked → Quotation generated → Advance payment → Booking confirmed |
| BK-I-002  | Booking confirmation triggers notification to customer (mock check) |
| BK-I-003  | Booking confirmation publishes event to RabbitMQ, Kitchen and Staff services receive it |
| BK-I-004  | Invoice auto-generated on booking confirmation  |

### 4.2 Multi-Tenant Isolation

| Test ID   | Description                                      |
|-----------|--------------------------------------------------|
| MT-I-001  | Tenant A user cannot read Tenant B's customers  |
| MT-I-002  | Tenant A user cannot modify Tenant B's bookings |
| MT-I-003  | Two tenants can book the same hall code on the same date (separate properties) |
| MT-I-004  | Deleting Tenant A does not affect Tenant B data |

---

## 5. E2E Test Cases

### 5.1 Booking Wizard (Happy Path)
1. Login as Sales Executive
2. Create customer → Search and select
3. Open booking wizard
4. Select event type: Wedding, date: 30 days from now
5. Select hall → Verify availability shown
6. Select menu → Verify pricing updated
7. Select decoration package
8. Review quotation → Verify totals
9. Submit booking → Verify booking number generated
10. Send quotation via WhatsApp (mock) → Verify sent status

### 5.2 Payment Flow
1. Login as Accounts
2. Navigate to booking
3. Record advance payment (UPI, ₹50,000)
4. Verify invoice balance_due updated
5. Send payment receipt (mock)
6. Record balance payment
7. Verify invoice status = paid

### 5.3 Role-Based Access
1. Login as Captain
2. Verify cannot access Finance module (403)
3. Verify cannot access Settings (403)
4. Verify can view assigned event details
5. Verify can mark checklist items complete

---

## 6. Smoke Tests (Post-Deployment)

Run after every deployment to all environments:

```
[ ] GET  /health                        → 200 OK
[ ] POST /auth/login                    → 200 with tokens
[ ] GET  /customers?limit=1             → 200 with pagination
[ ] GET  /bookings?limit=1              → 200 with pagination
[ ] GET  /halls/:id/availability        → 200 with slots
[ ] GET  /reports/revenue               → 200 with summary
[ ] GET  /notifications/my              → 200 with array
```

Smoke tests must complete in < 30 seconds total.

---

## 7. Performance Test Plan (k6)

**Target:** 500 virtual users, 10-minute sustained load

Scenarios:
- 60% browsing (GET calendar, GET bookings, GET reports)
- 30% booking creation (POST bookings, POST quotations)
- 10% payment processing (POST payments, GET invoices)

Pass criteria:
- P95 response time < 1 second
- P99 response time < 3 seconds
- Error rate < 0.1%
- No OOM crashes or pod restarts

---

## 8. Acceptance Criteria (UAT Sign-off Checklist)

### Functional
- [ ] All booking workflow steps work correctly
- [ ] Hall availability prevents double-booking
- [ ] Quotation PDF generates correctly with GST breakdown
- [ ] WhatsApp and SMS delivery working (sandbox)
- [ ] Payment recording and balance calculation correct
- [ ] Role permissions enforced correctly for all 14 roles
- [ ] Reports export to Excel and PDF

### Non-Functional
- [ ] Dashboard loads in < 2 seconds with 50 concurrent users
- [ ] Search returns results in < 500 ms
- [ ] No data visible across tenants
- [ ] Mobile app (Captain view) works offline, syncs when online

### Security
- [ ] Brute force lockout working
- [ ] JWT expires correctly
- [ ] Unauthorised API calls return 401/403
- [ ] No sensitive data in logs

---

## 9. Definition of Done

A feature is done when:
- [ ] Unit tests written and passing (coverage ≥ 80%)
- [ ] Integration tests written and passing
- [ ] Code reviewed and approved
- [ ] API spec updated if endpoints changed
- [ ] Deployed to Testing and smoke tests passing
- [ ] QA tested on Testing environment
- [ ] No open P0 or P1 bugs
