# RUNCYRA Production Release Verification Checklist

This document defines the strict quality verification gates required before any code change is merged or deployed to production. Every release candidate MUST pass all checklist items to minimize system blast radius and prevent regressions.

---

## 1. Pre-Release Quality Gates

- [ ] **Lint and Format Check**
  - Verify that there are no style violations, syntax errors, or unused imports:
    ```bash
    npm run lint --prefix backend
    # or client linting:
    flutter analyze
    ```

- [ ] **Complete Test Sweeps**
  - Run all backend core unit, integration, and mock database degradation tests. 100% of tests must pass:
    ```bash
    npm test --prefix backend
    ```

- [ ] **Performance Latency Budget Check**
  - Verify that endpoints meet response limits under simulated workloads:
    - AI predictions: `< 300ms`
    - Sync / Leaderboards: `< 150ms`
    - Core database reads: `< 50ms`

---

## 2. Database & Data Integrity

- [ ] **Database Migration Verification**
  - Verify that all PostgreSQL schema additions are fully idempotent and have been tested under rollback scenarios.
  - Inspect index coverage for new search columns (`user_id`, `start_date`, `status`, etc.).

- [ ] **Non-Negativity Metric Constraints**
  - Verify that schema constraints prevent bad athletic entries (negative distance, calories, or invalid physiological heart rates).

---

## 3. Operations & Observability

- [ ] **Structured Telemetry**
  - Verify that no access tokens, secret keys, or personally identifiable information (PII) is written to server stdout or JSON files.
  - Verify that `requestId` header tags trace all requests through controller, services, and repository layers.

- [ ] **Graceful Degradation Fallbacks**
  - Run database offline scenario simulations. The API must return a structured `503` degraded payload, and the client must display the appropriate layout warning instead of crashing.

---

## 4. On-Call Rollback Instructions

If a production system outage is triggered after deployment, proceed with the immediate rollback checklist:
1. Revert the last merge commit or roll back the cluster container version to the last stable release tag.
2. Execute the verification commands (`npm test`) to confirm restore completeness.
3. Notify the stability team on Slack or PagerDuty.
