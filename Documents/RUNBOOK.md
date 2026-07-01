# BanquetPro — Operations Runbook

**Version:** 1.0
**Audience:** DevOps, On-call engineers

---

## 1. Service Health Checks

### Quick Status
```bash
# All containers
docker compose ps

# Service health endpoint
curl https://app.banquetpro.com/health

# Database connection
docker compose exec postgres pg_isready -U banquetpro

# Redis
docker compose exec redis redis-cli -a $REDIS_PASSWORD ping

# RabbitMQ
docker compose exec rabbitmq rabbitmq-diagnostics ping
```

### Health Response Schema
```json
{
  "status": "ok",
  "version": "1.2.0",
  "services": {
    "database": "ok",
    "redis": "ok",
    "rabbitmq": "ok",
    "elasticsearch": "ok"
  },
  "uptime": 3600
}
```

---

## 2. Common Operational Tasks

### Restart a Service
```bash
docker compose restart api-gateway
docker compose restart booking-service
# All services
docker compose restart
```

### View Logs
```bash
# Last 100 lines, live follow
docker compose logs -f --tail=100 api-gateway

# Filter errors
docker compose logs api-gateway 2>&1 | grep -i error

# All services, last 50 lines each
docker compose logs --tail=50
```

### Scale a Service
```bash
docker compose up -d --scale booking-service=3
docker compose up -d --scale api-gateway=2
```

### Force Recreate a Container
```bash
docker compose up -d --force-recreate api-gateway
```

---

## 3. Database Operations

### Connect to PostgreSQL
```bash
docker compose exec postgres psql -U banquetpro -d banquetpro

# Or via make
make db-shell
```

### Manual Backup
```bash
docker compose exec postgres pg_dump -U banquetpro banquetpro_production \
  | gzip > /backups/banquetpro_$(date +%Y%m%d_%H%M%S).sql.gz
```

### Restore from Backup
```bash
# WARNING: This will overwrite the database
gunzip < /backups/banquetpro_20260701_120000.sql.gz \
  | docker compose exec -T postgres psql -U banquetpro -d banquetpro_production
```

### Run Migrations Manually
```bash
docker compose exec api-gateway npm run migration:run
```

### Check Slow Queries
```sql
SELECT pid, now() - pg_stat_activity.query_start AS duration, query
FROM pg_stat_activity
WHERE state = 'active' AND now() - pg_stat_activity.query_start > interval '5 seconds'
ORDER BY duration DESC;
```

### Lock Issues
```sql
SELECT pg_terminate_backend(pg_stat_activity.pid)
FROM pg_stat_activity
WHERE pg_stat_activity.datname = 'banquetpro_production'
  AND pid <> pg_backend_pid()
  AND state = 'idle in transaction'
  AND query_start < now() - interval '10 minutes';
```

---

## 4. Redis Operations

```bash
# Connect to Redis
make redis-shell

# View all keys for a tenant
KEYS tenant:550e8400-*

# Delete tenant cache (force refresh)
redis-cli -a $REDIS_PASSWORD --scan --pattern "tenant:550e8400-*" | xargs redis-cli -a $REDIS_PASSWORD DEL

# Check memory usage
INFO memory

# View slow queries
SLOWLOG GET 10
```

---

## 5. RabbitMQ Operations

```bash
# Check queue depths (UI: localhost:15672)
docker compose exec rabbitmq rabbitmqctl list_queues name messages consumers

# Purge a stuck queue (last resort)
docker compose exec rabbitmq rabbitmqctl purge_queue booking.confirmed

# Check connections
docker compose exec rabbitmq rabbitmqctl list_connections
```

---

## 6. Rollback Procedure

### Application Rollback
```bash
cd /opt/banquetpro

# Find previous tag
git log --oneline main | head -10

# Rollback to previous release
export IMAGE_TAG=v1.1.3    # previous working tag
docker compose -f docker-compose.yml -f docker-compose.production.yml pull
docker compose -f docker-compose.yml -f docker-compose.production.yml up -d --no-build

# Verify
curl https://app.banquetpro.com/health
```

