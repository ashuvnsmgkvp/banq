# BanquetPro — Git Branching Strategy

**Strategy:** GitFlow-adapted for three-environment continuous delivery

---

## Branch Map

```
main ────────────────────────────────────────────────────────► (Production)
  ↑
  │  PR (2 approvals + QA sign-off)
  │
uat ─────────────────────────────────────────────────────────► (UAT / Client Acceptance)
  ↑
  │  PR (1 approval)
  │
develop ─────────────────────────────────────────────────────► (Testing / Integration)
  ↑       ↑        ↑          ↑
  │       │        │          │
feature  bugfix  chore     docs
/*        /*       /*         /*
```

---

## Branch Lifecycle

### `main`
- **Represents:** What is running in production right now
- **Protected:** Yes — no direct push
- **Merge via:** PR from `uat` with 2 approvals + QA sign-off + all CI green
- **After merge:** Tag with semver (`v1.2.0`), GitHub release created automatically
- **Triggers:** Production deployment (with manual approval gate in GitHub Environments)

### `uat`
- **Represents:** What is running in the UAT environment
- **Protected:** Yes — no direct push
- **Merge via:** PR from `release/*` or directly from `develop` (for minor releases)
- **Triggers:** UAT deployment automatically on push

### `develop`
- **Default branch:** Yes
- **Represents:** Integration of all completed features; what is running in Testing
- **Protected:** Yes — no direct push, require at least 1 approval
- **Merge via:** PR from `feature/*`, `bugfix/*`, `chore/*`, `docs/*`
- **Triggers:** Testing deployment automatically on push

### `feature/*`
- **Naming:** `feature/BNQ-{ticket}-{description}`
- **Created from:** `develop`
- **Merged into:** `develop` via squash-merge PR
- **Delete after merge:** Yes

### `bugfix/*`
- **Naming:** `bugfix/BNQ-{ticket}-{description}`
- **Created from:** `develop`
- **Merged into:** `develop` via squash-merge PR

### `hotfix/*`
- **Naming:** `hotfix/BNQ-{ticket}-{description}`
- **Created from:** `main` (the bug is in production)
- **Merged into:** `main` (PR, 1 approval, fast-track)
- **Back-merged into:** `uat` and `develop` after merge to `main`
- **Delete after merge:** Yes

### `release/*`
- **Naming:** `release/v{major}.{minor}.{patch}`
- **Created from:** `develop` when scope for a release is complete
- **Purpose:** Stabilization, version bump, CHANGELOG update, release-only bugfixes
- **Merged into:** `uat` (triggers UAT testing), then `main` (after sign-off)
- **Back-merged into:** `develop` after merge to `main`
- **Delete after merge:** Yes

---

## Typical Development Flow

### Feature Development
```bash
# Start from latest develop
git checkout develop && git pull origin develop

# Create feature branch
git checkout -b feature/BNQ-101-hall-calendar-view

# Work, commit, push
git add <files>
git commit -m "feat(booking): add hall calendar view with day/week/month toggle"
git push -u origin feature/BNQ-101-hall-calendar-view

# When ready, open PR: feature/BNQ-101-hall-calendar-view → develop
# After CI passes and review approval, squash-merge

# Clean up
git checkout develop
git pull origin develop
git branch -d feature/BNQ-101-hall-calendar-view
```

### Release Flow
```bash
# Cut a release when develop has the agreed scope
git checkout develop && git pull
git checkout -b release/v1.2.0

# Version bump, CHANGELOG update
npm version minor   # updates package.json
vim CHANGELOG.md    # move [Unreleased] → [1.2.0]

git commit -m "chore(release): prepare v1.2.0"
git push -u origin release/v1.2.0

# Open PR: release/v1.2.0 → uat
# UAT deployment happens automatically
# QA runs regression tests

# After UAT sign-off:
# Open PR: uat → main (2 approvals required)
# After merge, tag automatically via GitHub Actions
# Production deployment with manual approval gate

# Back-merge
git checkout develop
git merge release/v1.2.0
git push origin develop
```

### Hotfix Flow
```bash
# Production bug found
git checkout main && git pull origin main
git checkout -b hotfix/BNQ-456-payment-gateway-timeout

# Fix the bug + add test
git commit -m "fix(finance): increase payment gateway timeout to 30s"
git push -u origin hotfix/BNQ-456-payment-gateway-timeout

# Fast-track PR: hotfix/BNQ-456 → main (1 approval)
# After merge, tag: v1.1.1

# Back-merge into uat and develop
git checkout uat && git merge hotfix/BNQ-456-payment-gateway-timeout && git push
git checkout develop && git merge hotfix/BNQ-456-payment-gateway-timeout && git push
```

---

## Protection Rules (Set in GitHub)

### `main`
- Require PR: minimum 2 reviewers
- Require CI checks: `ci-status`, `security-scan`
- Require branch to be up to date before merge
- No force push
- No deletion

### `uat`
- Require PR: minimum 1 reviewer
- Require CI checks: `ci-status`
- No force push
- No deletion

### `develop`
- Require PR: minimum 1 reviewer
- Require CI checks: `ci-status`
- No direct push (except from automated release back-merges)
- No force push

---

## Versioning (Semantic Versioning)

`vMAJOR.MINOR.PATCH`

| Change Type                               | Version Bump |
|-------------------------------------------|--------------|
| Breaking API change or major new module   | MAJOR        |
| New feature, backward-compatible          | MINOR        |
| Bug fix, security patch, performance      | PATCH        |
| Hotfix (critical prod bug)                | PATCH        |

Release tags always prefixed with `v`: `v1.0.0`, `v1.2.3`, `v2.0.0`
