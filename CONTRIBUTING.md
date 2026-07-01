# Contributing to BanquetPro

This guide covers branching strategy, commit conventions, code review, and release process.

---

## Branching Strategy

We follow a **GitFlow-inspired** model adapted for continuous delivery across three environments.

```
main          ← Production (always deployable, protected)
  ↑
uat           ← UAT / Client Acceptance Testing (protected)
  ↑
develop       ← Integration / Testing (default branch)
  ↑
feature/*     ← Feature development
hotfix/*      ← Production hotfixes
release/*     ← Release preparation
```

### Branch Rules

| Branch       | Purpose                        | Merges From         | Deploys To  | Protected |
|--------------|--------------------------------|---------------------|-------------|-----------|
| `main`       | Production-ready code          | `uat` (PR + approval) | Production | Yes       |
| `uat`        | UAT environment                | `release/*` or `develop` (PR) | UAT  | Yes       |
| `develop`    | Integration baseline           | `feature/*` (PR)    | Testing     | Yes       |
| `feature/*`  | New features or bug fixes      | Created from `develop` | —        | No        |
| `hotfix/*`   | Critical production fixes      | Created from `main` | —           | No        |
| `release/*`  | Release stabilization          | Created from `develop` | —        | No        |

---

## Starting New Work

```bash
# Always branch from develop for features
git checkout develop
git pull origin develop
git checkout -b feature/BNQ-123-hall-availability-engine

# Branch naming conventions
feature/BNQ-{ticket}-{short-description}
bugfix/BNQ-{ticket}-{short-description}
hotfix/BNQ-{ticket}-{short-description}
release/v{major}.{minor}.{patch}
chore/{description}
docs/{description}
```

---

## Commit Message Convention

We follow [Conventional Commits](https://www.conventionalcommits.org/).

```
<type>(<scope>): <short summary>

[optional body]

[optional footer: BREAKING CHANGE, Refs, Closes]
```

### Types

| Type       | Use for                                                      |
|------------|--------------------------------------------------------------|
| `feat`     | New feature                                                  |
| `fix`      | Bug fix                                                      |
| `docs`     | Documentation only                                           |
| `style`    | Formatting (no logic change)                                 |
| `refactor` | Code restructuring without behavior change                   |
| `perf`     | Performance improvement                                      |
| `test`     | Adding or fixing tests                                       |
| `build`    | Build system, Docker, dependencies                           |
| `ci`       | CI/CD pipeline changes                                       |
| `chore`    | Maintenance, tooling, config                                 |
| `revert`   | Reverting a previous commit                                  |

### Scopes

`auth` | `booking` | `crm` | `inventory` | `kitchen` | `finance` | `staff` | `workflow` | `notification` | `reporting` | `tenant` | `gateway` | `ui` | `mobile` | `infra` | `db`

### Examples

```bash
feat(booking): add hall availability real-time check

fix(auth): resolve JWT refresh token race condition

Closes BNQ-456

docs(api): update booking endpoint response schema

feat(booking)!: change quotation approval to multi-level workflow

BREAKING CHANGE: QuotationApprovalDto now requires approver_chain array
```

---

## Pull Request Process

### Before Opening a PR

- [ ] All CI checks pass locally (`make test`)
- [ ] No `console.log` / debug code left
- [ ] New features have unit tests (min 80% coverage)
- [ ] API changes are reflected in `Documents/API_SPEC.md`
- [ ] DB schema changes have a migration file
- [ ] `.env.example` updated if new env vars were added

### PR Title Format

```
[BNQ-123] feat(booking): add hall availability engine
```

### PR Size Guidelines

- **Small** (< 200 lines): Single reviewer, merge same day
- **Medium** (200–500 lines): Two reviewers, merge within 2 days
- **Large** (> 500 lines): Break into smaller PRs if possible; two reviewers, tech lead sign-off

### Merging Rules

- Squash-merge `feature/*` → `develop`
- Merge-commit `develop` or `release/*` → `uat`
- Merge-commit `uat` → `main` (requires two approvals + QA sign-off)

---

## Release Process

```
1. Create release branch from develop
   git checkout develop && git checkout -b release/v1.2.0

2. Bump version, update CHANGELOG.md, fix release-only bugs

3. PR: release/v1.2.0 → uat
   (triggers UAT deployment automatically)

4. UAT sign-off from QA + Product Owner

5. PR: uat → main
   (requires 2 approvals; triggers production deployment after merge)

6. Tag the release
   git tag -a v1.2.0 -m "Release v1.2.0 — Hall Availability Engine"
   git push origin v1.2.0

7. Merge back release branch into develop
   git checkout develop && git merge release/v1.2.0
```

---

## Hotfix Process

```
1. Branch from main
   git checkout main && git checkout -b hotfix/BNQ-789-payment-gateway-timeout

2. Fix the bug. Add test.

3. PR: hotfix/* → main (fast-track: 1 approval + QA)

4. Tag immediately after merge
   git tag -a v1.1.1 -m "Hotfix: payment gateway timeout"

5. Back-merge into develop and uat
   git checkout develop && git merge hotfix/BNQ-789-payment-gateway-timeout
   git checkout uat     && git merge hotfix/BNQ-789-payment-gateway-timeout
```

---

## Code Review Guidelines

### Reviewer Responsibilities

- Verify correctness, not just style
- Check for security issues (injection, auth bypass, data leakage)
- Validate API contract matches spec
- Confirm test coverage is adequate
- Approve within 24 hours (business days)

### Author Responsibilities

- Respond to all comments before merging
- Don't force-push to shared branches
- Keep the PR description up to date

---

## Environment-Specific Guidelines

### Testing (develop branch)
- Feature flags can be enabled freely
- Data can be reset anytime
- Mocked third-party integrations allowed

### UAT (uat branch)
- Uses real-like data (anonymized production snapshots)
- No feature flags — must work as production
- All integrations must be real (test-mode payment gateway, sandbox WhatsApp)

### Production (main branch)
- Zero-downtime deployments only
- Database migrations must be backward-compatible
- Monitor error rates for 30 minutes after each deployment