### Database Rollback (Use with extreme caution)
```bash
# Only if the migration broke production and forward fix is not possible
docker compose exec api-gateway npm run migration:revert

# Verify after revert
docker compose exec api-gateway npm run migration:show
```

---

## 7. Disk Space Management

```bash
# Check disk usage
df -h

# Docker space usage
docker system df

# Remove unused images (safe to run anytime)
docker image prune -f

# Remove unused volumes (WARNING: only run if you have confirmed no needed data)
docker volume prune -f

# Full cleanup (DESTROYS ALL LOCAL DATA — development only)
docker system prune -a --volumes
```

---

## 8. SSL Certificate Renewal

Certificates auto-renew via cron. Manual renewal:
```bash
sudo certbot renew
sudo nginx -s reload
# Or restart nginx container
docker compose restart nginx
```

Check certificate expiry:
```bash
echo | openssl s_client -servername app.banquetpro.com -connect app.banquetpro.com:443 2>/dev/null \
  | openssl x509 -noout -dates
```

---

## 9. Incident Response Playbooks

### P0: Database Unreachable

1. **Check container:** `docker compose ps postgres` — is it running?
2. **Check logs:** `docker compose logs postgres`
3. **Check disk:** `df -h` — is disk full?
4. **Restart container:** `docker compose restart postgres`
5. **Check connections:** `docker compose exec postgres psql -U banquetpro -c '\l'`
6. If RDS: check AWS console → RDS → Events for failover

**Failsafe:** All services queue DB-dependent operations in RabbitMQ. Restart postgres, services will drain queues automatically.

---

### P0: Memory Exhaustion

```bash
# Find top memory consumers
docker stats --no-stream | sort -k4 -h | tail -10

# Kill and restart the offending service
docker compose restart <service-name>

# If OOM killer active
dmesg | grep -i oom
```

---

### P1: All Bookings Returning 500

1. Check api-gateway logs for error details
2. Check booking-service logs
3. Check database is reachable
4. Check Redis is reachable
5. Check for failed migrations (new deploy issue)
6. **If related to recent deploy:** Rollback immediately (see Section 6)
7. If data corruption: engage DBA

---

### P1: Notifications Not Sending

1. Check notification-service logs
2. Check RabbitMQ queue depth: `notification.email`, `notification.sms`, `notification.whatsapp`
3. Check SMTP credentials (external services dashboard)
4. Check WhatsApp API status (Meta developer portal)
5. If queue backed up: `docker compose restart notification-service`

---

### P2: Tenant Cannot Login

1. Check identity-service logs for the specific tenant
2. Check if tenant is `status=active` in `tenant.tenants` table
3. Check if user account is locked: `identity.users.locked_until`
4. Check Redis session store not full
5. Unlock user if legitimate:
```sql
UPDATE identity.users SET failed_attempts = 0, locked_until = NULL WHERE email = 'user@company.com';
```

---

## 10. Monitoring Dashboards

| Dashboard         | URL                                           | Use For                      |
|-------------------|-----------------------------------------------|------------------------------|
| Grafana Overview  | https://monitoring.banquetpro.com:3001        | Service health, response times |
| Kibana Logs       | https://monitoring.banquetpro.com:5601        | Log search, error analysis   |
| RabbitMQ Mgmt     | https://monitoring.banquetpro.com:15672       | Queue depths, consumers      |
| Prometheus        | https://monitoring.banquetpro.com:9090        | Raw metrics, alert status    |

---

## 11. On-Call Escalation

| Severity | First Response          | Escalate To             |
|----------|-------------------------|-------------------------|
| P0       | On-call engineer (15m)  | CTO immediately         |
| P1       | On-call engineer (1h)   | Engineering lead (2h)   |
| P2       | Next business day        | Engineering lead        |
| P3       | Sprint planning          | Team                    |

Alert channels:
- PagerDuty: P0, P1
- Slack `#alerts`: P0, P1, P2
- Email: P2, P3
