# BanquetPro — REST API Specification

**Version:** 1.0
**Base URL:** `https://app.banquetpro.com/api`
**Auth:** JWT Bearer token (`Authorization: Bearer <token>`)
**Content-Type:** `application/json`
**Pagination:** All list endpoints accept `?page=1&limit=20&sort=created_at&order=desc`

---

## Authentication

### POST /auth/login
```json
Request:
{ "email": "user@company.com", "password": "secret" }

Response 200:
{
  "access_token": "eyJ...",
  "expires_in": 900,
  "refresh_token": "eyJ...",
  "user": { "id": "uuid", "name": "John Doe", "role": "Manager", "tenant_id": "uuid" }
}

Response 401:
{ "error": "INVALID_CREDENTIALS", "message": "Email or password is incorrect" }

Response 423:
{ "error": "ACCOUNT_LOCKED", "message": "Account locked until 2026-07-01T10:00:00Z" }
```

### POST /auth/refresh
```json
Request: (refresh_token in httpOnly cookie)

Response 200:
{ "access_token": "eyJ...", "expires_in": 900 }
```

### POST /auth/logout
Invalidates the session. Returns `204 No Content`.

### POST /auth/forgot-password
```json
{ "email": "user@company.com" }
Response 200: { "message": "Password reset link sent" }
```

### POST /auth/reset-password
```json
{ "token": "reset-token", "password": "new-password", "confirm_password": "new-password" }
Response 200: { "message": "Password updated successfully" }
```

---

## Customers (CRM)

### GET /customers
```
Query: ?search=John&city=Delhi&lead_source=facebook&page=1&limit=20
Response 200:
{
  "data": [ { Customer } ],
  "pagination": { "page": 1, "limit": 20, "total": 145, "total_pages": 8 }
}
```

### POST /customers
```json
Request:
{
  "name": "Rajesh Kumar",
  "mobile": "9876543210",
  "alt_mobile": "9876543211",
  "email": "rajesh@example.com",
  "address": "123, Green Park",
  "city": "New Delhi",
  "anniversary": "2020-11-15",
  "birthday": "1985-03-20",
  "lead_source": "google",
  "notes": "VIP customer, prefers veg menu"
}
Response 201: { Customer }
```

### GET /customers/:id
Returns a single Customer with previous bookings summary and loyalty info.

### PATCH /customers/:id
Partial update. Only provided fields are changed.

### DELETE /customers/:id
Soft delete. Returns `204 No Content`.

---

## Bookings

### GET /bookings
```
Query: ?status=confirmed&banquet_id=uuid&from=2026-07-01&to=2026-07-31&customer_id=uuid
Response 200: { data: [{ Booking }], pagination: {...} }
```

### POST /bookings
```json
{
  "customer_id": "uuid",
  "banquet_id": "uuid",
  "hall_id": "uuid",
  "event_type": "wedding",
  "event_date": "2026-11-15",
  "time_slot": "evening",
  "start_time": "19:00",
  "end_time": "23:59",
  "guest_count_min": 200,
  "guest_count_max": 300,
  "menu_id": "uuid",
  "decoration_package_id": "uuid",
  "special_instructions": "No non-veg in hall, only in outdoor area",
  "services": ["uuid-dj", "uuid-photography"]
}
Response 201: { Booking }
Response 409: { "error": "HALL_NOT_AVAILABLE", "message": "Hall is already booked for this date and time slot" }
```

### GET /bookings/:id
Returns full booking detail with quotations, payments, checklist status.

### PATCH /bookings/:id/status
```json
{ "status": "confirmed", "remarks": "Advance payment received" }
Response 200: { Booking }
```

### POST /bookings/:id/cancel
```json
{ "reason": "Customer changed plans", "refund_amount": 5000 }
Response 200: { Booking }
```

---

## Hall Availability

### GET /halls/:id/availability
```
Query: ?date=2026-11-15
Response 200:
{
  "hall_id": "uuid",
  "date": "2026-11-15",
  "slots": {
    "morning":   { "available": true,  "booking_id": null },
    "afternoon": { "available": false, "booking_id": "uuid", "status": "confirmed" },
    "evening":   { "available": true,  "booking_id": null },
    "fullday":   { "available": false }
  }
}
```

### GET /banquets/:id/calendar
```
Query: ?from=2026-07-01&to=2026-07-31&view=hall
Response 200: Array of { date, hall_id, slot, booking_id, status, event_type, customer_name }
```

---

## Quotations

### POST /bookings/:bookingId/quotations
```json
{
  "line_items": [
    { "description": "Hall Rent (Evening)", "qty": 1, "rate": 75000, "tax_percent": 18 },
    { "description": "Veg Buffet (300 pax @ ₹850)", "qty": 300, "rate": 850, "tax_percent": 5 },
    { "description": "Gold Decoration Package", "qty": 1, "rate": 45000, "tax_percent": 18 }
  ],
  "discount_type": "fixed",
  "discount_value": 5000,
  "notes": "Prices valid until 15th July 2026",
  "valid_until": "2026-07-15"
}
Response 201: { Quotation }
```

