# E2E Test Infra: Runcyra Security Hardening & Penetration Defense

## Test Philosophy
- Opaque-box, requirement-driven security and penetration verification derived from `ORIGINAL_REQUEST.md` (§R1 through §R5 and §Acceptance Criteria).
- Zero-trust security posture: every input is considered adversarial until validated; all failure paths must fail closed; all client anomalies must return HTTP 4xx (zero unhandled 500 crashes).
- Strict MitM defense: all production mobile network traffic must enforce SPKI SHA-256 public key hash pinning and reject mismatched or untrusted certificates with immediate handshake termination.
- 100% parameterization: zero raw string concatenation or dynamic string interpolation in database access layers.

## Feature Inventory & Test Matrix
| # | Feature | Source | Tier 1 (Feature Coverage) | Tier 2 (Boundary & Corner) | Tier 3 (Cross-Feature) | Tier 4 (Real-World Attack Scenarios) |
|---|---------|--------|:-------------------------:|:--------------------------:|:----------------------:|:------------------------------------:|
| 1 | Mobile Anti-Tamper & Attestation | §R1 | 5 tests | 5 tests | ✓ | ✓ |
| 2 | Biometric Session & Key Security | §R1 | 5 tests | 5 tests | ✓ | ✓ |
| 3 | SPKI SHA-256 Public Key Pinning | §R2 | 5 tests | 5 tests | ✓ | ✓ |
| 4 | AST Query Parameterization & SQLi Defense | §R3 | 5 tests | 5 tests | ✓ | ✓ |
| 5 | CSP & Security Header Lockdown | §R5 | 5 tests | 5 tests | ✓ | ✓ |
| 6 | Recursive JSON & Prototype Pollution Fuzzing | §R4 | 5 tests | 5 tests | ✓ | ✓ |
| 7 | Unicode Normalization & Null Byte Defense | §R4 | 5 tests | 5 tests | ✓ | ✓ |
| 8 | Physiological & Numerical Edge-Case Fuzzing | §R4 | 5 tests | 5 tests | ✓ | ✓ |
| 9 | Pre-Flight Release Audit Script Pipeline | §Acceptance | 5 tests | 5 tests | ✓ | ✓ |

## Test Architecture
- **Mobile Security Test Runner**:
  - `dart test test/security/spki_pinning_test.dart`
  - Tests SPKI extraction, pin matching, mismatched certificate rejection, and handshake termination.
- **Backend AST Query Audit Runner**:
  - `node backend/test/astQueryAudit.test.js`
  - Zero-dependency AST scanner verifying 100% parameterization across all 51 backend source files.
- **Automated Security Fuzzing Runner**:
  - `node backend/test/fuzzSecurity.test.js`
  - 25+ adversarial attack vectors against `/api/auth`, `/api/activities`, `/api/ai`, and `/api/webhooks`.
- **Pre-Flight Release Audit Script**:
  - `./scripts/build_release.sh`
  - Step 1: DevControl & Security Guard Suite (`devControlGuard.test.js`)
  - Step 2: Strava OAuth & CSRF Suite (`stravaState.test.js`)
  - Step 3: Phase 2 Zero-Trust Security Suite (`phase2Security.test.js`)
  - Step 4: Sports Science & Unit Suite (`test.js --unit`)
  - Step 5: AST Query Audit & Security Fuzzing Suite (`astQueryAudit.test.js` & `fuzzSecurity.test.js`)
  - Exit Code: 0 required.

## Real-World Attack Scenarios (Tier 4)
| # | Scenario | Features Exercised | Pass Criteria |
|---|----------|--------------------|---------------|
| 1 | Rogue CA MitM Interception | F3, F5 | Mobile app terminates TLS handshake with HandshakeException on spoofed server certificate; zero data leaked |
| 2 | Rootless Jailbreak & Frida Attachment | F1, F2 | Mobile runtime detects tampered environment in release mode and disables protected sessions/keys |
| 3 | Deep JSON Prototype Pollution Bomb | F6, F7 | Backend rejects payload with HTTP 400; zero call stack RangeError or unhandled 500 crashes |
| 4 | Unicode Obfuscated Prompt Injection | F7, F8 | AI guard pre-normalizes characters, removes zero-width spaces/null bytes, and rejects injection with HTTP 400 |
| 5 | Malformed Webhook Payload Injection | F6, F7 | Webhook controller returns HTTP 400; zero unhandled 500 errors |
| 6 | SQL Injection via Dynamic Filter Mutation | F4 | Database layer executes only parameterized queries; AST auditor verifies zero dynamic string interpolation |

## Coverage Thresholds
- Tier 1: $\ge 45$ feature-level security assertions.
- Tier 2: $\ge 45$ boundary, null-byte, overflow, and format assertions.
- Tier 3: Pairwise verification (headers + CSP, auth + pinning, fuzzing + error handling).
- Tier 4: 6 end-to-end penetration attack scenarios verified with 100% rejection and 0 unhandled 500s.
- Pre-flight release script `./scripts/build_release.sh` passes 100% with exit code 0.
