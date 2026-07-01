## Summary

<!-- What does this PR do? Link the ticket: Closes BNQ-XXX -->

**Ticket:** BNQ-
**Type:** <!-- feat | fix | refactor | docs | chore | perf | test -->
**Scope:** <!-- booking | crm | finance | staff | inventory | kitchen | auth | ui | mobile | infra -->

---

## Changes

<!-- List the key changes made -->
-
-
-

---

## How to Test

<!-- Steps to verify this works correctly -->
1.
2.
3.

**Test credentials:** <!-- if applicable -->

---

## Checklist

### Code Quality
- [ ] Code follows project conventions (naming, structure)
- [ ] No debug `console.log` statements left
- [ ] No hardcoded values that should be config/env vars

### Testing
- [ ] Unit tests added/updated (coverage ≥ 80% for new code)
- [ ] Integration tests added/updated
- [ ] All existing tests pass (`make test`)

### Documentation
- [ ] API_SPEC.md updated (if API endpoints changed)
- [ ] DATABASE_SCHEMA.md updated (if schema changed)
- [ ] .env.example updated (if new env vars added)
- [ ] CHANGELOG.md updated under [Unreleased]

### Security
- [ ] No sensitive data exposed in logs or responses
- [ ] Input validated on all new endpoints
- [ ] Permissions checked on all new endpoints
- [ ] New DB queries scoped to `tenant_id`

### Database
- [ ] Migration file created for schema changes
- [ ] Migration is backward-compatible with previous version
- [ ] Migration tested on a local DB restore

---

## Screenshots / Demo

<!-- For UI changes, include before/after screenshots -->

---

## Notes for Reviewer

<!-- Anything specific you want the reviewer to focus on or be aware of -->