### GET /bookings/:bookingId/quotations/:id/pdf
Returns PDF binary. `Content-Type: application/pdf`

### POST /bookings/:bookingId/quotations/:id/send
```json
{ "channels": ["whatsapp", "email"], "to": "+919876543210" }
Response 200: { "sent_via": ["whatsapp", "email"], "sent_at": "2026-07-01T10:00:00Z" }
```

---

## Payments

### POST /payments
```json
{
  "booking_id": "uuid",
  "invoice_id": "uuid",
  "amount": 50000,
  "mode": "upi",
  "reference": "TXN123456789",
  "payment_date": "2026-07-01",
  "payment_type": "advance",
  "notes": "First advance payment"
}
Response 201: { Payment }
```

### GET /payments?booking_id=uuid
Returns payment history for a booking.

---

## Staff

### GET /staff
```
Query: ?department=captain&banquet_id=uuid&status=active
Response 200: { data: [{ Employee }], pagination: {...} }
```

### POST /staff/assign-event
```json
{
  "booking_id": "uuid",
  "assignments": [
    { "employee_id": "uuid", "role": "captain" },
    { "employee_id": "uuid", "role": "waiter" }
  ]
}
Response 200: { "assigned": 2, "conflicts": [] }
```

### POST /staff/attendance
```json
{
  "employee_id": "uuid",
  "attendance_date": "2026-07-01",
  "status": "present",
  "check_in": "09:00",
  "check_out": "18:00"
}
Response 201: { Attendance }
```

---

## Inventory

### GET /inventory/products
```
Query: ?category=kitchen&low_stock=true&banquet_id=uuid
Response 200: { data: [{ Product }], pagination: {...} }
```

### POST /inventory/transactions
```json
{
  "product_id": "uuid",
  "transaction_type": "issue",
  "quantity": 50,
  "reference_type": "booking",
  "reference_id": "booking-uuid",
  "remarks": "Issued for wedding on 2026-11-15"
}
Response 201: { StockTransaction }
```

---

## Reports

### GET /reports/revenue
```
Query: ?from=2026-07-01&to=2026-07-31&banquet_id=uuid&group_by=day
Response 200:
{
  "summary": { "total": 2500000, "advance_collected": 800000, "pending": 1700000 },
  "breakdown": [ { "date": "2026-07-01", "amount": 125000, "bookings": 3 } ]
}
```

### GET /reports/hall-utilization
```
Query: ?from=2026-07-01&to=2026-07-31&banquet_id=uuid
Response 200:
{
  "halls": [
    { "hall_id": "uuid", "hall_name": "Grand Ballroom", "total_slots": 93, "booked_slots": 67, "occupancy_percent": 72 }
  ]
}
```

### POST /reports/export
```json
{
  "report_type": "booking_register",
  "format": "excel",
  "filters": { "from": "2026-07-01", "to": "2026-07-31", "banquet_id": "uuid" }
}
Response 200: { "download_url": "https://..." }   — URL valid for 15 minutes
```

---

## Notifications

### GET /notifications/my
Returns the calling user's unread notifications.

### PATCH /notifications/:id/read
Marks a notification as read.

### POST /notifications/send (Super Admin only)
```json
{
  "type": "custom",
  "channels": ["sms", "whatsapp"],
  "recipients": [{ "mobile": "+919876543210", "name": "Rajesh" }],
  "template_id": "uuid",
  "variables": { "event_date": "15 Nov 2026" }
}
```

---

## Error Codes

| HTTP | Code                      | Meaning                                           |
|------|---------------------------|---------------------------------------------------|
| 400  | `VALIDATION_ERROR`        | Request body failed validation                    |
| 401  | `UNAUTHORIZED`            | Missing or invalid JWT                            |
| 403  | `FORBIDDEN`               | Valid JWT but insufficient permissions            |
| 404  | `NOT_FOUND`               | Resource does not exist (or deleted)              |
| 409  | `CONFLICT`                | Booking conflict, duplicate record                |
| 422  | `BUSINESS_RULE_VIOLATION` | Business logic prevents the action                |
| 429  | `RATE_LIMIT_EXCEEDED`     | Too many requests                                 |
| 500  | `INTERNAL_ERROR`          | Unexpected server error                           |

All error responses:
```json
{
  "error": "ERROR_CODE",
  "message": "Human-readable description",
  "details": {},        // optional field-level errors
  "request_id": "uuid"  // for support tracing
}
```

---

## Versioning

API versioning via URL prefix: `/api/v1/`, `/api/v2/`
Current version: v1. Breaking changes require a new major version with 6-month overlap period.

## Rate Limits

| Endpoint group  | Limit           |
|-----------------|-----------------|
| Auth endpoints  | 10 requests/min |
| General API     | 100 requests/min |
| Export/reports  | 5 requests/min  |
| Bulk operations | 2 requests/min  |
