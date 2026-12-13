# RUNCYRA Technical Debt Backlog & Feature Pruning Ledger

This document lists the technical debt backlog, deprecation schedules, and codebase optimizations required to maintain software quality.

---

## 1. Feature Pruning & Low-Usage Deprecations

Using our automated `featureTracker` telemetry middleware, we track real-world user engagement. The following features are identified for simplification or removal:

- **Legacy RSS News Feed integration**:
  - *Usage Rate*: `< 2%` of active sessions.
  - *Action*: Deprecate the background Google News deduplication parser; replace with a static web link to official athletic feeds.
- **Unity Game Mode**:
  - *Usage Rate*: `< 5%` of active sessions.
  - *Action*: Keep isolated behind the `More -> Game` navigation tab to reduce memory consumption on older mobile devices.

---

## 2. Technical Debt Backlog

- [x] **Database Connection Pool Optimization**
  - *Priority*: High
  - *Description*: Fine-tune connection pool allocations and idle timeouts to prevent pool exhaustion during load spikes.
- [x] **API Payload Compression**
  - *Priority*: Medium
  - *Description*: Enable gzip compression for heavy telemetry route arrays to optimize mobile cellular data usage.
- [x] **Widget Tree Sub-Widget Extraction**
  - *Priority*: High
  - *Description*: Continue splitting private widget classes in `profile_screen.dart` and `rankings_screen.dart` into standalone sub-components under `lib/widgets/`. (Done: Extracted profile_screen.dart VO2 trend chart and Showcase Pinned Badges widget)

---

## 3. Operations & Release Cadence

- **Weekly Stability Audit**: Every Monday at 02:00 AM, the `stabilityAudit.js` cron job executes correctness and slow query checks.
- **Monthly Pruning Sweep**: The product team reviews `feature_usage` logs at the end of every sprint cycle to trim bloated sub-menus.
- **Release Cadence**: Deployments are executed on a bi-weekly cadence to production, ensuring modifications do not accumulate and can be verified incrementally.
