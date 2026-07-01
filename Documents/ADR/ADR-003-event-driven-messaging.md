# ADR-003: Use RabbitMQ for Async Inter-Module Communication

**Status:** Accepted
**Date:** 2026-07-01

---

## Context

When a booking is confirmed, several things need to happen:
- Kitchen planning sheet created
- Staff planning triggered
- Notification sent to customer
- Finance invoice generated
- Inventory reservation made

These can be done synchronously (one big function) or asynchronously via events.

## Decision

**Use RabbitMQ with a topic exchange for all cross-domain async communication.**

Every domain publishes domain events to its topic exchange. Other domains subscribe to events they care about. The booking service does not need to know about the notification service — it just publishes `booking.confirmed`.

## Event Catalog (Phase 1)

| Event                        | Publisher       | Subscribers                          |
|------------------------------|-----------------|--------------------------------------|
| `booking.confirmed`          | Booking         | Kitchen, Staff, Notification, Finance |
| `booking.cancelled`          | Booking         | Finance, Notification, Kitchen, Staff |
| `booking.updated`            | Booking         | Notification                         |
| `payment.received`           | Finance         | Notification, Booking                |
| `payment.reminder_due`       | Finance         | Notification                         |
| `staff.assigned`             | Staff           | Notification                         |
| `event.checklist.completed`  | Event Ops       | Reporting                            |
| `inventory.low_stock`        | Inventory       | Notification, Purchase               |
| `quotation.sent`             | Booking         | Notification                         |

## Message Format Standard
```json
{
  "event_id": "uuid",
  "event_type": "booking.confirmed",
  "tenant_id": "uuid",
  "occurred_at": "ISO8601",
  "version": "1.0",
  "payload": { ... domain-specific data ... }
}
```

## Consequences

### Positive
- Services are decoupled: adding a new subscriber requires no change to the publisher
- Failed subscribers don't block the booking confirmation flow
- Dead letter queue captures failed events for retry/analysis
- Natural evolution path when extracting microservices — same event bus, just network hops instead of in-process

### Negative
- Eventual consistency: notification is sent milliseconds after booking confirmed, not instantly
- Debugging is harder: distributed event flows require correlation IDs + distributed tracing (OpenTelemetry)
- Must handle idempotency: if a consumer crashes after processing but before acking, RabbitMQ will redeliver — consumers must handle duplicate events

## Idempotency Strategy
Each consumer stores `event_id` in a `processed_events` table with TTL 24h. On receiving a message, check if `event_id` already processed — if so, ack and skip.
